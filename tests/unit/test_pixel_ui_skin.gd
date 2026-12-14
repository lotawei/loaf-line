extends GutTest

## 像素风 UI 皮肤契约（designs/pixel-ui-spec.md）：
## 24 色板、无描边（所有覆盖样式都是 9-slice StyleBoxTexture 或空样式）、
## 硬投影 / 硬像素（alpha 只有 0/255）、贴图边缘不存在闭合单色描边环。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const APP_SHELL := preload("res://view/app_shell.tscn")
const PIXEL_DIR := "res://art/ui/pixel/"
const MANIFEST_PATH := "res://art/ui/pixel/manifest.json"

const PALETTE := [
	"#3B2A28",
	"#241811",
	"#6A4338",
	"#B5784E",
	"#E8B889",
	"#C4A06A",
	"#FFF6E6",
	"#F7E8CE",
	"#EAD3AE",
	"#D1B184",
	"#E0C79E",
	"#F6C7B0",
	"#F29AA8",
	"#C85A6A",
	"#9C3446",
	"#F5D15A",
	"#EE8640",
	"#B4561F",
	"#F7B065",
	"#7DAF5A",
	"#3F6F3A",
	"#7EC8C4",
	"#3A7A8C",
	"#9A8378",
]


func test_palette_is_24_colors_all_used_by_ui_art() -> void:
	assert_eq(PALETTE.size(), 24, "主色板 24 色")
	var unique: Dictionary = {}
	for hex in PALETTE:
		unique[hex] = true
	assert_eq(unique.size(), 24, "色板不重复")
	var consts: Array = [
		UiArt.COL_OUTLINE,
		UiArt.COL_SHADOW,
		UiArt.COL_WOOD_DK,
		UiArt.COL_WOOD,
		UiArt.COL_WOOD_LT,
		UiArt.COL_KRAFT,
		UiArt.COL_PAPER_HI,
		UiArt.COL_PAPER,
		UiArt.COL_PAPER_MID,
		UiArt.COL_PAPER_DEEP,
		UiArt.COL_PAPER_LINE,
		UiArt.COL_BELLY,
		UiArt.COL_PINK_LT,
		UiArt.COL_PINK,
		UiArt.COL_ROSE_DK,
		UiArt.COL_YELLOW,
		UiArt.COL_ACCENT,
		UiArt.COL_ACCENT_DK,
		UiArt.COL_ACCENT_LT,
		UiArt.COL_LEAF,
		UiArt.COL_LEAF_DK,
		UiArt.COL_TEAL_LT,
		UiArt.COL_TEAL_DK,
		UiArt.COL_GREY,
	]
	for c in consts:
		var hex := "#%s" % (c as Color).to_html(false).to_upper()
		assert_true(PALETTE.has(hex), "UiArt 常量 %s 须落在 24 色板内" % hex)
	## 兼容旧名全部映射回色板
	for c in [
		UiArt.COL_INK,
		UiArt.COL_WOOD_DARK,
		UiArt.COL_CREAM,
		UiArt.COL_CARD,
		UiArt.COL_LINE,
		UiArt.COL_SURFACE,
		UiArt.COL_TEAL,
		UiArt.COL_BASE_RIM
	]:
		var hex := "#%s" % (c as Color).to_html(false).to_upper()
		assert_true(PALETTE.has(hex), "旧名兼容常量 %s 须落在 24 色板内" % hex)


func test_manifest_textures_exist_and_are_hard_pixel() -> void:
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	assert_true(manifest is Dictionary, "art/ui/pixel/manifest.json 须存在且可解析")
	var data: Dictionary = manifest
	assert_gte(data.size(), 20, "生成脚本应产出整套 9-slice 贴图")
	for key in data.keys():
		var tex: Texture2D = UiArt.pixel_texture(str(key))
		assert_not_null(tex, "贴图缺失：%s" % key)
		if tex == null:
			continue
		var img: Image = tex.get_image()
		assert_eq(img.get_format(), Image.FORMAT_RGBA8, "%s 须为无损 RGBA" % key)
		## 硬像素：alpha 只有 0 / 255（无抗锯齿、无半透明玻璃）
		var bad := 0
		for y in img.get_height():
			for x in img.get_width():
				var a := img.get_pixel(x, y).a
				if a > 0.004 and a < 0.996:
					bad += 1
		assert_eq(bad, 0, "%s 不许有半透明抗锯齿像素" % key)


func test_slice_textures_have_no_closed_monochrome_outline() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	for key in manifest.keys():
		var entry: Dictionary = manifest[key]
		if bool(entry.get("sprite", false)):
			continue
		var tex: Texture2D = UiArt.pixel_texture(str(key))
		if tex == null:
			continue
		var img: Image = tex.get_image()
		var w := img.get_width()
		var h := img.get_height()
		var rings: Dictionary = {}
		var inner: Dictionary = {}
		for y in h:
			for x in w:
				if img.get_pixel(x, y).a < 0.5:
					continue
				if _is_boundary(img, x, y):
					rings[img.get_pixel(x, y).to_html(true)] = true
				elif x >= 2 and y >= 2 and x < w - 2 and y < h - 2:
					inner[img.get_pixel(x, y).to_html(true)] = true
		if rings.size() == 1:
			var only: String = rings.keys()[0]
			assert_true(inner.has(only), "%s：边界是单色闭合描边环（违反无描边硬规则）" % key)


func test_form_styles_are_outline_free_pixel_slices() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	await _assert_no_outlined_stylebox(demo, "run_demo")
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await _assert_no_outlined_stylebox(shell, "app_shell")


func test_pixel_buttons_use_hard_shadow_and_press_sink() -> void:
	var st := UiArt.button_styles("primary")
	var normal := st["normal"] as StyleBoxTexture
	var pressed := st["pressed"] as StyleBoxTexture
	assert_not_null(normal)
	assert_not_null(pressed)
	assert_eq(str(normal.get_meta("pixel", "")), "btn_primary_normal")
	assert_gte(normal.expand_margin_right, 2.0, "正常态右下沉 2px 单一硬投影")
	assert_lte(pressed.expand_margin_right, 1.0, "按下态投影收掉（内陷）")
	assert_gt(pressed.content_margin_top, normal.content_margin_top, "按下文字下沉 2px")
	assert_eq(normal.axis_stretch_horizontal, StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH)


func test_selected_bench_and_ghost_styles_switch_color_not_outline() -> void:
	var selected := UiArt.wood_pad_state_style("selected") as StyleBoxTexture
	var empty := UiArt.wood_pad_state_style("empty") as StyleBoxTexture
	var ghost := UiArt.wood_pad_state_style("ghost") as StyleBoxTexture
	assert_eq(str(selected.get_meta("pixel", "")), "wood_pad_selected")
	assert_ne(selected.texture, empty.texture, "选中换整块底毡贴图，不是加描边")
	assert_ne(ghost.texture, empty.texture, "幽灵格换低对比贴图")
	for s in [selected, empty, ghost]:
		assert_true(s is StyleBoxTexture)
		assert_false(s is StyleBoxFlat)


func _is_boundary(img: Image, x: int, y: int) -> bool:
	var w := img.get_width()
	var h := img.get_height()
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if nx < 0 or ny < 0 or nx >= w or ny >= h:
			return true
		if img.get_pixel(nx, ny).a < 0.5:
			return true
	return false


func _assert_no_outlined_stylebox(root: Node, label: String) -> void:
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if not node is Control:
			continue
		var ctrl := node as Control
		if not ctrl.has_theme_stylebox_override("panel"):
			continue
		var sb: StyleBox = ctrl.get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			var flat := sb as StyleBoxFlat
			var outlined := (
				flat.border_width_left > 0
				or flat.border_width_top > 0
				or flat.border_width_right > 0
				or flat.border_width_bottom > 0
			)
			assert_false(outlined, "%s：%s 仍有闭合描边" % [label, ctrl.name])
			assert_true(flat.corner_radius_top_left == 0, "%s：%s 不许平滑圆角" % [label, ctrl.name])
			assert_eq(flat.shadow_size, 0, "%s：%s 不许高斯柔影" % [label, ctrl.name])
		elif sb is StyleBoxTexture:
			var tex_style := sb as StyleBoxTexture
			assert_true(tex_style.texture != null, "%s：%s 贴图为空" % [label, ctrl.name])
		elif sb is StyleBoxEmpty:
			pass
		else:
			assert_true(false, "%s：%s 出现未像素化的样式 %s" % [label, ctrl.name, sb])
