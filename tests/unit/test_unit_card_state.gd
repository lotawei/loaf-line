extends GutTest

## view/unit_card_state.gd（从 view/unit_card.gd 迁出的占用/选中状态块）直测 +
## UnitCard.set_state / UnitCard._slot_style 薄委托契约。样式/圈态/空格记号与原实现逐字一致。

const STATE_SCRIPT := preload("res://view/unit_card_state.gd")
const CARD_SCRIPT := preload("res://view/unit_card.gd")


func _roster_card(slot: int = Board.Slot.FRONT_LEFT) -> PanelContainer:
	var host := Control.new()
	add_child_autofree(host)
	return UnitCardBuild.build(host, false, slot, Callable(), 0.16)


func _arena_card() -> PanelContainer:
	var host := Control.new()
	add_child_autofree(host)
	return UnitCardArena.build_arena(host, true, 0, func(_s: int) -> void: pass)


func _ring(panel: PanelContainer) -> UnitCardArena.ArenaRing:
	return panel.get_node("VBoxContainer/Ring") as UnitCardArena.ArenaRing


func _mark(panel: PanelContainer) -> EmptySlotMark:
	return EmptySlotMark.of(panel)


func _flat_meta(panel: PanelContainer) -> String:
	return str(panel.get_theme_stylebox("panel").get_meta("flat", ""))


func test_thin_delegate_source_contract_and_line_locks() -> void:
	var card_text := FileAccess.get_file_as_string("res://view/unit_card.gd")
	var state_text := FileAccess.get_file_as_string("res://view/unit_card_state.gd")
	var card_lines := card_text.split("\n").size() - 1
	var state_lines := state_text.split("\n").size() - 1
	assert_lte(card_lines, 140, "view/unit_card.gd ≤140 行（实得 %d）" % card_lines)
	assert_lte(state_lines, 60, "view/unit_card_state.gd ≤60 行（实得 %d）" % state_lines)
	var card: Script = CARD_SCRIPT
	var state: Script = STATE_SCRIPT
	var card_names: Array = []
	for m in card.get_script_method_list():
		card_names.append(str(m.get("name", "")))
	var state_names: Array = []
	for m in state.get_script_method_list():
		state_names.append(str(m.get("name", "")))
	for pub in ["set_state", "_slot_style"]:
		assert_true(card_names.has(pub), "UnitCard.%s 薄委托仍在" % pub)
		assert_true(state_names.has(pub), "UnitCardState.%s 为迁出实现" % pub)
	assert_true(state_text.find("class_name UnitCardState") >= 0, "class_name 是 UnitCardState")
	assert_true(state_text.find("UnitCard.") < 0, "helper 不反向引用 UnitCard")
	assert_true(state_text.find("\nfunc ") < 0, "helper 无实例方法（全 static）")
	assert_true(state_text.find("static func set_state(") >= 0, "set_state 声明为 static")
	assert_true(state_text.find("static func _slot_style(") >= 0, "_slot_style 声明为 static")
	assert_true(card_text.find("return UnitCardState.set_state(") >= 0, "set_state 为一行委托")
	assert_true(card_text.find("return UnitCardState._slot_style(") >= 0, "_slot_style 为一行委托")


func test_arena_branch_sets_ring_style_and_resets_transform() -> void:
	var panel := _arena_card()
	var ring := _ring(panel)
	panel.pivot_offset = Vector2(12.0, 34.0)
	panel.scale = Vector2(0.8, 0.8)
	UnitCard.set_state(panel, false, true, false)
	assert_eq(panel.get_theme_stylebox("panel").get_class(), "StyleBoxEmpty", "竞技场不换底壳（透明空样式）")
	assert_eq(panel.pivot_offset, Vector2.ZERO, "pivot 归零")
	assert_eq(panel.scale, Vector2.ONE, "scale 归一")
	assert_eq(ring.ring_color, Color(UiArt.COL_ACCENT, 0.95), "selected → 选中橙圈")
	assert_true(ring.visible, "选中圈可见")
	UnitCard.set_state(panel, false, false, true)
	assert_eq(ring.ring_color, Color(UiArt.COL_CREAM, 0.72), "placeable → 奶白淡圈")
	assert_true(ring.visible, "可放置圈可见")
	UnitCard.set_state(panel, true, false, false)
	assert_false(ring.visible, "非选中/非可放置 → 圈隐藏")
	assert_eq(ring.ring_color.a, 0.0, "空态圈色透明")
	# selected 优先于 placeable
	UnitCard.set_state(panel, false, true, true)
	assert_eq(ring.ring_color, Color(UiArt.COL_ACCENT, 0.95), "selected 优先于 placeable")


func test_arena_branch_syncs_empty_slot_mark_and_name() -> void:
	var panel := _arena_card()
	var mark := _mark(panel)
	var name_l := panel.get_node("VBoxContainer/Name") as Label
	UnitCard.set_state(panel, false, true, false)
	if mark != null:
		assert_false(mark.visible, "竞技场不画站位记号")
	assert_false(name_l.visible, "竞技场空格收起名字位")
	UnitCard.set_state(panel, true, false, false)
	assert_false(name_l.visible, "竞技场占用也不显示名字（sync 不恢复名字位，原本就隐藏）")
	if mark != null:
		assert_false(mark.visible, "占用也不显示记号")


func test_roster_branch_three_state_styles_and_transform() -> void:
	var panel := _roster_card()
	panel.pivot_offset = Vector2(8.0, 8.0)
	panel.scale = Vector2(0.5, 0.5)
	UnitCard.set_state(panel, true, true)
	assert_eq(_flat_meta(panel), "wood_pad_selected", "选中 → selected 底毡")
	assert_eq(panel.pivot_offset, Vector2.ZERO, "pivot 归零")
	assert_eq(panel.scale, Vector2.ONE, "scale 归一")
	UnitCard.set_state(panel, true, false)
	assert_eq(_flat_meta(panel), "wood_pad_occupied", "占用 → occupied 底毡")
	UnitCard.set_state(panel, false, false)
	assert_eq(_flat_meta(panel), "wood_pad_empty", "空位 → empty 底毡")
	UnitCard.set_state(panel, false, true)
	assert_eq(_flat_meta(panel), "wood_pad_selected", "空位选中仍走 selected")


func test_slot_style_delegate_same_as_helper() -> void:
	var card_hi: StyleBox = UnitCard._slot_style(0.4, true)
	var state_hi: StyleBox = UnitCardState._slot_style(0.4, true)
	assert_eq(str(card_hi.get_meta("flat", "")), "wood_pad_occupied", "elevated → occupied 底毡")
	assert_eq(
		str(state_hi.get_meta("flat", "")), "wood_pad_occupied", "helper elevated → occupied 底毡"
	)
	assert_eq(card_hi, state_hi, "委托与 helper 同源样式（缓存同实例）")
	var card_lo: StyleBox = UnitCard._slot_style(0.1, false)
	assert_eq(
		str(card_lo.get_meta("flat", "")), "wood_pad_empty", "非 elevated → empty 底毡（忽略 alpha）"
	)
	assert_eq(card_lo, UnitCard._slot_style(0.9, false), "alpha 参数不影响样式")


func test_roster_empty_slot_mark_sync_follows_state() -> void:
	var panel := _roster_card(Board.Slot.BACK_MIDDLE)
	var mark := _mark(panel)
	assert_not_null(mark, "名册卡带 EmptyMark")
	var name_l := panel.get_node("VBoxContainer/Name") as Label
	UnitCard.set_state(panel, false, true, false)
	assert_true(mark.visible, "空格显示站位记号")
	assert_true(mark.is_active(), "选中/可放置 → 记号提亮")
	assert_eq(name_l.text, EmptySlotMark.station_text(Board.Slot.BACK_MIDDLE), "空格文案读站位")
	assert_eq(
		name_l.get_theme_font_size("font_size"), EmptySlotMark.station_font(), "空格字号 station_font"
	)
	assert_eq(
		name_l.get_theme_color("font_color"),
		EmptySlotMark.label_color(true),
		"空格提亮色 label_color(true)"
	)
	UnitCard.set_state(panel, true, false, false)
	assert_false(mark.visible, "占用时记号收起")
	assert_false(mark.is_active(), "占用不带 active")
	assert_eq(name_l.get_theme_font_size("font_size"), EmptySlotMark.unit_font(), "占用字号 unit_font")


func test_helper_direct_call_matches_host_delegate() -> void:
	var p1 := _roster_card()
	var p2 := _roster_card()
	UnitCard.set_state(p1, false, false, true)
	UnitCardState.set_state(p2, false, false, true)
	assert_eq(_flat_meta(p1), _flat_meta(p2), "名册分支样式同源")
	assert_eq(_mark(p1).is_active(), _mark(p2).is_active(), "记号 active 同源")
	var a1 := _arena_card()
	var a2 := _arena_card()
	UnitCard.set_state(a1, false, false, true)
	UnitCardState.set_state(a2, false, false, true)
	assert_eq(_ring(a1).ring_color, _ring(a2).ring_color, "竞技场圈色同源")
	assert_eq(_ring(a1).visible, _ring(a2).visible, "竞技场圈显隐同源")
