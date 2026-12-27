extends GutTest

## item-art-draw-extract 契约：ItemArt 的 6 个像素原语 + 12 件 _draw_* 绘制原样迁到
## view/item_art_draw.gd（ItemArtDraw，全 static 纯函数、入参只有数值/数组/Color/Image、
## 不碰节点树、不反向引用 ItemArt）；view/item_art.gd 保留 INK/SIZE/IDS/icon_id_for_item/
## has_art/texture_for/image_for/_load_prototype + 18 个同名 static 薄委托。
## 12 件 image_for 像素 sha256 与拆分前逐字节一致（基线锁在 _DIGESTS / _SAMPLES）。

const HOST_SRC := "res://view/item_art.gd"
const HELPER_SRC := "res://view/item_art_draw.gd"
const SAMPLE_POINTS := [
	Vector2i(0, 0), Vector2i(10, 30), Vector2i(32, 32), Vector2i(50, 40), Vector2i(63, 63)
]

const _DIGESTS := {
	"dried_fish": "f9953e0987a3f80f67b9effec53de927b7df0b350347d66f463651d272a3cee9",
	"old_box": "cba796a7353508ef4c29decfdd17ab91057da380d6c7b3c3f0b9b0e0cf2a136f",
	"yarn_ball": "7b2f670c30f1bea82d1ee9b8ba2271b6dba5df219c12fd61b8698d298bec0917",
	"warm_pad": "1e033b042b4519096c27d6023f6e43bbe930570392712d6c0b8453696f2afb2a",
	"mini_boots": "7e37eefdbd2f55046711c12ee753125e747e7cf18b53b9cc09038566d4831de5",
	"bandage": "47131a2860fe92375f2b0356cc1fd15359ed1a9331a71b2c0f248e8ca397df29",
	"bell_collar": "4ae9f05931b4fa8fd5af1936cdacb2093af5e1758938be65f37b805ee2cb255e",
	"small_quilt": "b2e2ff7229fe0009b84ca2dbc29db83952fb86601dea4e820917ddbb019392df",
	"lemon_slice": "d8c2f2943fa4b814f0cc9bd79f535c7f61159a797b861e4efc07eacea6842b31",
	"bow": "92523d40ce15c8e4c8d19c7a0a0ce019afd44b82a8bac7399b6d3bf815ad6a50",
	"park_bench": "8c6731db983945ce12dcbb2a14a2dbb8eab2d84ec3fd1ef95173f595a662720f",
	"morning_fan": "012c69884854e89dfb5a6b3aba32398ae96ecf4eb7ae137c01df7ad4ab1e3667",
}

const _SAMPLES := {
	"dried_fish": ["00000000", "ee8640ff", "f5d15aff", "ee8640ff", "00000000"],
	"old_box": ["00000000", "3b2a2800", "b5784eff", "c4a06aff", "00000000"],
	"yarn_ball": ["00000000", "00000000", "ee8640ff", "00000000", "00000000"],
	"warm_pad": ["00000000", "00000000", "f6c7b0ff", "e8b889ff", "00000000"],
	"mini_boots": ["00000000", "00000000", "00000000", "00000000", "00000000"],
	"bandage": ["00000000", "00000000", "c85a6aff", "00000000", "00000000"],
	"bell_collar": ["00000000", "00000000", "f5d15aff", "00000000", "00000000"],
	"small_quilt": ["00000000", "00000000", "7ec8c4ff", "7ec8c4ff", "00000000"],
	"lemon_slice": ["00000000", "00000000", "fff3dcff", "00000000", "00000000"],
	"bow": ["00000000", "c85a6aff", "6a4338ff", "00000000", "00000000"],
	"park_bench": ["00000000", "6a4338ff", "c4a06aff", "b5784eff", "00000000"],
	"morning_fan": ["00000000", "00000000", "e8b889ff", "00000000", "00000000"],
}

const _PRIM_DIGESTS := [
	"4fe7b59af6de3b665b67788cc2f99892ab827efae3a467342b3bb4e3bc8e5bfe",
	"797b1e833319f5b0c6da0de8fca7cbace6b2e6eadf56e96cf111e54313905d04",
	"8021c5f2eb7a299f050a62c81f7d46c145441a96ae0500001c3dd8dd4a00d73a",
	"61aff547b7de84cd6ec86187bfd4dcd1fa6456a3f6b3267f5b2d1b1b62fade5a",
	"79c54636a05ce4ae21b80d5751b6f060d3c580744fee62aac6735f2ec78fa14c",
	"e6c03b5a81f98dfe8406c0e8e36349ad498bbbaec16bec42082d3317f5d298fb",
]

const _DRAW_FUNCS := [
	"_draw_dried_fish",
	"_draw_old_box",
	"_draw_yarn_ball",
	"_draw_warm_pad",
	"_draw_mini_boots",
	"_draw_bandage",
	"_draw_bell_collar",
	"_draw_small_quilt",
	"_draw_lemon_slice",
	"_draw_bow",
	"_draw_park_bench",
	"_draw_morning_fan",
]


func _sha(img: Image) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(img.get_data())
	return ctx.finish().hex_encode()


func _samples_of(img: Image) -> Array:
	var out: Array = []
	for p in SAMPLE_POINTS:
		out.append(img.get_pixel(p.x, p.y).to_html(true))
	return out


func _code_only(src: String) -> String:
	var kept: Array[String] = []
	for line in src.split("\n"):
		if (line as String).strip_edges().begins_with("#"):
			continue
		kept.append(line)
	return "\n".join(kept)


func test_12_items_image_sha256_and_samples_baseline() -> void:
	for item_id in ItemArt.IDS:
		var img := ItemArt.image_for(item_id)
		assert_not_null(img, "%s 应能生成图像" % item_id)
		if img == null:
			continue
		assert_eq(img.get_width(), 64, "%s 图标 64 宽" % item_id)
		assert_eq(img.get_height(), 64, "%s 图标 64 高" % item_id)
		assert_eq(_sha(img), _DIGESTS[item_id], "%s 像素 sha256 与拆分前逐字节一致" % item_id)
		assert_eq(_samples_of(img), _SAMPLES[item_id], "%s 五个采样点颜色与拆分前一致" % item_id)


func test_primitives_sha256_baseline() -> void:
	var blank := ItemArt._blank()
	var put := ItemArt._blank()
	ItemArt._put(put, -1, 0, Color("FF0000"))
	ItemArt._put(put, 0, 0, Color("EE8640"))
	ItemArt._put(put, 63, 63, Color("3B2A28"))
	ItemArt._put(put, 64, 0, Color("FF0000"))
	var ell := ItemArt._blank()
	ItemArt._fill_ellipse(ell, 32.0, 32.0, 10.0, 6.0, Color("EE8640"))
	var poly := ItemArt._blank()
	ItemArt._fill_poly(poly, [Vector2(4, 4), Vector2(40, 8), Vector2(20, 50)], Color("7EC8C4"))
	var rect := ItemArt._blank()
	ItemArt._rect(rect, 10, 10, 20, 15, Color("F5D15A"))
	var outl := ItemArt._blank()
	ItemArt._rect(outl, 10, 10, 20, 15, Color("F5D15A"))
	ItemArt._outline(outl)
	var got := [_sha(blank), _sha(put), _sha(ell), _sha(poly), _sha(rect), _sha(outl)]
	assert_eq(got, _PRIM_DIGESTS, "6 个像素原语输出与拆分前逐字节一致")
	assert_eq(blank.get_width(), 64, "_blank 64×64")
	assert_eq(blank.get_width(), ItemArt.SIZE, "_blank 尺寸 = SIZE")
	assert_eq(ItemArt.INK, Color("3B2A28"), "INK 常量不变")


func test_unknown_and_meta_contract() -> void:
	assert_null(ItemArt.image_for("nope"), "未知 item 无图")
	assert_null(ItemArt.image_for(""), "空 item 无图")
	assert_null(ItemArt.texture_for("nope"), "未知 item 无贴图")
	assert_null(ItemArt.texture_for(""), "空 item 无贴图")
	assert_true(ItemArt.has_art("dried_fish"), "dried_fish 有图")
	assert_true(ItemArt.has_art("morning_fan"), "morning_fan 有图")
	assert_false(ItemArt.has_art("nope"), "未知无图")
	assert_false(ItemArt.has_art(""), "空无图")
	assert_eq(ItemArt.icon_id_for_item("dried_fish"), "dried_fish", "icon_id 原样")
	assert_eq(ItemArt.icon_id_for_item("  old_box "), "old_box", "icon_id 去空白")
	assert_eq(ItemArt.icon_id_for_item(""), "", "icon_id 空串")
	assert_eq(ItemArt.icon_id_for_item("nope"), "nope", "icon_id 未知原样")
	assert_eq(ItemArt.IDS.size(), 12, "IDS 12 件")
	var tex := ItemArt.texture_for("warm_pad")
	assert_not_null(tex, "warm_pad 贴图生成")
	if tex != null:
		assert_eq(tex.get_width(), 64, "贴图 64 宽")
		assert_eq(tex.get_height(), 64, "贴图 64 高")


func test_thin_delegates_and_source_contract() -> void:
	var host_src := FileAccess.get_file_as_string(HOST_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_ne(host_src, "", "读到 item_art.gd")
	assert_ne(helper_src, "", "读到 item_art_draw.gd")
	assert_ne(helper_src.find("class_name ItemArtDraw"), -1, "helper 声明 class_name")
	for fn in ["_blank", "_put", "_fill_ellipse", "_fill_poly", "_rect", "_outline"]:
		assert_ne(host_src.find("ItemArtDraw.%s(" % fn), -1, "宿主 %s 委托 helper" % fn)
		assert_ne(helper_src.find("static func %s(" % fn), -1, "helper 承接 %s" % fn)
	for fn in _DRAW_FUNCS:
		assert_ne(host_src.find("ItemArtDraw.%s()" % fn), -1, "宿主 %s 委托 helper" % fn)
		assert_ne(helper_src.find("static func %s() -> Image:" % fn), -1, "helper 承接 %s" % fn)
	for kept in [
		'const INK := Color("3B2A28")',
		"const SIZE := 64",
		"const IDS := [",
		"static func icon_id_for_item(",
		"static func has_art(",
		"static func texture_for(",
		"static func image_for(",
		"static func _load_prototype(",
		"static var _cache: Dictionary",
	]:
		assert_ne(host_src.find(kept), -1, "ItemArt 保留：%s" % kept)
	var host_body := _code_only(host_src)
	for gone in [
		"Image.create(",
		"Geometry2D.is_point_in_polygon",
		"is_point_in_polygon",
		'Color("EE8640")',
		'Color("F29AA8")',
		"var poly := PackedVector2Array()",
	]:
		assert_eq(host_body.find(gone), -1, "已迁出的绘制实现不再留在 ItemArt：%s" % gone)
	var helper_body := _code_only(helper_src)
	var re := RegEx.new()
	re.compile("\\bItemArt\\b")
	assert_null(re.search(helper_body), "helper 不反向引用 ItemArt")
	for forbidden in [
		"extends Control", "extends Node", "queue_redraw(", "get_node(", "add_child("
	]:
		assert_eq(helper_body.find(forbidden), -1, "helper 不碰节点树：%s" % forbidden)
	for line in helper_body.split("\n"):
		var stripped := (line as String).strip_edges()
		if stripped.begins_with("func "):
			assert_true(false, "helper 不应有非 static 顶层函数：%s" % stripped)
	var host_lines := host_src.split("\n").size()
	assert_true(host_lines <= 175, "item_art.gd 降到 ≤175 行（实际 %d）" % host_lines)
	var helper_lines := helper_src.split("\n").size()
	assert_true(helper_lines <= 260, "helper ≤260 行（实际 %d）" % helper_lines)
	assert_true(helper_lines > 200, "helper 承接了绘制块（实际 %d 行）" % helper_lines)


func _assert_same(host_img: Image, helper_img: Image, label: String) -> void:
	assert_not_null(host_img, "%s 宿主返回图像" % label)
	assert_not_null(helper_img, "%s helper 返回图像" % label)
	if host_img == null or helper_img == null:
		return
	assert_eq(_sha(host_img), _sha(helper_img), "%s 薄委托与 helper 逐字节同源" % label)
	assert_eq(host_img.get_width(), 64, "%s 64×64" % label)


func test_delegates_match_helper() -> void:
	_assert_same(ItemArt._draw_dried_fish(), ItemArtDraw._draw_dried_fish(), "_draw_dried_fish")
	_assert_same(ItemArt._draw_old_box(), ItemArtDraw._draw_old_box(), "_draw_old_box")
	_assert_same(ItemArt._draw_yarn_ball(), ItemArtDraw._draw_yarn_ball(), "_draw_yarn_ball")
	_assert_same(ItemArt._draw_warm_pad(), ItemArtDraw._draw_warm_pad(), "_draw_warm_pad")
	_assert_same(ItemArt._draw_mini_boots(), ItemArtDraw._draw_mini_boots(), "_draw_mini_boots")
	_assert_same(ItemArt._draw_bandage(), ItemArtDraw._draw_bandage(), "_draw_bandage")
	_assert_same(ItemArt._draw_bell_collar(), ItemArtDraw._draw_bell_collar(), "_draw_bell_collar")
	_assert_same(ItemArt._draw_small_quilt(), ItemArtDraw._draw_small_quilt(), "_draw_small_quilt")
	_assert_same(ItemArt._draw_lemon_slice(), ItemArtDraw._draw_lemon_slice(), "_draw_lemon_slice")
	_assert_same(ItemArt._draw_bow(), ItemArtDraw._draw_bow(), "_draw_bow")
	_assert_same(ItemArt._draw_park_bench(), ItemArtDraw._draw_park_bench(), "_draw_park_bench")
	_assert_same(ItemArt._draw_morning_fan(), ItemArtDraw._draw_morning_fan(), "_draw_morning_fan")
	var a := ItemArt._blank()
	ItemArt._fill_ellipse(a, 20.0, 20.0, 8.0, 5.0, Color("EE8640"))
	var b := ItemArtDraw._blank()
	ItemArtDraw._fill_ellipse(b, 20.0, 20.0, 8.0, 5.0, Color("EE8640"))
	assert_eq(_sha(a), _sha(b), "_fill_ellipse 薄委托与 helper 同源")
	var p_a := ItemArt._blank()
	ItemArt._fill_poly(p_a, [Vector2(4, 4), Vector2(40, 8), Vector2(20, 50)], Color("7EC8C4"))
	var p_b := ItemArtDraw._blank()
	ItemArtDraw._fill_poly(p_b, [Vector2(4, 4), Vector2(40, 8), Vector2(20, 50)], Color("7EC8C4"))
	assert_eq(_sha(p_a), _sha(p_b), "_fill_poly 薄委托与 helper 同源")
	var out_a := ItemArt._blank()
	ItemArt._rect(out_a, 5, 5, 15, 12, Color("F5D15A"))
	ItemArt._outline(out_a)
	var out_b := ItemArtDraw._blank()
	ItemArtDraw._rect(out_b, 5, 5, 15, 12, Color("F5D15A"))
	ItemArtDraw._outline(out_b)
	assert_eq(_sha(out_a), _sha(out_b), "_rect/_outline 薄委托与 helper 同源")
	for item_id in ["yarn_ball", "warm_pad", "park_bench", "morning_fan"]:
		var img := ItemArt.image_for(item_id)
		assert_eq(_sha(img), _DIGESTS[item_id], "%s 经薄委托链路的 image_for 与基线一致" % item_id)
