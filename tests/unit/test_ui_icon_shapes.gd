extends GutTest

## view/ui_icon_shapes.gd（UiIconShapes：SDF 图元 + 31 图标形状）直测
## + UiIcons 薄委托 / 常量别名 / 贴图缓存 / 源码契约。
## 从 view/ui_icons.gd 原样迁出：31 图标 alpha 蒙版逐字节一致，不新增 public 入口。

const HELPER_SCRIPT := preload("res://view/ui_icon_shapes.gd")

const MASK_HASHES := {
	"coin": "b62778631fd2ddbbba4284e5f0e0459c72082fa2857df057d9a3c7e448a7d873",
	"cat": "f2f754e0b3241ae458d5f57fa617dbe51b703d0348cce1b4061d130743b8119b",
	"exit": "9b3d155931012d2810d02a25fafc0da0f102e88a463b775743224173abca6b59",
	"chevron_left": "f49626ee35e6b44b2a37bbb7610a79caff6618afe20203ec1473ec85c877ae27",
	"swords": "a9a1b5ae8e227afbdb5d704735c258c47c16e5ccf2e02336bc4db9b9ae0f893c",
	"crown": "6e87b722dfbd2c744fddaee26650d9de813935ad0936e738d624f1db6feaeb64",
	"lock": "81d9a2448527b85d7107af0933360291205bf7346bdb3c0b4efdfff2d916a12e",
}


func _has_method(script: Script, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


func test_all_33_shapes_callable_and_have_interior() -> void:
	var all := UiIcons.names()
	assert_eq(all.size(), 35, "35 个图标名")
	for n in all:
		var name := str(n)
		var min_d := 1.0e9
		var x := -0.8
		while x <= 0.8:
			var y := -0.8
			while y <= 0.8:
				min_d = minf(min_d, UiIconShapes.shape(name, Vector2(x, y)))
				y += 0.05
			x += 0.05
		assert_true(min_d < -0.05, "%s 应有负值域（图形内部）" % name)
		assert_almost_eq(
			UiIcons._shape(name, Vector2(0.13, -0.21)),
			UiIconShapes.shape(name, Vector2(0.13, -0.21)),
			0.0,
			"%s _shape 委托同源" % name
		)
	assert_eq(UiIconShapes.shape("__no_such_icon__", Vector2.ZERO), 1.0e9, "未知图标退化为远外")
	assert_eq(UiIcons._shape("__no_such_icon__", Vector2.ZERO), 1.0e9, "未知图标经宿主同样退化")


func test_representative_shape_boundaries_and_symmetry() -> void:
	# 古钱：圆心挖方孔 = 正（孔内），半径 0.5 处 = 币身内部
	assert_almost_eq(UiIconShapes.shape("coin", Vector2.ZERO), 0.19, 0.0001, "古钱圆孔中心距")
	assert_almost_eq(UiIconShapes.shape("coin", Vector2(0.5, 0.0)), -0.18, 0.0001, "古钱币身内")
	# 暂停：两根竖条关于 y 轴对称
	for p in [Vector2(0.28, 0.0), Vector2(0.05, 0.4), Vector2(0.6, -0.3)]:
		assert_almost_eq(
			UiIconShapes.shape("pause", p),
			UiIconShapes.shape("pause", Vector2(-p.x, p.y)),
			0.0001,
			"pause 左右对称 %s" % p
		)
	# 左右尖括号互为镜像（同侧按 x 翻转）
	for p in [Vector2(0.16, -0.46), Vector2(-0.30, 0.0), Vector2(0.0, 0.3), Vector2(-0.2, 0.5)]:
		assert_almost_eq(
			UiIconShapes.shape("chevron_left", p),
			UiIconShapes.shape("chevron_right", Vector2(-p.x, p.y)),
			0.0001,
			"chevron 镜像 %s" % p
		)
	# 右箭头 / 左箭头互为镜像；加号上下左右对称
	for p in [Vector2(0.62, 0.0), Vector2(-0.02, 0.46), Vector2(0.2, -0.2)]:
		assert_almost_eq(
			UiIconShapes.shape("go", p),
			UiIconShapes.shape("back", Vector2(-p.x, p.y)),
			0.0001,
			"go/back 镜像 %s" % p
		)
	assert_almost_eq(
		UiIconShapes.shape("plus", Vector2(0.3, -0.2)),
		UiIconShapes.shape("plus", Vector2(-0.3, 0.2)),
		0.0001,
		"plus 对称"
	)
	# 对勾：折点与右上端点内、左下方为外
	assert_true(UiIconShapes.shape("accept", Vector2(-0.16, 0.42)) < 0.0, "对勾折点内")
	assert_true(UiIconShapes.shape("accept", Vector2(0.56, -0.42)) < 0.0, "对勾右上端点内")
	assert_true(UiIconShapes.shape("accept", Vector2(-0.60, -0.50)) > 0.3, "对勾外")


func test_thin_delegates_and_const_aliases() -> void:
	assert_eq(UiIcons.STROKE, UiIconShapes.STROKE, "STROKE 别名同源")
	assert_eq(UiIcons.THIN, UiIconShapes.THIN, "THIN 别名同源")
	assert_almost_eq(UiIconShapes.STROKE, 0.115, 0.0, "STROKE 值不变")
	assert_almost_eq(UiIconShapes.THIN, 0.092, 0.0, "THIN 值不变")
	var p := Vector2(0.21, -0.17)
	assert_eq(
		UiIcons._circle(p, Vector2.ZERO, 0.5), UiIconShapes._circle(p, Vector2.ZERO, 0.5), "_circle"
	)
	assert_eq(
		UiIcons._ring(p, Vector2(0.1, 0.1), 0.4, 0.1),
		UiIconShapes._ring(p, Vector2(0.1, 0.1), 0.4, 0.1),
		"_ring"
	)
	assert_eq(
		UiIcons._seg(p, Vector2(-0.5, 0.0), Vector2(0.5, 0.2), 0.1),
		UiIconShapes._seg(p, Vector2(-0.5, 0.0), Vector2(0.5, 0.2), 0.1),
		"_seg"
	)
	assert_eq(
		UiIcons._box(p, Vector2.ZERO, Vector2(0.3, 0.2), 0.08),
		UiIconShapes._box(p, Vector2.ZERO, Vector2(0.3, 0.2), 0.08),
		"_box"
	)
	assert_eq(
		UiIcons._arc(p, Vector2.ZERO, 0.5, -PI, PI, 0.1),
		UiIconShapes._arc(p, Vector2.ZERO, 0.5, -PI, PI, 0.1),
		"_arc"
	)
	var pts := [Vector2(0.0, -0.5), Vector2(0.5, 0.4), Vector2(-0.5, 0.4)]
	assert_eq(UiIcons._poly(p, pts), UiIconShapes._poly(p, pts), "_poly")
	assert_eq(UiIcons._union(0.3, -0.2), UiIconShapes._union(0.3, -0.2), "_union")
	assert_eq(UiIcons._union(0.3, -0.2), -0.2, "_union 取小")
	assert_eq(UiIcons._sub(0.3, -0.2), UiIconShapes._sub(0.3, -0.2), "_sub")
	assert_eq(UiIcons._sub(0.3, -0.2), 0.3, "_sub 取 a 与 -b 的 max")


func test_texture_cache_alpha_mask_hash_and_invalid_name() -> void:
	var a := UiIcons.texture("coin")
	var b := UiIcons.texture("coin")
	assert_not_null(a, "coin 贴图生成")
	assert_true(a == b, "同色同图命中缓存返回同一实例")
	var c := UiIcons.texture("coin", Color(0.9, 0.4, 0.2, 1.0))
	assert_false(a == c, "不同颜色独立贴图")
	var img := a.get_image()
	assert_eq(img.get_width(), UiIcons.SIZE, "贴图宽 = SIZE")
	assert_eq(img.get_height(), UiIcons.SIZE, "贴图高 = SIZE")
	assert_eq(img.get_format(), Image.FORMAT_RGBA8, "RGBA8 蒙版")
	assert_null(UiIcons.texture("__no_such_icon__"), "未知图标返回空，不画方框")
	for n in MASK_HASHES.keys():
		var tex := UiIcons.texture(str(n))
		assert_not_null(tex, "%s 贴图存在" % n)
		var mask_hash: String = tex.get_image().get_data().hex_encode().sha256_text()
		assert_eq(mask_hash, MASK_HASHES[n], "%s alpha 蒙版与拆分前逐字节一致" % n)


func test_source_contract() -> void:
	assert_true(_has_method(HELPER_SCRIPT, "shape"), "UiIconShapes.shape 迁出分派")
	for method_name in [
		"_circle",
		"_ring",
		"_seg",
		"_box",
		"_arc",
		"_poly",
		"_union",
		"_sub",
		"_coin",
		"_cat",
		"_chevron_right",
	]:
		assert_true(_has_method(HELPER_SCRIPT, method_name), "UiIconShapes.%s 迁出实现" % method_name)
	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/ui_icons.gd")
	)
	assert_ne(src, "", "读到 view/ui_icons.gd 源码")
	var line_count: int = src.split("\n").size()
	assert_true(line_count <= 140, "ui_icons.gd 应 ≤140 行（现 %d）" % line_count)
	assert_true(src.contains("UiIconShapes.shape(name, p)"), "texture 经 _shape 薄委托")
	assert_true(src.contains("const STROKE := UiIconShapes.STROKE"), "STROKE 常量别名")
	assert_true(src.contains("const THIN := UiIconShapes.THIN"), "THIN 常量别名")
	assert_true(src.contains("Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)"), "光栅化留在宿主")
	assert_true(src.contains("static var _cache: Dictionary"), "贴图缓存留在宿主")
	for gone in [
		"match name:",
		"_coin(p",
		"_cat(p",
		"TWO_PI",
		"func _union(a: float, b: float) -> float:\n\treturn minf"
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 ui_icons.gd：%s" % gone)
	var helper_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/ui_icon_shapes.gd")
	)
	assert_ne(helper_src, "", "读到 view/ui_icon_shapes.gd 源码")
	assert_true(helper_src.contains("class_name UiIconShapes"), "helper 声明 class_name")
	assert_true(
		helper_src.contains("static func shape(name: String, p: Vector2) -> float:"), "shape 分派"
	)
	assert_false(helper_src.contains("UiIcons."), "ui_icon_shapes.gd 不反向引用 UiIcons")
	assert_false(helper_src.contains("Image.create"), "光栅化不在 helper")
