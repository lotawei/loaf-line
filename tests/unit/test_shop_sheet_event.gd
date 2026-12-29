extends GutTest

## shop-sheet-event-extract：商店浮层事件条块从 view/shop_sheet_build.gd 拆到 view/shop_sheet_event.gd 后的行为契约。
## 只验证原样搬迁（节点名 / 文案 / 样式 / 信号接线 / 薄委托同源 / 源码红线），不引入新规则。

const HOST_SRC := "res://view/shop_sheet_build.gd"
const HELPER_SRC := "res://view/shop_sheet_event.gd"

var _rec: Dictionary = {}


func before_each() -> void:
	_rec = {}
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func _hooks() -> Dictionary:
	return {
		"on_reroll": func() -> void: _rec["on_reroll"] = int(_rec.get("on_reroll", 0)) + 1,
		"on_accept": func() -> void: _rec["on_accept"] = int(_rec.get("on_accept", 0)) + 1,
		"on_skip": func() -> void: _rec["on_skip"] = int(_rec.get("on_skip", 0)) + 1,
		"on_auto": func() -> void: _rec["on_auto"] = int(_rec.get("on_auto", 0)) + 1,
		"on_sell": func() -> void: _rec["on_sell"] = int(_rec.get("on_sell", 0)) + 1,
		"on_cta": func() -> void: _rec["on_cta"] = int(_rec.get("on_cta", 0)) + 1,
	}


func _bare_host() -> ShopSheet:
	var bare := ShopSheet.new()
	bare.body = VBoxContainer.new()
	add_child_autofree(bare.body)
	return bare


func test_event_band_nodes_text_size_and_hooks_baseline() -> void:
	var bare := _bare_host()
	ShopSheetEvent.event_band(bare, _hooks())
	var event_panel := bare.body.find_child("EventBand", true, false) as PanelContainer
	assert_not_null(event_panel)
	assert_eq(event_panel, bare.event_panel)
	var ev_sb := event_panel.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(ev_sb)
	assert_eq(ev_sb.bg_color, Color(UiArt.COL_WOOD_DK, 0.55), "事件条底色")
	assert_eq(ev_sb.corner_radius_top_left, UiThemeConfig.radius("md"))
	assert_eq(ev_sb.border_width_left, 0, "事件条无描边")
	var row := event_panel.get_child(0) as HBoxContainer
	assert_not_null(row)
	assert_eq(row, bare.event_row)
	assert_eq(row.alignment, BoxContainer.ALIGNMENT_CENTER)
	assert_eq(row.get_theme_constant("separation"), UiThemeConfig.spacing("sm"))
	var ev_scroll := event_panel.find_child("EventTextScroll", true, false) as ScrollContainer
	assert_not_null(ev_scroll)
	assert_eq(ev_scroll, bare.event_scroll)
	assert_eq(ev_scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_AUTO)
	assert_eq(ev_scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED)
	assert_eq(
		ev_scroll.custom_minimum_size, Vector2(0.0, float(UiThemeConfig.font_size("caption") + 6))
	)
	var ev_label := ev_scroll.find_child("EventLabel", true, false) as Label
	assert_not_null(ev_label)
	assert_eq(ev_label, bare.event_label)
	assert_eq(ev_label.autowrap_mode, TextServer.AUTOWRAP_OFF, "事件文案不折行")
	assert_eq(ev_label.clip_text, false)
	assert_eq(ev_label.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	assert_eq(ev_label.get_theme_color("font_color"), UiArt.COL_PAPER_HI)
	assert_eq(bare.accept.text, I18n.t("shop.accept"))
	assert_eq(bare.accept.custom_minimum_size, Vector2(100, 28), "接受按钮矮高")
	assert_eq(bare.skip.text, I18n.t("shop.skip"))
	assert_eq(bare.skip.custom_minimum_size, Vector2(72, 28), "跳过按钮矮高")
	assert_not_null(bare.accept.icon)
	assert_not_null(bare.skip.icon)
	assert_eq(bare.accept.get_parent(), bare.event_row)
	assert_eq(bare.skip.get_parent(), bare.event_row)
	for pair in [["on_accept", bare.accept], ["on_skip", bare.skip]]:
		var btn: Button = pair[1]
		assert_eq(btn.pressed.get_connections().size(), 1, "%s 接一个回调" % str(pair[0]))
		btn.pressed.emit()
		assert_eq(int(_rec.get(pair[0], 0)), 1, "点按钮触发 hooks.%s" % str(pair[0]))


func test_refresh_event_label_scroll_width_and_reset_baseline() -> void:
	var bare := _bare_host()
	ShopSheetEvent.event_band(bare, _hooks())
	var label := bare.event_label
	var scroll := bare.event_scroll
	label.text = "测试事件文案 abc"
	ShopSheetEvent.refresh_event_label_scroll(bare)
	var font: Font = label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var text_w := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	assert_eq(label.custom_minimum_size, Vector2(ceili(text_w) + 2, 0.0), "按实际字宽撑开")
	scroll.scroll_horizontal = 40
	ShopSheetEvent.refresh_event_label_scroll(bare)
	assert_eq(scroll.scroll_horizontal, 0, "刷新后横滑归零")
	## 空 label / null 滚动容器不崩
	var null_label_host := ShopSheet.new()
	ShopSheetEvent.refresh_event_label_scroll(null_label_host)
	bare.event_scroll = null
	label.text = ""
	ShopSheetEvent.refresh_event_label_scroll(bare)
	assert_eq(label.custom_minimum_size, Vector2(ceili(0.0) + 2, 0.0))


func test_apply_event_action_style_and_event_style_baseline() -> void:
	ShopSheetEvent.apply_event_action_style(null)
	var btn := Button.new()
	add_child_autofree(btn)
	btn.custom_minimum_size = Vector2(90, 26)
	ShopSheetEvent.apply_event_action_style(btn)
	assert_eq(btn.size_flags_vertical, Control.SIZE_SHRINK_CENTER)
	assert_eq(btn.custom_minimum_size, Vector2(90, 26), "样式不改最小尺寸")
	assert_eq(btn.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := btn.get_theme_stylebox(state) as StyleBoxFlat
		assert_not_null(sb, "%s 样式存在" % state)
		assert_eq(sb.border_width_left, 0, "%s 无描边" % state)
		assert_eq(sb.border_width_top, 0)
	var normal_sb := btn.get_theme_stylebox("normal") as StyleBoxFlat
	var pressed_sb := btn.get_theme_stylebox("pressed") as StyleBoxFlat
	assert_eq(normal_sb.content_margin_top, pressed_sb.content_margin_top, "按下不上下挪边距")
	var h := UiThemeConfig.spacing("sm")
	var v := UiThemeConfig.spacing("xs")
	assert_eq(normal_sb.content_margin_left, float(h))
	assert_eq(normal_sb.content_margin_top, float(v))
	## 有图标时 icon_max_width 16，无图标不装
	var with_icon := ShopSheetEvent.event_action_button("y", Vector2(100, 28), "accept")
	assert_eq(with_icon.text, "y")
	assert_eq(with_icon.custom_minimum_size, Vector2(100, 28))
	assert_not_null(with_icon.icon)
	assert_eq(with_icon.get_theme_constant("icon_max_width"), 16)
	var no_icon := ShopSheetEvent.event_action_button("z", Vector2(72, 28), "")
	assert_eq(no_icon.icon, null, "空 icon 不装图标")
	assert_eq(no_icon.get_theme_constant("icon_max_width"), 0)
	## event_style 基线
	var ev_style := ShopSheetEvent.event_style() as StyleBoxFlat
	assert_not_null(ev_style)
	assert_eq(ev_style.border_width_left, 0, "事件条样式无描边")
	assert_eq(ev_style.bg_color, Color(UiArt.COL_WOOD_DK, 0.55))
	assert_eq(ev_style.corner_radius_top_left, UiThemeConfig.radius("md"))
	assert_eq(ev_style.content_margin_left, float(UiThemeConfig.spacing("md")))
	assert_eq(ev_style.content_margin_top, float(UiThemeConfig.spacing("xs")))
	assert_eq(ev_style.anti_aliasing, true)


func test_host_delegates_and_helper_direct_build_match() -> void:
	## 宿主（ShopSheetBuild）5 个同名 static 薄委托转到 ShopSheetEvent
	var via_host := ShopSheetBuild.event_style() as StyleBoxFlat
	var via_helper := ShopSheetEvent.event_style() as StyleBoxFlat
	assert_eq(via_host.bg_color, via_helper.bg_color)
	assert_eq(via_host.corner_radius_top_left, via_helper.corner_radius_top_left)
	var b1 := ShopSheetBuild.event_action_button("q", Vector2(80, 28), "skip")
	var b2 := ShopSheetEvent.event_action_button("q", Vector2(80, 28), "skip")
	assert_eq(b1.text, b2.text)
	assert_eq(b1.custom_minimum_size, b2.custom_minimum_size)
	assert_eq(b1.get_theme_font_size("font_size"), b2.get_theme_font_size("font_size"))
	assert_eq(b1.icon == null, b2.icon == null)

	var host_a := _bare_host()
	ShopSheetBuild.event_band(host_a, _hooks())
	var host_b := _bare_host()
	ShopSheetEvent.event_band(host_b, _hooks())
	for key in ["event_panel", "event_row", "event_scroll", "event_label", "accept", "skip"]:
		assert_not_null(host_a.get(key), "ShopSheetBuild 薄委托建 %s" % key)
		assert_eq(
			(host_a.get(key) as Control).get_class(),
			(host_b.get(key) as Control).get_class(),
			"%s 节点类型同源" % key
		)
	## 显式命名的节点名同源（event_row/accept/skip 是自动名 @Node@N，跨实例编号不同）
	for key in ["event_panel", "event_scroll", "event_label"]:
		assert_eq(
			(host_a.get(key) as Control).name, (host_b.get(key) as Control).name, "%s 节点名同源" % key
		)
	assert_eq(host_a.accept.text, host_b.accept.text)
	assert_eq(host_a.skip.text, host_b.skip.text)
	assert_eq(host_a.accept.custom_minimum_size, host_b.accept.custom_minimum_size)

	## refresh / apply 薄委托与 helper 同源
	host_a.event_label.text = "薄委托 abc"
	host_b.event_label.text = "薄委托 abc"
	ShopSheetBuild.refresh_event_label_scroll(host_a)
	ShopSheetEvent.refresh_event_label_scroll(host_b)
	assert_eq(host_a.event_label.custom_minimum_size, host_b.event_label.custom_minimum_size)
	var btn_a := Button.new()
	var btn_b := Button.new()
	add_child_autofree(btn_a)
	add_child_autofree(btn_b)
	ShopSheetBuild.apply_event_action_style(btn_a)
	ShopSheetEvent.apply_event_action_style(btn_b)
	assert_eq(btn_a.get_theme_font_size("font_size"), btn_b.get_theme_font_size("font_size"))
	assert_eq(
		(btn_a.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_top,
		(btn_b.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_top
	)

	## 真实宿主 build()（经 ShopSheetBuild 薄委托）事件条仍就位
	var parent := Control.new()
	add_child_autofree(parent)
	var sheet := ShopSheet.new()
	sheet.build(parent, _hooks())
	assert_not_null(sheet.event_panel)
	assert_eq(sheet.event_panel.name, "EventBand")
	assert_eq(sheet.event_label.text, "", "事件文案默认空串，由商店刷新填")


func test_source_contract_thin_delegates_constants_and_line_locks() -> void:
	var host_src := FileAccess.get_file_as_string(HOST_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	for call in [
		"ShopSheetEvent.event_band(host, hooks)",
		"ShopSheetEvent.refresh_event_label_scroll(host)",
		"ShopSheetEvent.apply_event_action_style(btn)",
		"return ShopSheetEvent.event_action_button(text, min_size, icon)",
		"return ShopSheetEvent.event_style()",
	]:
		assert_true(host_src.contains(call), "宿主薄委托缺失：%s" % call)
		assert_eq(host_src.count(call), 1, "薄委托只出现一次：%s" % call)
	## 宿主不再保留已迁出的实现体
	assert_false(host_src.contains('event_panel.name = "EventBand"'), "事件条构建体已迁出")
	assert_false(host_src.contains('event_scroll.name = "EventTextScroll"'), "事件滚动构建体已迁出")
	assert_false(host_src.contains("sb.bg_color = Color(UiArt.COL_WOOD_DK, 0.55)"), "事件条样式已迁出")
	assert_false(host_src.contains("btn_paper_normal"), "事件按钮样式已迁出")
	assert_true(helper_src.contains('event_panel.name = "EventBand"'))
	assert_true(helper_src.contains('event_scroll.name = "EventTextScroll"'))
	assert_true(helper_src.contains("sb.bg_color = Color(UiArt.COL_WOOD_DK, 0.55)"))
	## 常量：真值在 helper，宿主留别名
	assert_eq(ShopSheetBuild.EVENT_ACTION_SIZE, ShopSheetEvent.EVENT_ACTION_SIZE)
	assert_eq(ShopSheetBuild.EVENT_ACTION_SIZE, Vector2(100.0, 28.0))
	assert_eq(ShopSheetBuild.EVENT_SKIP_SIZE, ShopSheetEvent.EVENT_SKIP_SIZE)
	assert_eq(ShopSheetBuild.EVENT_SKIP_SIZE, Vector2(72.0, 28.0))
	assert_eq(ShopSheet.EVENT_ACTION_SIZE, ShopSheetEvent.EVENT_ACTION_SIZE)
	## helper：全 static、无内部类、不反向引用宿主 class_name（ShopSheetBuild / ShopSheet.）
	assert_true(helper_src.contains("class_name ShopSheetEvent"))
	assert_false(helper_src.contains("extends ShopSheet"), "helper 不 extends 宿主")
	assert_false(helper_src.contains("ShopSheetBuild"), "helper 不引用 ShopSheetBuild")
	assert_false(helper_src.contains("ShopSheet."), "helper 不引用 ShopSheet class_name")
	assert_false(helper_src.contains("ShopSheet\n"), "helper 不提及 ShopSheet class_name")
	for raw in helper_src.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("func "):
			assert_true(false, "helper 含非 static 函数：%s" % line)
		assert_false(line.begins_with("class "), "helper 不声明内部类")
	## 行数锁
	var host_lines := _count_lines(host_src)
	var helper_lines := _count_lines(helper_src)
	assert_true(host_lines <= 150, "shop_sheet_build.gd ≤150 行（实际 %d）" % host_lines)
	assert_true(helper_lines <= 120, "shop_sheet_event.gd ≤120 行（实际 %d）" % helper_lines)


func _count_lines(src: String) -> int:
	var lines := src.split("\n")
	while lines.size() > 0 and (lines[lines.size() - 1] == "" or lines[lines.size() - 1] == "\n"):
		lines.remove_at(lines.size() - 1)
	return lines.size()
