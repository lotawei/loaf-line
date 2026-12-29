extends GutTest

## 看板娘换森系精灵（Blender 渲染三层贴图）契约：
## - `art/ui/elf_lady_{base,eyes,hair}.png` 存在、同画幅 600×880（300×440 设计坐标 2x）；
## - `BossLady.BASE_TEX/EYES_TEX/HAIR_TEX` 已接线且同尺寸；三层分别为 Control 自绘层（非 TextureRect）；
## - 眼睛层 alpha 包围盒落在脸部区域（避免层偏移错位）。

const LAYERS := [
	["base", "res://art/ui/elf_lady_base.png"],
	["eyes", "res://art/ui/elf_lady_eyes.png"],
	["hair", "res://art/ui/elf_lady_hair.png"],
]


func test_elf_textures_exist_and_share_frame_size() -> void:
	for entry in LAYERS:
		var path: String = entry[1]
		assert_true(FileAccess.file_exists(path), "缺少看板娘贴图：%s" % path)
		var tex: Texture2D = load(path) as Texture2D
		assert_not_null(tex, "%s 应可 load 为 Texture2D" % path)
		if tex != null:
			assert_eq(tex.get_size(), Vector2(600, 880), "%s 画幅 = 600×880（300×440 的 2x）" % path)
	assert_not_null(BossLady.BASE_TEX, "BossLady.BASE_TEX 接线")
	assert_not_null(BossLady.EYES_TEX, "BossLady.EYES_TEX 接线")
	assert_not_null(BossLady.HAIR_TEX, "BossLady.HAIR_TEX 接线")


func test_boss_lady_layers_are_controls_not_texturerect() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var boss := BossLady.new()
	boss.size = BossLady.DESIGN_SIZE
	host.add_child(boss)
	boss.set_process(false)
	assert_eq(boss.get_child_count(), 2, "BossLady = 后发 + 眼睛两个自绘贴图层")
	var eyes := boss.eyes_layer()
	var hair := boss.tail_layer()
	assert_not_null(eyes, "眼睛层 BossEyes 存在")
	assert_not_null(hair, "后发层 BossTail 存在")
	assert_false(eyes is TextureRect, "眼睛层不是 TextureRect（Control 自绘）")
	assert_false(hair is TextureRect, "后发层不是 TextureRect（Control 自绘）")
	assert_true(hair.show_behind_parent, "后发层画在本体之后（show_behind_parent）")


func test_eyes_layer_sits_on_face_region() -> void:
	var img := BossLady.EYES_TEX.get_image()
	assert_not_null(img, "眼睛层可取 image")
	if img == null:
		return
	var used := img.get_region(Rect2i(0, 0, 600, 880))
	var bbox_found := false
	var min_x := 600
	var min_y := 880
	var max_x := 0
	var max_y := 0
	for y in range(0, 880, 2):
		for x in range(0, 600, 2):
			if used.get_pixel(x, y).a > 0.1:
				bbox_found = true
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	assert_true(bbox_found, "眼睛层非空")
	# 设计坐标 /2：眼睛应在头部区域 x 70..170, y 100..200 内
	assert_gte(min_x, 140, "眼睛层不越出脸部左侧")
	assert_lte(max_x, 340, "眼睛层不越出脸部右侧")
	assert_gte(min_y, 200, "眼睛层不越出头部上侧")
	assert_lte(max_y, 400, "眼睛层不越出头部下侧")
