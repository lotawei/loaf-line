extends GutTest

## 商店铬层清理：不再有 LINEUP 中间页；商店隐藏操作流水；敌卡不把叠字漏到中缝。


func test_lineup_screen_hides_shop_event_and_action_log() -> void:
	## 旧 go_to_lineup 调用方在 view 会被统一收回商店：不再展示独立上阵页，也不显示流水。
	var demo := _boot_demo()
	_skip_and_place_one(demo)
	assert_true(demo._run.go_to_lineup())
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(
		int(demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP, "view 不展示 LINEUP：落到 LINEUP 收回商店"
	)
	assert_true(demo._shop_card.is_visible_in_tree(), "商店卡片仍在")
	assert_true(demo._event_row.is_visible_in_tree(), "事件行留在商店")
	assert_false(demo._log.is_visible_in_tree(), "操作流水不得出现在商店")
	assert_null(demo.find_child("LineupActions", true, false), "旧 LINEUP 底部动作栏已移除")
	assert_null(demo.find_child("LineupDock", true, false), "旧 LINEUP 深色底塢已移除")
	assert_eq(demo._btn_shop_cta.text, "开始本回合", "已有棋时主按钮是「开始本回合」")
	var texts := _visible_texts(demo)
	for bad in ["去上阵", "布阵中"]:
		assert_false(_contains_any(texts, bad), "可见文案不得含 %s，实为 %s" % [bad, str(texts)])
	_free_demo(demo)


func test_enemy_deploying_cards_have_no_overlay_leak_after_battle() -> void:
	var demo := _boot_demo()
	_skip_and_place_one(demo)
	demo._on_fight()
	demo._playing = false
	demo._refresh_phase()
	demo._run.debug("finish_battle", {"won": true})
	demo._refresh_phase()
	assert_true(demo._run.return_to_shop())
	_skip_if_pending(demo)
	demo._refresh_phase()
	## 第 2 回合敌阵（6 回合重基线后）：前左 2★ 呼噜棉棉 + 前右乌鳢 + 后左柯基 + 后中水豚 + 后右仓鼠。
	## 敌阵只在战斗相位亮出：棋盘不显示名字（Name 一律隐藏/清空），只保留星级 Star。
	demo._on_fight()
	demo._playing = false
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(int(demo._run.snapshot()["round_index"]), 2, "进入第 2 回合战斗")
	var expected_star := {
		Board.Slot.FRONT_LEFT: "★2",
		Board.Slot.FRONT_RIGHT: "★1",
		Board.Slot.BACK_LEFT: "★1",
		Board.Slot.BACK_MIDDLE: "★1",
		Board.Slot.BACK_RIGHT: "★1",
	}
	for slot in Board.SLOT_COUNT:
		var panel: PanelContainer = demo._enemy_slots[slot]
		assert_true(UnitCard.is_arena(panel), "敌方棋子走竞技场面板（无卡片壳）")
		assert_false(panel.clip_contents, "竞技场棋子不裁切（冲刺/投影不被切）")
		var name_l: Label = panel.get_node("VBoxContainer/Name")
		assert_eq(name_l.text, "", "棋盘不显示棋子名")
		assert_true(name_l.text.find("布阵中") < 0)
		assert_false(name_l.is_visible_in_tree(), "棋盘名字标签始终隐藏")
		var star_l: Label = panel.get_node("VBoxContainer/Star")
		assert_eq(star_l.text, expected_star[slot], "有棋显示星级，空格无星级")
		assert_eq(star_l.is_visible_in_tree(), expected_star[slot] != "", "空格不显示星级")
		if expected_star[slot] == "":
			for child_name in ["Hp", "Status", "Bubble", "Float"]:
				var lab: Label = panel.find_child(child_name, true, false)
				assert_eq(lab.text, "", "空位叠字不得留在 %s" % child_name)
				assert_false(lab.visible, "空标签须隐藏，避免漏到前后排缝隙")
			var decal: Control = panel.find_child("Decal", true, false)
			assert_not_null(decal)
			assert_false(decal.visible, "空位贴花须隐藏，避免漏到前后排缝隙")
			var mark: EmptySlotMark = EmptySlotMark.of(panel)
			assert_true(mark == null or not mark.visible, "空位不画「+」记号")
	_free_demo(demo)


func _boot_demo() -> Node:
	var demo: Node = preload("res://view/run_demo.tscn").instantiate()
	add_child(demo)
	return demo


func _free_demo(demo: Node) -> void:
	demo.queue_free()


func _skip_if_pending(demo: Node) -> void:
	if str(demo._run.shop_event().get("state", "")) == "pending":
		assert_true(demo._run.skip_shop_event())


func _skip_and_place_one(demo: Node) -> void:
	_skip_if_pending(demo)
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(demo._run.place_from_bench(0, Board.Slot.FRONT_LEFT))


func _visible_texts(root: Node) -> Array:
	var acc: Array = []
	_collect_visible_texts(root, acc)
	return acc


func _collect_visible_texts(n: Node, acc: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is Label:
		var t := str((n as Label).text).strip_edges()
		if t != "":
			acc.append(t)
	elif n is RichTextLabel:
		var rtl := n as RichTextLabel
		var t2 := str(rtl.get_parsed_text()).strip_edges()
		if t2 != "":
			acc.append(t2)
	elif n is Button:
		var t3 := str((n as Button).text).strip_edges()
		if t3 != "":
			acc.append(t3)
	for c in n.get_children():
		_collect_visible_texts(c, acc)


func _contains_any(texts: Array, needle: String) -> bool:
	for t in texts:
		if str(t).find(needle) >= 0:
			return true
	return false
