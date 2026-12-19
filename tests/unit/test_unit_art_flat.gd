extends GutTest

## 扁平矢量棋子（art/units_flat）接入契约：
##   1) 24 只合成图在、512×512、带 mipmap、走 ResourceLoader（导出包只剩 .ctex）；
##   2) UnitSprites 薄适配：待机立绘优先返回 512 合成图，接口不变；
##   3) 矢量 ≥128 宽 → LINEAR_WITH_MIPMAPS 平滑缩放，像素小板 → NEAREST；
##   4) parts.json 的 z 序 / rect / 部件文件齐全（拆件拼合的底账，缺一张就算坏）。

const SCRIPT_PATH := "res://view/unit_art_flat.gd"
const IDS := [
	"snore_cotton",
	"possum_flop",
	"hamster_cheek",
	"corgi_wiggle",
	"otter_towel",
	"sparrow_chorus",
	"shiba_sigh",
	"snakehead_guard",
	"capybara_drift",
	"fox_envy",
	"owl_tilt",
	"whale_float",
	"beaver_grind",
	"raccoon_balance",
	"weasel_karma",
	"pig_fortune",
	"dolphin_grace",
	"mole_blur",
	"squirrel_hoard",
	"pony_misstep",
	"ostrich_cover",
	"badger_grit",
	"snake_extra",
	"snail_wait",
]


func test_all_twentyfour_composites_exist_and_are_512() -> void:
	for unit_id in IDS:
		assert_true(UnitArtFlat.has_art(unit_id), "%s 应有扁平矢量合成图" % unit_id)
		var tex := UnitArtFlat.load_composite(unit_id)
		assert_not_null(tex, "%s 合成图应能加载" % unit_id)
		if tex == null:
			continue
		assert_eq(tex.get_width(), UnitArtFlat.SIZE, "%s 合成图宽 512" % unit_id)
		assert_eq(tex.get_height(), UnitArtFlat.SIZE, "%s 合成图高 512" % unit_id)
		var img := tex.get_image()
		assert_not_null(img, "%s 能取到像素（mipmap 由运行时生成）" % unit_id)
		if img != null:
			assert_true(img.has_mipmaps(), "%s 合成图应带 mipmap（平滑缩放不闪）" % unit_id)


func test_unknown_unit_has_no_flat_art() -> void:
	assert_false(UnitArtFlat.has_art("no_such_unit_zzz"))
	assert_false(UnitArtFlat.has_art(""))
	assert_null(UnitArtFlat.load_composite("no_such_unit_zzz"))


func test_unit_sprites_adapter_serves_flat_art() -> void:
	for unit_id in IDS:
		assert_true(UnitSprites.has_flat_art(unit_id), "%s 走扁平矢量" % unit_id)
		var tex := UnitSprites.load_idle_texture(unit_id)
		assert_not_null(tex, "%s 待机立绘不应为空" % unit_id)
		if tex != null:
			assert_eq(tex.get_width(), UnitArtFlat.SIZE, "%s 待机立绘 = 512 合成图" % unit_id)


func test_texture_filters_smooth_for_vector_pixel_for_icons() -> void:
	var flat := UnitArtFlat.load_composite("otter_towel")
	assert_eq(
		UnitArtFlat.filter_for(flat),
		CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
		"矢量合成图 → 线性 + mipmap（NEAREST 会把矢量边缘切出锯齿）"
	)
	var pixel := UnitSprites.load_state_frames("snore_cotton", "idle")
	assert_gt(pixel.size(), 0, "旧 64×64 帧表仍在，作为兜底")
	var atlas := pixel[0] as AtlasTexture
	assert_not_null(atlas)
	if atlas != null:
		assert_eq(
			UnitArtFlat.filter_for(atlas), CanvasItem.TEXTURE_FILTER_NEAREST, "像素小板保持 NEAREST"
		)
	assert_eq(UnitArtFlat.filter_for(null), CanvasItem.TEXTURE_FILTER_NEAREST, "没贴图时退回 NEAREST")


func test_foot_pad_matches_baseline_248_of_256() -> void:
	assert_almost_eq(UnitArtFlat.FOOT_PAD_RATIO, 8.0 / 256.0, 0.00001, "脚底基线 y=248 → 框底留白 8/256")


func test_parts_meta_lists_every_part_file() -> void:
	var units: Dictionary = UnitArtFlat.parts_doc().get("units", {})
	assert_eq(units.size(), IDS.size(), "parts.json 应列全 24 只（旧 6 + 哲学系 18）")
	var total := 0
	for unit_id in IDS:
		var meta := UnitArtFlat.unit_meta(unit_id)
		assert_false(meta.is_empty(), "%s 在 parts.json 里有条目" % unit_id)
		var parts: Array = meta.get("parts", [])
		assert_gt(parts.size(), 0, "%s 有拆件" % unit_id)
		var z: Array = meta.get("z", [])
		assert_eq(z.size(), parts.size(), "%s 的 z 序与部件数一致" % unit_id)
		for part in parts:
			var pname := str(part.get("name", ""))
			total += 1
			assert_true(UnitArtFlat.has_part(unit_id, pname), "%s/%s.png 应存在" % [unit_id, pname])
			assert_gt(int(part.get("w", 0)), 0, "%s/%s 有 rect 宽" % [unit_id, pname])
	assert_eq(total, 232, "232 张 @2x 拆件全部登记（旧 6 只 57 + 首批 6 只 59 + 二/三批 12 只 116）")


func test_texture_checks_do_not_use_file_access() -> void:
	## 导出包里 .png 只剩 .ctex：贴图存在性必须问 ResourceLoader，不能查文件。
	var f := FileAccess.open(SCRIPT_PATH, FileAccess.READ)
	assert_not_null(f)
	if f == null:
		return
	var src := f.get_as_text()
	assert_true(
		src.find("GameAssets.exists") >= 0 or src.find("ResourceLoader.exists") >= 0,
		"合成图 / 拆件存在性走 ResourceLoader（经 GameAssets.exists，导出包安全）"
	)
	for line in src.split("\n"):
		if line.strip_edges().begins_with("#"):
			continue
		if line.find("FileAccess.file_exists") < 0:
			continue
		var is_texture := (
			line.find(".png") >= 0
			or line.find("composite_path") >= 0
			or line.find("part_path") >= 0
		)
		assert_false(is_texture, "贴图路径不能用 FileAccess.file_exists：%s" % line)
