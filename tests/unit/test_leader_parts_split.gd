extends GutTest

## leader-parts-split：`view/leader_parts.gd` 714 行拆 `view/leader_chrome.gd`（常量真值 + 样式 helper +
## 页面外壳）+ `view/leader_cards.gd`（卡片块，单向复用 chrome）；parts 只留同名 static 薄委托与常量别名。
## 锁：薄委托/常量同源、chrome/cards 节点·坐标基线、样式与选中态、源码契约（行数 + 全 static + 不反向引用）。

const CHROME_SRC := "res://view/leader_chrome.gd"
const CARDS_SRC := "res://view/leader_cards.gd"
const PARTS_SRC := "res://view/leader_parts.gd"
const LEADER_IDS := ["warm_pad_keeper", "park_ranger", "bath_lifeguard"]

var _rec: Dictionary = {}


func before_each() -> void:
	_rec = {}
	I18n.reset()
	UiMotion.enabled = false


func after_each() -> void:
	UiMotion.enabled = true
	I18n.reset()


func _def(leader_id: String) -> Dictionary:
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	return leaders.get_leader(leader_id)


func _hooks() -> Dictionary:
	return {
		"on_back": func() -> void: _rec["back"] = true,
		"on_depart": func(id: String) -> void: _rec["depart"] = id,
		"on_continue": func() -> void: _rec["continue"] = true,
	}


func _ordered() -> Array:
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	var out: Array = []
	for leader_id in LEADER_IDS:
		var def: Dictionary = leaders.get_leader(leader_id)
		if not def.is_empty():
			out.append([leader_id, def])
	return out


func _style(panel: Control, name: String = "panel") -> StyleBoxFlat:
	return panel.get_theme_stylebox(name) as StyleBoxFlat


func _assert_no_border(sb: StyleBoxFlat, ctx: String) -> void:
	if sb == null:
		return
	assert_eq(sb.border_width_left, 0, "%s 左无描边" % ctx)
	assert_eq(sb.border_width_top, 0, "%s 上无描边" % ctx)
	assert_eq(sb.border_width_right, 0, "%s 右无描边" % ctx)
	assert_eq(sb.border_width_bottom, 0, "%s 下无描边" % ctx)


func test_thin_delegates_and_const_aliases_same_source() -> void:
	## 常量别名与 chrome 真值逐项同源。
	assert_eq(LeaderParts.LEADER_ORDER, LeaderChrome.LEADER_ORDER, "LEADER_ORDER 同源")
	assert_eq(LeaderParts.HEADER_POS, LeaderChrome.HEADER_POS)
	assert_eq(LeaderParts.HEADER_SIZE, LeaderChrome.HEADER_SIZE)
	assert_eq(LeaderParts.COUNT_PILL_POS, LeaderChrome.COUNT_PILL_POS)
	assert_eq(LeaderParts.COUNT_PILL_SIZE, LeaderChrome.COUNT_PILL_SIZE)
	assert_eq(LeaderParts.CARD_X, LeaderChrome.CARD_X)
	assert_eq(LeaderParts.CARD_TOP, LeaderChrome.CARD_TOP)
	assert_eq(LeaderParts.CARD_W, LeaderChrome.CARD_W)
	assert_eq(LeaderParts.CARD_H, LeaderChrome.CARD_H)
	assert_eq(LeaderParts.CARD_GAP, LeaderChrome.CARD_GAP)
	assert_eq(LeaderParts.CARD_RADIUS, LeaderChrome.CARD_RADIUS)
	assert_eq(LeaderParts.PLATE_POS, LeaderChrome.PLATE_POS)
	assert_eq(LeaderParts.PLATE_SIZE, LeaderChrome.PLATE_SIZE)
	assert_eq(LeaderParts.SPRITE_POS, LeaderChrome.SPRITE_POS)
	assert_eq(LeaderParts.SPRITE_SIZE, LeaderChrome.SPRITE_SIZE)
	assert_eq(LeaderParts.STARTER_POS, LeaderChrome.STARTER_POS)
	assert_eq(LeaderParts.STARTER_SIZE, LeaderChrome.STARTER_SIZE)
	assert_eq(LeaderParts.HABIT_POS, LeaderChrome.HABIT_POS)
	assert_eq(LeaderParts.HABIT_SIZE, LeaderChrome.HABIT_SIZE)
	assert_eq(LeaderParts.NAME_POS, LeaderChrome.NAME_POS)
	assert_eq(LeaderParts.BLURB_POS, LeaderChrome.BLURB_POS)
	assert_eq(LeaderParts.PASSIVE_BOX_POS, LeaderChrome.PASSIVE_BOX_POS)
	assert_eq(LeaderParts.PASSIVE_BOX_SIZE, LeaderChrome.PASSIVE_BOX_SIZE)
	assert_eq(LeaderParts.STAGES_BOX_POS, LeaderChrome.STAGES_BOX_POS)
	assert_eq(LeaderParts.STAGES_BOX_SIZE, LeaderChrome.STAGES_BOX_SIZE)
	assert_eq(LeaderParts.STAGES_INNER_POS, LeaderChrome.STAGES_INNER_POS)
	assert_eq(LeaderParts.STAGES_INNER_SIZE, LeaderChrome.STAGES_INNER_SIZE)
	assert_eq(LeaderParts.SELECTED_BADGE_Y, LeaderChrome.SELECTED_BADGE_Y)
	assert_eq(LeaderParts.SELECTED_BADGE_H, LeaderChrome.SELECTED_BADGE_H)
	assert_eq(LeaderParts.CONTINUE_POS, LeaderChrome.CONTINUE_POS)
	assert_eq(LeaderParts.CONTINUE_SIZE, LeaderChrome.CONTINUE_SIZE)
	assert_eq(LeaderParts.BOTTOM_BAR_POS, LeaderChrome.BOTTOM_BAR_POS)
	assert_eq(LeaderParts.BOTTOM_BAR_SIZE, LeaderChrome.BOTTOM_BAR_SIZE)
	assert_eq(LeaderParts.BACK_POS, LeaderChrome.BACK_POS)
	assert_eq(LeaderParts.BACK_SIZE, LeaderChrome.BACK_SIZE)
	assert_eq(LeaderParts.GO_POS, LeaderChrome.GO_POS)
	assert_eq(LeaderParts.GO_SIZE, LeaderChrome.GO_SIZE)
	assert_eq(LeaderParts.COL_SELECTED, LeaderChrome.COL_SELECTED)
	assert_eq(LeaderParts.COL_DISABLED, LeaderChrome.COL_DISABLED)
	assert_eq(LeaderParts.COL_DISABLED_TEXT, LeaderChrome.COL_DISABLED_TEXT)
	assert_eq(LeaderParts.COL_WARM_SHADOW, LeaderChrome.COL_WARM_SHADOW)

	## 样式 helper 薄委托与 chrome / cards 同行为。
	var a := LeaderParts.flat(Color("FFEAD9"), 36, Color(0, 0, 0, 0.2), 16, Vector2(0, 6))
	var b := LeaderChrome.flat(Color("FFEAD9"), 36, Color(0, 0, 0, 0.2), 16, Vector2(0, 6))
	assert_eq(a.bg_color, b.bg_color)
	assert_eq(a.corner_radius_top_left, b.corner_radius_top_left)
	assert_eq(a.shadow_size, b.shadow_size)
	assert_eq(a.shadow_offset, b.shadow_offset)
	_assert_no_border(a, "flat 无描边")
	assert_eq(
		LeaderParts.transparent_style(16).bg_color,
		LeaderChrome.transparent_style(16).bg_color,
		"transparent_style 同源"
	)
	var pill := LeaderParts.pill_label_style(Color("FFFFFF"), 16, 8.0, 8.0)
	var pill2 := LeaderChrome.pill_label_style(Color("FFFFFF"), 16, 8.0, 8.0)
	assert_eq(pill.content_margin_left, pill2.content_margin_left)
	assert_eq(pill.content_margin_right, pill2.content_margin_right)
	assert_eq(LeaderParts.text_width("已选", 18), LeaderChrome.text_width("已选", 18), "text_width 同源")

	## 卡片样式薄委托与 cards 同源。
	for flag in [true, false]:
		var p1 := LeaderParts.card_style(flag)
		var p2 := LeaderCards.card_style(flag)
		assert_eq(p1.bg_color, p2.bg_color)
		assert_eq(p1.corner_radius_top_left, p2.corner_radius_top_left)
		assert_eq(p1.shadow_size, p2.shadow_size)
		assert_eq(p1.shadow_offset, p2.shadow_offset)
		_assert_no_border(p1, "card_style")
		var pl1 := LeaderParts.plate_style(flag)
		var pl2 := LeaderCards.plate_style(flag)
		assert_eq(pl1.bg_color, pl2.bg_color)
		assert_eq(pl1.corner_radius_top_left, pl2.corner_radius_top_left)

	## 纯函数型委托同源。
	var def := _def("warm_pad_keeper")
	assert_eq(LeaderParts.leader_affinity_habit(def), LeaderCards.leader_affinity_habit(def))
	assert_eq(
		LeaderParts.habit_display_name("nap_club"), LeaderCards.habit_display_name("nap_club")
	)
	assert_true(LeaderParts.leader_affinity_habit({}) == "", "缺 affinity 回落空串")
	assert_true(LeaderParts.leader_affinity_habit({"affinity": "bad"}) == "", "坏 affinity 回落空串")


func test_chrome_header_standalone_baseline() -> void:
	var parent := Control.new()
	parent.size = Vector2(720, 1560)
	add_child_autofree(parent)
	LeaderChrome.build_header(parent, 3)
	var header := parent.find_child("LeaderHeader", true, false) as Control
	assert_not_null(header)
	assert_eq(header.position, Vector2(28, 44), "Header (28,44)")
	assert_eq(header.size, Vector2(664, 108), "Header 664×108")
	var title := header.find_child("LeaderTitle", true, false) as Label
	assert_eq(title.text, I18n.t("leader.title"))
	assert_eq(title.get_theme_font_size("font_size"), 56)
	var subtitle := header.find_child("LeaderSubtitle", true, false) as Label
	assert_eq(subtitle.position, Vector2(0, 68))
	assert_eq(subtitle.size.x, 664.0 - 168.0 - 16.0, "副标题让位数量胶囊")
	var pill := header.find_child("LeaderCountPill", true, false) as Panel
	assert_not_null(pill)
	assert_eq(pill.position, Vector2(496, 20))
	assert_eq(pill.size, Vector2(168, 44))
	var pill_style := _style(pill)
	assert_eq(pill_style.corner_radius_top_left, 22)
	_assert_no_border(pill_style, "数量胶囊")
	var count_l := pill.find_child("LeaderCountLabel", true, false) as Label
	assert_eq(count_l.text, "3 位可选")
	assert_not_null(pill.find_child("LeaderCountIcon", true, false) as TextureRect)


func test_chrome_build_card_list_uses_host_make_card() -> void:
	var host := LeaderScreen.new()
	var parent := Control.new()
	parent.size = Vector2(720, 1560)
	add_child_autofree(parent)
	var ordered := _ordered()
	assert_eq(ordered.size(), 3)
	LeaderChrome.build_card_list(host, parent, ordered)
	var list := parent.find_child("LeaderCardList", true, false) as VBoxContainer
	assert_not_null(list, "LeaderCardList 建出")
	assert_eq(list.position, Vector2(28, 166))
	assert_eq(list.size, Vector2(664, 356.0 * 3.0 + 16.0 * 2.0), "三卡 356×3 + 16×2 = 1100")
	assert_eq(list.get_theme_constant("separation"), 16)
	assert_eq(list.get_child_count(), 3)
	assert_eq(host._cards.size(), 3, "三张卡经 host._make_card 写回 host._cards")
	for leader_id in LEADER_IDS:
		assert_eq(host._cards.get(leader_id).name, "LeaderCard_%s" % leader_id)


func test_cards_make_card_baseline_and_select() -> void:
	var host := LeaderScreen.new()
	var parent := Control.new()
	parent.size = Vector2(720, 1560)
	add_child_autofree(parent)
	host._btn_go = Button.new()
	parent.add_child(host._btn_go)
	host._btn_go_gradient = UiGradientRect.new()
	parent.add_child(host._btn_go_gradient)

	var def := _def("park_ranger")
	var card := LeaderCards.make_card(host, "park_ranger", def)
	parent.add_child(card)
	assert_eq(str(card.name), "LeaderCard_park_ranger")
	assert_eq(card.custom_minimum_size, Vector2(0, 356))
	assert_eq(host._cards.get("park_ranger"), card)
	for node_name in [
		"LeaderCardBody_park_ranger",
		"LeaderSpritePlate_park_ranger",
		"LeaderSprite_park_ranger",
		"LeaderStarter_park_ranger",
		"LeaderStarterIcon_park_ranger",
		"LeaderHabit_park_ranger",
		"LeaderName_park_ranger",
		"LeaderBlurb_park_ranger",
		"LeaderPassiveBox_park_ranger",
		"LeaderPassivePrefix_park_ranger",
		"LeaderPassive_park_ranger",
		"LeaderStagesBox_park_ranger",
		"LeaderStagesLabel_park_ranger",
		"LeaderStagesToggle_park_ranger",
		"LeaderStageSteps_park_ranger",
		"LeaderStagesScroll_park_ranger",
		"LeaderStagesDetail_park_ranger",
		"LeaderStages_park_ranger",
		"LeaderSelectedBadge_park_ranger",
		"LeaderSelectedIcon_park_ranger",
		"LeaderSelectedLabel_park_ranger",
	]:
		assert_not_null(card.find_child(node_name, true, false), "节点 %s" % node_name)
	var plate := card.find_child("LeaderSpritePlate_park_ranger", true, false) as Panel
	assert_eq(plate.position, Vector2(24, 28))
	assert_eq(plate.size, Vector2(196, 216))
	var sprite := card.find_child("LeaderSprite_park_ranger", true, false) as TextureRect
	assert_eq(sprite.position, Vector2(30, 44))
	assert_eq(sprite.size, Vector2(184, 184))
	assert_not_null(sprite.texture, "起始宠物待机精灵")
	var pbox := card.find_child("LeaderPassiveBox_park_ranger", true, false) as Panel
	assert_eq(pbox.position, Vector2(236, 104))
	assert_eq(pbox.size, Vector2(404, 108))
	var sbox := card.find_child("LeaderStagesBox_park_ranger", true, false) as Panel
	assert_eq(sbox.position, Vector2(236, 216))
	assert_eq(sbox.size, Vector2(404, 126))
	var steps := card.find_child("LeaderStageSteps_park_ranger", true, false) as HBoxContainer
	assert_eq(steps.get_child_count(), 3, "三阶段小格")
	var toggle := card.find_child("LeaderStagesToggle_park_ranger", true, false) as Button
	assert_eq(toggle.text, I18n.t("leader.stages_toggle"))

	## 折叠 → 展开 → 收起（仍走 cards 内闭包）。
	toggle.pressed.emit()
	var scroll := card.find_child("LeaderStagesScroll_park_ranger", true, false) as ScrollContainer
	var detail := card.find_child("LeaderStagesDetail_park_ranger", true, false) as Label
	assert_true(scroll.visible, "展开显示滚动区")
	assert_true(detail.visible, "展开显示完整阶段文案")
	assert_false(steps.visible, "展开隐藏小格")
	assert_eq(toggle.text, I18n.t("leader.stages_collapse"))
	toggle.pressed.emit()
	assert_false(scroll.visible, "再点收起")
	assert_true(steps.visible)
	assert_eq(toggle.text, I18n.t("leader.stages_toggle"))

	## 点卡触发 host._select（点不选中 toggle 的逻辑在宿主，这里只锁卡片回调）。
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	card.gui_input.emit(ev)
	assert_eq(host.selected_leader_id(), "park_ranger", "点卡调用 host._select")


func test_cards_styles_and_selected_state() -> void:
	var plain := LeaderCards.card_style(false)
	assert_eq(plain.bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "未选纸底")
	assert_eq(plain.corner_radius_top_left, 36)
	assert_eq(plain.shadow_size, 16)
	assert_eq(plain.shadow_offset, Vector2(0, 6))
	_assert_no_border(plain, "未选卡")
	var sel := LeaderCards.card_style(true)
	assert_eq(sel.bg_color, Color("FFEAD9"), "选中暖橙纸底")
	assert_eq(sel.corner_radius_top_left, 36)
	assert_eq(sel.shadow_size, 26)
	assert_eq(sel.shadow_offset, Vector2(0, 10))
	assert_eq(sel.shadow_color, LeaderChrome.COL_WARM_SHADOW)
	_assert_no_border(sel, "选中卡")
	assert_eq(LeaderCards.plate_style(false).bg_color, Color(UiArt.COL_PAPER_MID, 0.5))
	assert_eq(LeaderCards.plate_style(true).bg_color, Color(UiArt.COL_PAPER_HI, 0.85))

	var host := LeaderScreen.new()
	var parent := Control.new()
	add_child_autofree(parent)
	var card := LeaderCards.make_card(host, "bath_lifeguard", _def("bath_lifeguard"))
	parent.add_child(card)
	var badge := card.find_child("LeaderSelectedBadge_bath_lifeguard", true, false) as Control
	var plate := card.find_child("LeaderSpritePlate_bath_lifeguard", true, false) as Panel
	LeaderCards.set_card_selected(card, "bath_lifeguard", true)
	assert_eq(_style(card).bg_color, Color("FFEAD9"), "选中换卡底")
	assert_true(badge.visible, "选中显示已选徽标")
	assert_eq(_style(plate).bg_color, Color(UiArt.COL_PAPER_HI, 0.85), "选中精灵纸底提亮")
	LeaderCards.set_card_selected(card, "bath_lifeguard", false)
	assert_eq(_style(card).bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "取消恢复纸底")
	assert_false(badge.visible, "取消收起徽标")
	assert_eq(_style(plate).bg_color, Color(UiArt.COL_PAPER_MID, 0.5))
	LeaderCards.set_card_selected(null, "x", true)
	assert_true(true, "null card 不崩")


func test_cards_stage_step_and_habit_helpers() -> void:
	var leak := LeaderCards.leader_affinity_habit(_def("warm_pad_keeper"))
	assert_eq(leak, "nap", "warm_pad_keeper 推荐习性")
	assert_eq(LeaderCards.leader_affinity_habit({}), "")
	var name := LeaderCards.habit_display_name(leak)
	assert_ne(name, "", "习性显示名可读")
	assert_eq(name, "午睡俱乐部", "zh 显示 data/habits 原文名")
	assert_eq(LeaderCards.habit_display_name("no_such_habit"), "no_such_habit", "未知习性回落 id")

	var parent := Control.new()
	add_child_autofree(parent)
	var stage := {"at_round": 3, "index": 2, "name": "阶段二"}
	var tile := LeaderCards.make_stage_step("park_ranger", 1, stage)
	parent.add_child(tile)
	assert_eq(str(tile.name), "LeaderStageStep_park_ranger_1")
	assert_eq((tile as Control).custom_minimum_size, Vector2(0, 80), "小格高 80")
	var round_l := tile.find_child("LeaderStageRound_park_ranger_1", true, false) as Label
	assert_eq(round_l.text, I18n.t("leader.stage_round", {"round": 3}))
	var name_l := tile.find_child("LeaderStageName_park_ranger_1", true, false) as Label
	assert_eq(name_l.text, I18n.content_text("leaders", "park_ranger", "stage2_name", "阶段二"))
	var step_style := _style(tile)
	assert_not_null(step_style)
	_assert_no_border(step_style, "阶段小格")


func test_chrome_build_chrome_full_page_baseline() -> void:
	var parent := Control.new()
	parent.size = Vector2(720, 1560)
	add_child_autofree(parent)
	var host := LeaderScreen.new()
	host._hooks = _hooks()
	var root := LeaderChrome.build_chrome(host, parent)
	assert_eq(str(root.name), "LeaderScreen")
	assert_false(root.visible, "建树当帧 root 隐藏（由调用方决定显示）")
	assert_eq(host._root, root)
	assert_eq(host._content.get_parent().name, "LogicalCanvas")
	assert_not_null(root.find_child("LeaderScrim", true, false) as ColorRect)
	var list := root.find_child("LeaderCardList", true, false) as VBoxContainer
	assert_not_null(list)
	assert_eq(list.size, Vector2(664, 1100))
	assert_eq(host._cards.size(), 3)
	assert_not_null(root.find_child("BtnLeaderContinue", true, false) as Button)
	var bar := root.find_child("LeaderBottomBar", true, false) as Panel
	assert_not_null(bar)
	assert_eq(bar.position, Vector2(32, 1396))
	var back := bar.find_child("BtnLeaderBack", true, false) as Button
	back.pressed.emit()
	assert_true(bool(_rec.get("back", false)), "返回回调走 host._hooks")
	var cont := root.find_child("BtnLeaderContinue", true, false) as Button
	cont.pressed.emit()
	assert_true(bool(_rec.get("continue", false)), "继续回调走 host._hooks")


func test_source_contract() -> void:
	var chrome_src := FileAccess.get_file_as_string(CHROME_SRC)
	var cards_src := FileAccess.get_file_as_string(CARDS_SRC)
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	assert_ne(chrome_src, "", "读 leader_chrome.gd")
	assert_ne(cards_src, "", "读 leader_cards.gd")
	assert_ne(parts_src, "", "读 leader_parts.gd")
	var chrome_lines := chrome_src.split("\n").size()
	var cards_lines := cards_src.split("\n").size()
	var parts_lines := parts_src.split("\n").size()
	assert_lte(chrome_lines, 470, "leader_chrome.gd ≤ 470 行（实际 %d）" % chrome_lines)
	assert_lte(cards_lines, 420, "leader_cards.gd ≤ 420 行（实际 %d）" % cards_lines)
	assert_lte(parts_lines, 200, "leader_parts.gd ≤ 200 行（实际 %d）" % parts_lines)
	assert_true(parts_src.find('const CHROME := preload("res://view/leader_chrome.gd")') >= 0)
	assert_true(parts_src.find('const CARDS := preload("res://view/leader_cards.gd")') >= 0)
	assert_true(cards_src.find('const CHROME := preload("res://view/leader_chrome.gd")') >= 0)
	for moved in [
		"LeaderCardList",
		"BtnLeaderContinue",
		"LeaderCountPill",
		"LeaderCatalog.new()",
		"LeaderStagesToggle_%s",
		"LeaderPassiveBox_%s",
		"static func card_style(selected: bool) -> StyleBoxFlat:\n\t## 纸卡",
	]:
		assert_true(parts_src.find(moved) < 0, "实现已迁出 leader_parts.gd：%s" % moved)
	for fn in [
		"static func build_chrome(host, parent: Control) -> Control:",
		"static func build_header(content: Control, count: int) -> void:",
		"static func build_card_list(host, content: Control, ordered: Array) -> void:",
		"static func build_continue(host, content: Control) -> void:",
		"static func build_bottom_bar(host, content: Control) -> void:",
		"static func flat(",
		"static func transparent_style(radius: int) -> StyleBoxFlat:",
		"static func pill_label_style(",
		"static func place(parent: Control, node: Control, pos: Vector2, node_size: Vector2) -> void:",
		"static func text_width(text: String, font_size: int) -> float:",
	]:
		assert_true(chrome_src.find(fn) >= 0, "chrome 提供 %s" % fn)
	for fn in [
		"static func make_card(host, leader_id: String, def: Dictionary) -> Control:",
		"static func build_sprite_column(body: Control, leader_id: String, def: Dictionary) -> void:",
		"static func build_habit_row(body: Control, leader_id: String, def: Dictionary) -> void:",
		"static func leader_affinity_habit(def: Dictionary) -> String:",
		"static func habit_display_name(habit_id: String) -> String:",
		"static func build_info_column(body: Control, leader_id: String, def: Dictionary) -> void:",
		"static func build_passive_box(body: Control, leader_id: String, def: Dictionary) -> void:",
		"static func build_stage_box(body: Control, leader_id: String, def: Dictionary) -> void:",
		"static func make_stage_step(leader_id: String, pos: int, stage: Dictionary) -> Control:",
		"static func build_selected_badge(body: Control, leader_id: String) -> void:",
		"static func plate_style(selected: bool) -> StyleBoxFlat:",
		"static func card_style(selected: bool) -> StyleBoxFlat:",
		"static func set_card_selected(card: Control, leader_id: String, selected: bool) -> void:",
	]:
		assert_true(cards_src.find(fn) >= 0, "cards 提供 %s" % fn)
	## 全 static（无实例函数）。
	for pair in [["parts", parts_src], ["chrome", chrome_src], ["cards", cards_src]]:
		var src: String = pair[1]
		assert_true(src.find("\nfunc ") < 0, "%s 全部为 static func" % pair[0])
	## 不反向引用宿主类（节点名 "LeaderScreen" 是合法字符串字面量）。
	for ref in ["LeaderScreen.", ": LeaderScreen", "is LeaderScreen", "LeaderScreen.new"]:
		assert_true(parts_src.find(ref) < 0, "parts 不引用宿主类：%s" % ref)
		assert_true(cards_src.find(ref) < 0, "cards 不引用宿主类：%s" % ref)
		assert_true(chrome_src.find(ref) < 0, "chrome 不引用宿主类：%s" % ref)
	## 拆分边界：chrome 不引用 cards / parts；cards 不引用 parts（单向 cards → chrome）。
	assert_true(chrome_src.find("LeaderCards.") < 0, "chrome 不引用 LeaderCards")
	assert_true(chrome_src.find('view/leader_cards.gd")') < 0, "chrome 不 preload cards")
	assert_true(chrome_src.find("LeaderParts") < 0, "chrome 不引用 LeaderParts")
	assert_true(cards_src.find("LeaderParts") < 0, "cards 不引用 LeaderParts")
	assert_true(cards_src.find("LeaderChrome.") < 0, "cards 只经 CHROME 别名复用 chrome")
	## 无描边 / 不用旧木框。
	for banned in ["wood_frame_style", "border_width_left = 1", "border_width_all(1"]:
		assert_true(parts_src.find(banned) < 0, "parts 无描边/木框：%s" % banned)
		assert_true(chrome_src.find(banned) < 0, "chrome 无描边/木框：%s" % banned)
		assert_true(cards_src.find(banned) < 0, "cards 无描边/木框：%s" % banned)
