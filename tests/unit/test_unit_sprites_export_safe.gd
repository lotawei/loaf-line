extends GutTest

## 精灵资源存在性必须走 ResourceLoader：导出包里 .png 只剩 .ctex 与 .png.import，
## 源 .png 不作为文件存在，FileAccess.file_exists 在导出包会误判为 false。

const SCRIPT_PATH := "res://view/unit_sprites.gd"
const KNOWN_ID := "snore_cotton"


func test_has_formal_sprite_true_for_known_id() -> void:
	assert_true(UnitSprites.has_formal_sprite(KNOWN_ID))


func test_has_formal_sprite_false_for_unknown_id() -> void:
	assert_false(UnitSprites.has_formal_sprite("no_such_unit_zzz"))


func test_all_lean_formal_true() -> void:
	assert_true(UnitSprites.all_lean_formal(), "六只瘦循环正式精灵应都在且可被资源加载器找到")


func test_load_idle_texture_returns_texture_for_known_id() -> void:
	var tex := UnitSprites.load_idle_texture(KNOWN_ID)
	assert_not_null(tex)
	assert_true(tex is Texture2D)
	if tex != null:
		assert_gt(tex.get_width(), 0)
		assert_gt(tex.get_height(), 0)


func test_load_idle_texture_null_for_unknown_id() -> void:
	assert_null(UnitSprites.load_idle_texture("no_such_unit_zzz"))


func test_load_state_frames_still_works() -> void:
	var frames := UnitSprites.load_state_frames(KNOWN_ID, "idle")
	assert_gt(frames.size(), 0, "待机帧表应能正常加载")
	if frames.size() > 0:
		assert_true(frames[0] is AtlasTexture)


func test_texture_checks_do_not_use_file_access() -> void:
	var f := FileAccess.open(SCRIPT_PATH, FileAccess.READ)
	assert_not_null(f)
	if f == null:
		return
	var src := f.get_as_text()
	assert_true(src.find("ResourceLoader.exists") >= 0, "纹理存在性必须用 ResourceLoader.exists（导出包可用）")
	for line in src.split("\n"):
		if line.strip_edges().begins_with("#"):
			continue
		if line.find("FileAccess.file_exists") < 0:
			continue
		var is_texture := (
			line.find(".png") >= 0
			or line.find("idle_frame_path") >= 0
			or line.find("sheet_path") >= 0
		)
		assert_false(is_texture, "纹理路径不能用 FileAccess.file_exists：%s" % line)
