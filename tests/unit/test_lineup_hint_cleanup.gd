extends GutTest

## 布阵屏铬层清理：一条提示；不泄已处理事件/操作流水；敌卡不把叠字漏到中缝。


func test_lineup_screen_hides_shop_event_and_action_log() -> void:
	var demo := _boot_demo()
	_skip_and_place_one(demo)
	assert_true(demo._run.go_to_lineup())
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(demo._lineup_hint.text, RunPhaseChrome.lineup_deploy_hint(), "提示须用铬层单一文案")
	assert_false(demo._shop_card.is_visible_in_tree(), "商店卡片不得带到上阵")
	assert_false(demo._event_row.is_visible_in_tree(), "事件行不得泄到布阵屏")
	assert_false(demo._log.is_visible_in_tree(), "操作流水不得出现在布阵屏")
	var texts := _visible_texts(demo)
	for bad in ["跳过商店事件", "接受商店事件", "进入上阵", "已跳过", "已接受"]:
		assert_false(_contains_any(texts, bad), "可见文案不得含 %s，实为 %s" % [bad, str(texts)])
	_free_demo(demo)


func test_enemy_deploying_cards_have_no_overlay_leak_after_battle() -> void:
	var demo := _boot_demo()
	_skip_and_place_one(demo)
	assert_true(demo._run.go_to_lineup())
	assert_true(demo._run.begin_battle())
	demo._refresh_phase()
	demo._run.debug("finish_battle", {"won": true})
	demo._refresh_phase()
	assert_true(demo._run.return_to_shop())
	_skip_if_pending(demo)
	assert_true(demo._run.go_to_lineup())
	demo._refresh_phase()
	await get_tree().process_frame
	## 第 2 回合敌阵（12 只池的探针微调后）：前左呼噜棉棉、前右负鼠翻车、后右仓鼠腮帮；后左/后中空。
	## 棋盘不显示名字（Name 一律隐藏/清空），只保留星级 Star。
	var expected_star := {
		Board.Slot.FRONT_LEFT: "★1",
		Board.Slot.FRONT_RIGHT: "★1",
		Board.Slot.BACK_LEFT: "",
		Board.Slot.BACK_MIDDLE: "",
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
