extends GutTest

## shop-sheet-build-extract：view/shop_sheet.gd 的商店分段构建块拆到 view/shop_sheet_build.gd 后的行为契约。
## 只验证原样搬迁（节点名 / 文案 / 信号接线 / 薄委托同源 / 源码红线），不引入新规则。

const HOST_SRC := "res://view/shop_sheet.gd"
const HELPER_SRC := "res://view/shop_sheet_build.gd"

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


func _build() -> ShopSheet:
	var parent := Control.new()
	add_child_autofree(parent)
	var sheet := ShopSheet.new()
	sheet.build(parent, _hooks())
	return sheet


func test_build_nodes_text_min_size_and_hooks_wiring_baseline() -> void:
	var sheet := _build()
	var card := sheet.card as ShopSheet.FenceCard
	assert_not_null(card, "ShopCard 仍是宿主内嵌类 FenceCard")
	assert_eq(card.name, "ShopCard")
	assert_true(bool(card.get_meta("shop_fence", false)), "shop_fence meta 保留")
	assert_true(bool(card.get_meta("panel_frost", false)), "panel_frost meta 保留")
	var card_sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(card_sb)
	assert_eq(card_sb.border_width_left, 0, "栅栏卡无描边")

	var body := card.find_child("ShopBody", true, false) as VBoxContainer
	assert_not_null(body)
	assert_eq(body.get_theme_constant("separation"), UiThemeConfig.spacing("sm"))
	var header := body.find_child("ShopHeader", true, false) as HBoxContainer
	assert_not_null(header)
	assert_eq(header.get_theme_constant("separation"), UiThemeConfig.spacing("md"))
	var phase := header.find_child("ShopPhase", true, false) as Label
	assert_not_null(phase)
	assert_eq(phase.text, I18n.t("shop.phase", {"round": 1}))
	assert_eq(phase.get_theme_font_size("font_size"), UiThemeConfig.font_size("body"))
	assert_eq(phase.get_theme_color("font_color"), UiArt.COL_PAPER_HI)
	var tip := header.find_child("ShopTip", true, false) as Label
	assert_not_null(tip)
	assert_eq(tip.text, ShopSheet.shelf_tip(), "提示文案仍是 shop.tip 同源")
	assert_eq(tip.get_theme_font_size("font_size"), UiThemeConfig.font_size("small"))
	assert_eq(tip.get_theme_color("font_color"), Color(UiArt.COL_PAPER_HI, 0.62))
	assert_eq(sheet.reroll.text, I18n.t("shop.reroll"))
	assert_eq(sheet.reroll.custom_minimum_size, Vector2(120, 44))
	assert_eq(sheet.reroll.tooltip_text, I18n.t("shop.reroll_tooltip"))
	assert_not_null(sheet.reroll.icon, "刷新按钮图标保留")

	var event_panel := body.find_child("EventBand", true, false) as PanelContainer
	assert_not_null(event_panel)
	var ev_sb := event_panel.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(ev_sb)
	assert_eq(ev_sb.bg_color, Color(UiArt.COL_WOOD_DK, 0.55), "事件条底色")
	assert_eq(ev_sb.corner_radius_top_left, UiThemeConfig.radius("md"))
	assert_eq(ev_sb.border_width_left, 0, "事件条无描边")
	var ev_scroll := event_panel.find_child("EventTextScroll", true, false) as ScrollContainer
	assert_not_null(ev_scroll)
	assert_eq(ev_scroll, sheet.event_scroll)
	var ev_label := ev_scroll.find_child("EventLabel", true, false) as Label
	assert_not_null(ev_label)
	assert_eq(ev_label.autowrap_mode, TextServer.AUTOWRAP_OFF, "事件文案不折行")
	assert_eq(ev_label.clip_text, false)
	assert_eq(ev_label.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	assert_eq(sheet.accept.text, I18n.t("shop.accept"))
	assert_eq(sheet.accept.custom_minimum_size, Vector2(100, 28), "接受按钮矮高")
	assert_eq(sheet.skip.text, I18n.t("shop.skip"))
	assert_eq(sheet.skip.custom_minimum_size, Vector2(72, 28), "跳过按钮矮高")
	assert_not_null(sheet.accept.icon)
	assert_not_null(sheet.skip.icon)

	var offers_row := body.find_child("OffersRow", true, false) as HBoxContainer
	assert_not_null(offers_row)
	assert_eq(offers_row.alignment, BoxContainer.ALIGNMENT_CENTER)
	assert_eq(offers_row.get_theme_constant("separation"), UiThemeConfig.spacing("sm"))
	var bench_title := body.find_child("BenchTitle", true, false) as Label
	assert_not_null(bench_title)
	assert_eq(
		bench_title.text, I18n.t("shop.bench_title", {"count": RunEconomy.bench_slot_count()})
	)
	assert_eq(bench_title.get_theme_color("font_color"), Color(UiArt.COL_PAPER_HI, 0.92))
	var bench_scroll := body.find_child("ShopBenchRowScroll", true, false) as ScrollContainer
	assert_not_null(bench_scroll, "备战席滚动行仍由 BenchRowView.make_scroll_row 构建")
	assert_not_null(bench_scroll.find_child("ShopBenchRow", true, false) as HBoxContainer)
	assert_eq(sheet.bench_row, bench_scroll.find_child("ShopBenchRow", true, false))

	var action_row := body.find_child("ShopActionRow", true, false) as HBoxContainer
	assert_not_null(action_row)
	assert_eq(action_row.alignment, BoxContainer.ALIGNMENT_CENTER)
	assert_eq(action_row.get_theme_constant("separation"), UiThemeConfig.spacing("md"))
	var auto_btn := action_row.find_child("BtnAutoPlace", true, false) as Button
	var sell_btn := action_row.find_child("SellButton", true, false) as Button
	var go_btn := action_row.find_child("BtnShopCta", true, false) as Button
	assert_not_null(auto_btn)
	assert_not_null(sell_btn)
	assert_not_null(go_btn)
	assert_eq(auto_btn.text, ShopSheet.cta_auto())
	assert_eq(auto_btn.custom_minimum_size, Vector2(136, 46))
	assert_eq(auto_btn.tooltip_text, I18n.t("shop.tooltip_auto"))
	assert_eq(sell_btn.text, I18n.t("shop.sell"))
	assert_eq(sell_btn.custom_minimum_size, Vector2(100, 46))
	assert_eq(sell_btn.tooltip_text, I18n.t("shop.tooltip_sell"))
	assert_eq(go_btn.text, ShopSheet.cta_auto())
	assert_eq(go_btn.custom_minimum_size, Vector2(240, 54))
	assert_eq(go_btn.tooltip_text, I18n.t("shop.tooltip_auto"))
	assert_eq(go_btn, sheet.deploy_button(), "空场主 CTA 就是一键上阵")

	## 每个按钮一个 pressed 回调，emit 后落到对应 hook
	for pair in [
		["reroll", sheet.reroll],
		["accept", sheet.accept],
		["skip", sheet.skip],
		["auto", sheet.auto],
		["sell", sheet.sell],
		["cta", sheet.go],
	]:
		var btn: Button = pair[1]
		assert_eq(btn.pressed.get_connections().size(), 1, "%s 接一个回调" % str(pair[0]))
	assert_eq(sheet.auto, auto_btn)
	assert_eq(sheet.sell, sell_btn)
	assert_eq(sheet.go, go_btn)
	for pair in [
		["on_reroll", sheet.reroll],
		["on_accept", sheet.accept],
		["on_skip", sheet.skip],
		["on_auto", sheet.auto],
		["on_sell", sheet.sell],
		["on_cta", sheet.go],
	]:
		(pair[1] as Button).pressed.emit()
		assert_eq(int(_rec.get(pair[0], 0)), 1, "点按钮触发 hooks.%s" % str(pair[0]))


func test_event_label_scroll_width_and_event_action_style_baseline() -> void:
	var sheet := _build()
	var label := sheet.event_label
	var scroll := sheet.event_scroll
	label.text = "测试事件文案 abc"
	sheet.refresh_event_label_scroll()
	var font: Font = label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var text_w := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	assert_eq(label.custom_minimum_size, Vector2(ceili(text_w) + 2, 0.0), "按实际字宽撑开")
	scroll.scroll_horizontal = 40
	sheet.refresh_event_label_scroll()
	assert_eq(scroll.scroll_horizontal, 0, "刷新后横滑归零")

	## 空 label / null 按钮不崩（薄委托 + helper 都容错）
	ShopSheetBuild.refresh_event_label_scroll(ShopSheet.new())
	ShopSheetBuild.apply_event_action_style(null)
	ShopSheet.new().apply_event_action_style(null)

	var btn := Button.new()
	add_child_autofree(btn)
	btn.custom_minimum_size = Vector2(90, 26)
	sheet.apply_event_action_style(btn)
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


func test_helper_direct_build_matches_host_and_fence_card_kept_in_host() -> void:
	## helper 可直接对裸宿主调用，节点名 / 尺寸与宿主 build() 同源
	var bare := ShopSheet.new()
	bare.body = VBoxContainer.new()
	add_child_autofree(bare.body)
	ShopSheetBuild.header(bare, _hooks())
	ShopSheetBuild.event_band(bare, _hooks())
	ShopSheetBuild.shelf(bare)
	ShopSheetBuild.bench(bare)
	ShopSheetBuild.actions(bare, _hooks())
	for node_name in [
		"ShopHeader",
		"ShopPhase",
		"ShopTip",
		"EventBand",
		"EventTextScroll",
		"EventLabel",
		"OffersRow",
		"BenchTitle",
		"ShopBenchRowScroll",
		"ShopActionRow",
		"BtnAutoPlace",
		"SellButton",
		"BtnShopCta",
	]:
		assert_not_null(bare.body.find_child(node_name, true, false), "helper 直调建 %s" % node_name)
	assert_not_null(bare.phase)
	assert_not_null(bare.tip)
	assert_not_null(bare.reroll)
	assert_not_null(bare.event_panel)
	assert_not_null(bare.event_row)
	assert_not_null(bare.event_scroll)
	assert_not_null(bare.event_label)
	assert_not_null(bare.accept)
	assert_not_null(bare.skip)
	assert_not_null(bare.offers_row)
	assert_not_null(bare.action_row)
	assert_not_null(bare.auto)
	assert_not_null(bare.sell)
	assert_not_null(bare.go)
	assert_not_null(bare.bench_title)
	assert_not_null(bare.bench_row)

	var host_sheet := _build()
	for key in ["phase", "tip", "reroll", "accept", "skip", "auto", "sell", "go", "bench_title"]:
		var a: Control = bare.get(key)
		var b: Control = host_sheet.get(key)
		assert_eq(a.custom_minimum_size, b.custom_minimum_size, "%s 最小尺寸同源" % key)
	## 显式命名的节点名同源（reroll/accept/skip 是自动名 @Button@N，跨实例编号不同）
	for key in ["phase", "tip", "auto", "sell", "go", "bench_title"]:
		assert_eq(
			(bare.get(key) as Control).name, (host_sheet.get(key) as Control).name, "%s 节点名同源" % key
		)
	assert_eq(bare.auto.text, host_sheet.auto.text)
	assert_eq(bare.go.text, host_sheet.go.text)

	## 样式 / 文本按钮 helper 直调
	var ev_style := ShopSheetBuild.event_style() as StyleBoxFlat
	assert_not_null(ev_style)
	assert_eq(ev_style.border_width_left, 0, "事件条样式无描边")
	assert_eq(ev_style.bg_color, Color(UiArt.COL_WOOD_DK, 0.55))
	var ghost := ShopSheetBuild.text_button("x", Vector2(64, 32), "sell")
	assert_eq(ghost.text, "x")
	assert_eq(ghost.custom_minimum_size, Vector2(64, 32))
	assert_not_null(ghost.icon, "传 icon 时装图标")
	var ev_btn := ShopSheetBuild.event_action_button("y", Vector2(100, 28), "accept")
	assert_eq(ev_btn.text, "y")
	assert_eq(ev_btn.custom_minimum_size, Vector2(100, 28))
	assert_not_null(ev_btn.icon)
	var ev_has_icon := ShopSheetBuild.event_action_button("z", Vector2(72, 28), "")
	assert_eq(ev_has_icon.icon, null, "空 icon 不装图标")

	## FenceCard 内嵌类保留在宿主
	var host_src := FileAccess.get_file_as_string(HOST_SRC)
	assert_true(host_src.contains("class FenceCard:"), "FenceCard 仍在宿主")
	assert_true(host_src.contains("func apply_frame() -> void:"))
	assert_eq(host_sheet.card.get_class(), "PanelContainer")


func test_constants_alias_and_copy_static_same_source() -> void:
	assert_eq(ShopSheet.EVENT_ACTION_SIZE, ShopSheetBuild.EVENT_ACTION_SIZE)
	assert_eq(ShopSheet.EVENT_ACTION_SIZE, Vector2(100.0, 28.0))
	assert_eq(ShopSheet.EVENT_SKIP_SIZE, ShopSheetBuild.EVENT_SKIP_SIZE)
	assert_eq(ShopSheet.EVENT_SKIP_SIZE, Vector2(72.0, 28.0))
	assert_eq(ShopSheet.cta_auto(), I18n.t("shop.cta_auto"))
	assert_eq(ShopSheet.cta_start(), I18n.t("shop.cta_start"))
	assert_eq(ShopSheet.shelf_tip(), I18n.t("shop.tip"))
	## helper 内联的同名 I18n key 与宿主静态文案函数同源（不会各写一份文案）
	var sheet := _build()
	assert_eq(sheet.tip.text, ShopSheet.shelf_tip())
	assert_eq(sheet.auto.text, ShopSheet.cta_auto())
	assert_eq(sheet.go.text, ShopSheet.cta_auto())
	assert_eq(sheet.sell.text, I18n.t("shop.sell"))
	## 薄委托与 helper 同源
	assert_eq(sheet._event_style().bg_color, ShopSheetBuild.event_style().bg_color)
	var via_delegate := sheet._event_action_button("q", Vector2(80, 28), "skip")
	var via_helper := ShopSheetBuild.event_action_button("q", Vector2(80, 28), "skip")
	assert_eq(via_delegate.text, via_helper.text)
	assert_eq(via_delegate.custom_minimum_size, via_helper.custom_minimum_size)
	assert_eq(
		via_delegate.get_theme_font_size("font_size"), via_helper.get_theme_font_size("font_size")
	)
	var t1 := sheet._text_button("w", Vector2(40, 30), "sell")
	var t2 := ShopSheetBuild.text_button("w", Vector2(40, 30), "sell")
	assert_eq(t1.custom_minimum_size, t2.custom_minimum_size)
	assert_eq(t1.icon == null, t2.icon == null)


func test_thin_delegates_source_contract_and_line_locks() -> void:
	var host_src := FileAccess.get_file_as_string(HOST_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	for call in [
		"ShopSheetBuild.header(self, hooks)",
		"ShopSheetBuild.event_band(self, hooks)",
		"ShopSheetBuild.refresh_event_label_scroll(self)",
		"ShopSheetBuild.apply_event_action_style(btn)",
		"return ShopSheetBuild.event_action_button(text, min_size, icon)",
		"return ShopSheetBuild.event_style()",
		"ShopSheetBuild.shelf(self)",
		"ShopSheetBuild.bench(self)",
		"ShopSheetBuild.actions(self, hooks)",
		"return ShopSheetBuild.text_button(text, min_size, icon)",
	]:
		assert_true(host_src.contains(call), "宿主薄委托缺失：%s" % call)
		assert_eq(host_src.count(call), 1, "薄委托只出现一次：%s" % call)
	## 宿主保留的公开接口
	for keep in [
		"func build(parent: Control, hooks: Dictionary) -> void:",
		"func deploy_button() -> Button:",
		"static func cta_auto() -> String:",
		"static func cta_start() -> String:",
		"static func shelf_tip() -> String:",
	]:
		assert_true(host_src.contains(keep), "宿主应保留：%s" % keep)
	## helper：全 static、无内部类、不反向引用宿主
	assert_true(helper_src.contains("class_name ShopSheetBuild"))
	assert_false(helper_src.contains("extends ShopSheet"), "helper 不 extends 宿主")
	assert_false(helper_src.contains("ShopSheet."), "helper 不引用宿主 class_name")
	assert_false(helper_src.contains("ShopSheet\n"), "helper 不提及宿主 class_name")
	for raw in helper_src.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("func "):
			assert_true(false, "helper 含非 static 函数：%s" % line)
		assert_false(line.begins_with("class "), "helper 不声明内部类")
	## 宿主不再保留这些已迁出的实现体
	assert_false(host_src.contains('row.name = "ShopHeader"'), "Header 构建体已迁出")
	assert_false(host_src.contains("event_panel = PanelContainer.new()"), "事件条构建体已迁出")
	assert_false(host_src.contains('go.pressed.connect(hooks["on_cta"])'), "动作条构建体已迁出")
	assert_true(helper_src.contains('row.name = "ShopHeader"'))
	assert_true(helper_src.contains('go.pressed.connect(hooks["on_cta"])'))
	var host_lines := _count_lines(host_src)
	var helper_lines := _count_lines(helper_src)
	assert_true(host_lines <= 220, "shop_sheet.gd ≤220 行（实际 %d）" % host_lines)
	assert_true(helper_lines <= 200, "shop_sheet_build.gd ≤200 行（实际 %d）" % helper_lines)


func _count_lines(src: String) -> int:
	var lines := src.split("\n")
	while lines.size() > 0 and (lines[lines.size() - 1] == "" or lines[lines.size() - 1] == "\n"):
		lines.remove_at(lines.size() - 1)
	return lines.size()
