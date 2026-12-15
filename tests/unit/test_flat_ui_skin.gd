extends GutTest

## 扁平矢量 UI 皮肤契约（与 pen.dev 扁平棋子同一设计语言）：
## 24 色暖色板、全部样式是代码生成 StyleBoxFlat（无描边 + 圆角 > 0 + 柔和投影）、
## 圆角 / 投影参数全部跟 data/ui/theme.json 走；不再贴像素 9-slice 贴图。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const APP_SHELL := preload("res://view/app_shell.tscn")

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


func after_each() -> void:
	UiThemeConfig.reset()
	UiThemeConfig.reload()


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


func test_every_flat_style_is_rounded_outline_free_with_soft_shadow() -> void:
	for name in UiArt.FLAT_FILLS.keys():
		var sb := UiArt.flat_style(str(name), 6, 6, 6, 6)
		assert_true(sb is StyleBoxFlat, "%s 须是代码生成 StyleBoxFlat（不再贴像素 9-slice）" % name)
		if not (sb is StyleBoxFlat):
			continue
		var flat := sb as StyleBoxFlat
		var borders := (
			flat.border_width_left
			+ flat.border_width_top
			+ flat.border_width_right
			+ flat.border_width_bottom
		)
		assert_eq(borders, 0, "%s 无描边（无描边硬规则）" % name)
		assert_gt(flat.corner_radius_top_left, 0, "%s 须有平滑圆角" % name)
		assert_true(flat.anti_aliasing, "%s 圆角抗锯齿" % name)
		assert_eq(str(flat.get_meta("flat", "")), str(name), "%s 记下样式名" % name)


func test_card_style_uses_theme_radius_and_soft_shadow() -> void:
	var sb := UiArt.flat_style("card_shop_normal", 6, 6, 6, 6) as StyleBoxFlat
	assert_not_null(sb)
	assert_eq(sb.corner_radius_top_left, UiThemeConfig.radius("md"), "卡面圆角跟 radius.md 走")
	assert_eq(sb.shadow_size, UiThemeConfig.shadow_blur(), "柔和投影 blur 跟 theme.json 走")
	assert_eq(sb.shadow_offset, Vector2(0.0, float(UiThemeConfig.shadow_offset_y())))
	assert_almost_eq(sb.shadow_color.a, UiThemeConfig.shadow_alpha(), 0.001, "柔影 alpha 0.18")
	assert_eq(UiThemeConfig.radius("md"), 12, "默认卡面圆角 12")
	assert_eq(UiThemeConfig.shadow_blur(), 8, "默认柔影 blur 8")
	assert_eq(UiThemeConfig.shadow_alpha(), 0.18, "默认柔影 alpha 0.18")


func test_shadow_and_radius_follow_theme_json_overrides() -> void:
	UiThemeConfig.use_data(
		{"shadow": {"blur": 13, "offset_y": 4, "alpha_pct": 30}, "radius": {"md": 19}}
	)
	var sb := UiArt.flat_style("card_shop_normal", 6, 6, 6, 6) as StyleBoxFlat
	assert_not_null(sb)
	assert_eq(sb.shadow_size, 13, "改 theme.shadow.blur 立刻生效")
	assert_eq(sb.shadow_offset, Vector2(0.0, 4.0))
	assert_almost_eq(sb.shadow_color.a, 0.30, 0.001)
	assert_eq(sb.corner_radius_top_left, 19, "改 theme.radius.md 立刻生效")


func test_buttons_have_primary_paper_and_text_tiers() -> void:
	var primary := UiArt.button_styles("primary")
	var normal := primary["normal"] as StyleBoxFlat
	var pressed := primary["pressed"] as StyleBoxFlat
	assert_not_null(normal)
	assert_not_null(pressed)
	assert_eq(str(normal.get_meta("flat", "")), "btn_primary_normal")
	assert_eq(normal.bg_color, UiArt.FLAT_FILLS["btn_primary_normal"], "主 CTA 实心焦糖橙")
	assert_eq(normal.corner_radius_top_left, UiThemeConfig.radius("lg"), "按钮圆角跟 radius.lg 走")
	assert_eq(normal.shadow_size, UiThemeConfig.shadow_blur(), "主 CTA 带柔和投影")
	assert_lt(pressed.shadow_size, normal.shadow_size, "按下投影收小贴地")
	assert_gt(pressed.content_margin_top, normal.content_margin_top, "按下文字下沉 2px")
	var paper := UiArt.button_styles("paper")["normal"] as StyleBoxFlat
	assert_not_null(paper)
	assert_ne(paper.bg_color, normal.bg_color, "次按钮是纸面淡底，不与主 CTA 抢眼")
	var ghost := UiArt.button_styles("ghost")["normal"] as StyleBoxFlat
	assert_not_null(ghost)
	assert_almost_eq(ghost.bg_color.a, 0.0, 0.001, "文字按钮常态无底")
	assert_eq(ghost.shadow_size, 0, "文字按钮无投影")
	var ghost_light := UiArt.button_styles("ghost_light")
	var gl_norm := ghost_light["normal"] as StyleBoxFlat
	assert_not_null(gl_norm)
	assert_almost_eq(gl_norm.bg_color.a, 0.0, 0.001, "深底文字按钮常态无底")
	assert_eq(gl_norm.shadow_size, 0, "深底文字按钮无投影")
	assert_gt((ghost_light["_font"] as Color).get_luminance(), 0.6, "深底文字按钮用浅纸字")
	assert_gt(((ghost_light["hover"] as StyleBoxFlat).bg_color).a, 0.05, "深底文字按钮悬停垫一层淡纸光")


func test_disabled_primary_is_muted_dark_not_beige_paper() -> void:
	var primary := UiArt.button_styles("primary")
	var normal := primary["normal"] as StyleBoxFlat
	var disabled := primary["disabled"] as StyleBoxFlat
	assert_not_null(disabled)
	if disabled != null:
		assert_eq(disabled.shadow_size, 0, "禁用主 CTA 不带投影")
		assert_lt(disabled.bg_color.get_luminance(), 0.3, "禁用主 CTA 是暗墨不是米色块")
		assert_ne(disabled.bg_color.r, normal.bg_color.r, "禁用态与可用焦糖橙明显不同")
		assert_almost_eq(disabled.bg_color.a, 0.55, 0.001, "禁用态半透明退后")
		assert_gt((primary["_disabled_font"] as Color).a, 0.0, "禁用态仍有可读但退后的字色")
		assert_lt((primary["_disabled_font"] as Color).a, 0.6, "禁用态字色明显弱于可用")


func test_pad_states_switch_fill_not_outline() -> void:
	var selected := UiArt.wood_pad_state_style("selected") as StyleBoxFlat
	var empty := UiArt.wood_pad_state_style("empty") as StyleBoxFlat
	var ghost := UiArt.wood_pad_state_style("ghost") as StyleBoxFlat
	assert_not_null(selected)
	assert_not_null(empty)
	assert_not_null(ghost)
	assert_eq(str(selected.get_meta("flat", "")), "wood_pad_selected")
	assert_ne(selected.bg_color, empty.bg_color, "选中换底色，不是加描边")
	assert_ne(ghost.bg_color, empty.bg_color, "幽灵格换低对比底色")
	for s in [selected, empty, ghost]:
		var flat := s as StyleBoxFlat
		assert_not_null(flat)
		if flat == null:
			continue
		var borders := (
			flat.border_width_left
			+ flat.border_width_top
			+ flat.border_width_right
			+ flat.border_width_bottom
		)
		assert_eq(borders, 0, "格位状态不描边")
		assert_eq(flat.corner_radius_top_left, UiThemeConfig.radius("md"))


func test_ui_tree_uses_only_flat_rounded_outline_free_styleboxes() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	await _assert_flat_styleboxes(demo, "run_demo")
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await _assert_flat_styleboxes(shell, "app_shell")


func _assert_flat_styleboxes(root: Node, label: String) -> void:
	var stack: Array = [root]
	var seen := 0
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
			seen += 1
			var borders := (
				flat.border_width_left
				+ flat.border_width_top
				+ flat.border_width_right
				+ flat.border_width_bottom
			)
			assert_eq(borders, 0, "%s：%s 仍有描边" % [label, ctrl.name])
			if flat.bg_color.a > 0.02:
				assert_gt(flat.corner_radius_top_left, 0, "%s：%s 缺圆角" % [label, ctrl.name])
		elif sb is StyleBoxEmpty:
			pass
		else:
			assert_true(false, "%s：%s 出现非扁平原生样式 %s" % [label, ctrl.name, sb])
	assert_gt(seen, 3, "%s：应扫到多块扁平样式面板" % label)
