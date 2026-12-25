extends GutTest

## ui-art-textures-extract 契约：UiArt 里的贴图生成块（纸底 / 场景底 / 柔影 / 星光）原样迁到
## UiArtTextures（全 static 纯函数、入参只有数值/字符串、不碰节点树、不反向引用 UiArt）；
## 缓存与场景底路径真值在 helper、4 个颜色是 UiPalette 别名，UiArt 留 const 别名 + 6 个同名 static 薄委托，像素/行为零变化。

const ART_SCRIPT := "res://view/ui_art.gd"
const TEX_SCRIPT := "res://view/ui_art_textures.gd"
const HASH_PAPER := "31d23ddaa9038931f998f99a1cc057ea6603dbe5eae5fe1e0ef7c812f194ef84"
const HASH_SHADOW := "041f8bab7a9a06aefa00386a39e97f638704f40c4726d3707c75eb9901753046"
const HASH_SPARK := "b1fba562182d6366eb65c011a7d851789ece9085c7fd2ed1f238a1b9095cab14"
const HASH_SCENE_BG := "8da774750dcd66ed787cd352c828c3f20e60f016a2736133a25b1aa16d63bc3d"


func _tex_sha(tex: Texture2D) -> String:
	var img := tex.get_image()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(img.get_data())
	return ctx.finish().hex_encode()


func test_const_aliases_match_helper_truth() -> void:
	var art_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(ART_SCRIPT))
	var helper_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(TEX_SCRIPT))
	assert_eq(UiArt.COL_PAPER, UiArtTextures.COL_PAPER, "COL_PAPER 同源")
	assert_eq(UiArt.COL_SHADOW, UiArtTextures.COL_SHADOW, "COL_SHADOW 同源")
	assert_eq(UiArt.COL_YELLOW, UiArtTextures.COL_YELLOW, "COL_YELLOW 同源")
	assert_eq(UiArt.COL_PAPER_HI, UiArtTextures.COL_PAPER_HI, "COL_PAPER_HI 同源")
	assert_eq(UiArt.SCENE_BG_PATH, UiArtTextures.SCENE_BG_PATH, "SCENE_BG_PATH 同源")
	assert_eq(UiArtTextures.COL_PAPER, Color("F7E8CE"), "主纸底真值")
	assert_eq(UiArtTextures.COL_SHADOW, Color("241811"), "投影色真值")
	assert_eq(UiArtTextures.COL_YELLOW, Color("F5D15A"), "星/金币真值")
	assert_eq(UiArtTextures.COL_PAPER_HI, Color("FFF6E6"), "卡面最高光真值")
	assert_eq(UiArtTextures.SCENE_BG_PATH, "res://art/ui/forest_bg.jpg", "场景底路径真值")
	for cname in ["COL_PAPER", "COL_SHADOW", "COL_YELLOW", "COL_PAPER_HI"]:
		assert_true(
			helper_src.contains("const %s := UiPalette.%s" % [cname, cname]),
			"helper 的 %s 别名指向 UiPalette 真值" % cname
		)
		assert_true(
			art_src.contains("const %s := UiPalette.%s" % [cname, cname]),
			"UiArt 保留 %s 的 const 别名" % cname
		)
	assert_true(helper_src.contains("const SCENE_BG_PATH := "), "helper 持有 SCENE_BG_PATH 真值")
	assert_true(
		art_src.contains("const SCENE_BG_PATH := UiArtTextures.SCENE_BG_PATH"),
		"UiArt 保留 SCENE_BG_PATH 的 const 别名"
	)


func test_texture_pixel_sha_baseline_and_delegates_same_source() -> void:
	assert_eq(_tex_sha(UiArtTextures.paper_tile()), HASH_PAPER, "纸底 64×64 像素 sha256 基线")
	assert_eq(_tex_sha(UiArtTextures.soft_shadow()), HASH_SHADOW, "柔影 64×20 像素 sha256 基线")
	assert_eq(_tex_sha(UiArtTextures.pedestal()), HASH_SHADOW, "pedestal 即柔影（同像素）")
	assert_eq(_tex_sha(UiArtTextures.hit_spark()), HASH_SPARK, "星光 96×96 像素 sha256 基线")
	assert_eq(_tex_sha(UiArtTextures.scene_background_texture()), HASH_SCENE_BG, "场景底像素 sha256 基线")
	assert_ne(
		UiArtTextures.scene_background_texture(),
		UiArtTextures.paper_tile(),
		"森林底图存在时 scene_background_texture 不回落到纸底"
	)
	assert_eq(UiArt.paper_tile(), UiArtTextures.paper_tile(), "paper_tile 薄委托同一实例")
	assert_eq(
		UiArt.scene_background_texture(), UiArtTextures.scene_background_texture(), "场景底薄委托同一实例"
	)
	assert_eq(UiArt.soft_shadow(), UiArtTextures.soft_shadow(), "soft_shadow 薄委托同一实例")
	assert_eq(UiArt.pedestal(), UiArtTextures.soft_shadow(), "pedestal 薄委托同一实例")
	assert_eq(UiArt.hit_spark(), UiArtTextures.hit_spark(), "hit_spark 薄委托同一实例")


func test_texture_shape_and_color_baseline() -> void:
	var paper_img := UiArtTextures.paper_tile().get_image()
	assert_eq(paper_img.get_size(), Vector2i(64, 64), "纸底 64×64")
	assert_eq(paper_img.get_format(), Image.FORMAT_RGB8, "纸底 RGB8 纯色")
	assert_eq(paper_img.get_pixel(0, 0), Color(Color("F7E8CE"), 1.0), "纸底填充 COL_PAPER")
	assert_eq(paper_img.get_pixel(33, 47), paper_img.get_pixel(0, 0), "纸底无纹理噪点")
	var sh_img := UiArtTextures.soft_shadow().get_image()
	assert_eq(sh_img.get_size(), Vector2i(64, 20), "柔影 64×20 椭圆")
	var center := sh_img.get_pixel(32, 10)
	assert_almost_eq(center.a, 0.42, 0.03, "柔影中心 alpha 峰值 ≈ 0.42")
	assert_eq(center.r, Color("241811").r, "柔影配色 COL_SHADOW")
	assert_almost_eq(sh_img.get_pixel(0, 0).a, 0.0, 0.01, "柔影四角衰减到 0")
	var sp_img := UiArtTextures.hit_spark().get_image()
	assert_eq(sp_img.get_size(), Vector2i(96, 96), "星光 96×96")
	assert_true(sp_img.has_mipmaps(), "星光生成 mipmaps")
	assert_eq(sp_img.get_pixel(0, 0).a, 0.0, "星光四角透明")
	var core := sp_img.get_pixel(48, 48)
	assert_true(core.a > 0.95, "星光芯不透明")
	assert_true(core.r > 0.95 and core.g > 0.8, "星光芯暖黄亮色（COL_YELLOW→纸高光）")


func test_caches_live_in_helper_and_are_reused() -> void:
	var helper_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(TEX_SCRIPT))
	var art_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(ART_SCRIPT))
	for vname in ["_paper_tex", "_scene_bg_tex", "_shadow_tex", "_spark_tex"]:
		assert_true(
			helper_src.contains("static var %s: Texture2D" % vname), "helper 持有缓存 %s" % vname
		)
		assert_false(art_src.contains("static var %s" % vname), "UiArt 不再保留贴图缓存 %s" % vname)
	var sh_a := UiArt.soft_shadow()
	var sh_b := UiArt.soft_shadow()
	assert_true(sh_a == sh_b, "柔影二次调用复用缓存实例")
	var sp_a := UiArt.hit_spark()
	var sp_b := UiArt.hit_spark()
	assert_true(sp_a == sp_b, "星光二次调用复用缓存实例")
	var pa_a := UiArt.paper_tile()
	var pa_b := UiArt.paper_tile()
	assert_true(pa_a == pa_b, "纸底二次调用复用缓存实例")
	var bg_a := UiArt.scene_background_texture()
	var bg_b := UiArt.scene_background_texture()
	assert_true(bg_a == bg_b, "场景底二次调用复用缓存实例")


func test_spark_sdf_baseline_and_delegate() -> void:
	assert_almost_eq(UiArtTextures._spark_sdf(Vector2(0, 0)), -0.2, 0.0001, "原点 sdf=-0.2")
	assert_almost_eq(UiArtTextures._spark_sdf(Vector2(1, 0)), 0.032558, 0.0001, "轴端 sdf 基线")
	assert_almost_eq(UiArtTextures._spark_sdf(Vector2(0.5, 0.5)), 0.41628, 0.001, "斜角 sdf 基线")
	assert_almost_eq(
		UiArtTextures._spark_sdf(Vector2(0.3, -0.2)),
		UiArtTextures._spark_sdf(Vector2(-0.3, 0.2)),
		0.0,
		"四象限对称"
	)
	assert_eq(
		UiArt._spark_sdf(Vector2(0.37, 0.11)),
		UiArtTextures._spark_sdf(Vector2(0.37, 0.11)),
		"_spark_sdf 薄委托同源"
	)


func test_source_contract_helper_pure_and_host_delegates() -> void:
	var art_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(ART_SCRIPT))
	var helper_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(TEX_SCRIPT))
	var art_lines := art_src.split("\n").size()
	assert_true(art_lines <= 470, "view/ui_art.gd 应 ≤470 行（现 %d）" % art_lines)
	assert_true(
		helper_src.contains("class_name UiArtTextures"), "helper 声明 class_name UiArtTextures"
	)
	assert_true(helper_src.contains("extends RefCounted"), "helper 是纯 RefCounted")
	assert_false(helper_src.contains("UiArt."), "helper 不反向引用 UiArt")
	for token in ["Node", "Control", "get_node", "add_child", "TextureRect", "_style_cache"]:
		assert_false(helper_src.contains(token), "helper 不碰 %s" % token)
	for fname in [
		"func paper_tile() -> Texture2D",
		"func scene_background_texture() -> Texture2D",
		"func soft_shadow() -> Texture2D",
		"func pedestal() -> Texture2D",
		"func hit_spark() -> Texture2D",
		"func _spark_sdf(p: Vector2) -> float",
	]:
		assert_true(helper_src.contains("static %s" % fname), "helper 的 %s 是 static" % fname)
		assert_true(art_src.contains(fname), "UiArt 保留同名薄委托 %s" % fname)
	assert_false(art_src.contains("Image.create("), "UiArt 不再直接生成贴图像素")
	assert_true(art_src.contains("if tex == paper_tile():"), "make_background 纸底比较改比 paper_tile()")
	assert_true(art_src.contains("return UiArtTextures.paper_tile()"), "paper_tile 走薄委托")
