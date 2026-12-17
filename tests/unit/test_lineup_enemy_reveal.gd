extends GutTest

## 上阵阶段可见敌方实际阵容：正式名与星级；空位保持空；只读。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(4)
	return run


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func test_round_one_enemy_plan_has_possum_and_hamster() -> void:
	var run := _loop()
	assert_eq(int(run.snapshot()["round_index"]), 1)
	var front_left: Dictionary = run.enemy_field_piece(Board.Slot.FRONT_LEFT)
	assert_eq(str(front_left.get("unit_id", "")), "possum_flop")
	assert_eq(int(front_left.get("star", 0)), 1)
	var back_mid: Dictionary = run.enemy_field_piece(Board.Slot.BACK_MIDDLE)
	assert_eq(str(back_mid.get("unit_id", "")), "hamster_cheek")
	assert_eq(int(back_mid.get("star", 0)), 1)
	assert_true(run.enemy_field_piece(Board.Slot.FRONT_RIGHT).is_empty(), "空位不写布阵中")
	assert_true(run.enemy_field_piece(Board.Slot.BACK_LEFT).is_empty())
	assert_true(run.enemy_field_piece(Board.Slot.BACK_RIGHT).is_empty())


func test_enemy_plan_advances_with_round_and_is_read_only() -> void:
	var run := _loop()
	_skip_event(run)
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	var before: Dictionary = run.enemy_field_piece(Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_eq(
		str(run.enemy_field_piece(Board.Slot.FRONT_LEFT).get("unit_id", "")),
		str(before.get("unit_id", "")),
		"进上阵不改敌阵"
	)
	assert_true(run.begin_battle())
	run.debug("finish_battle", {"won": true})
	assert_true(run.return_to_shop())
	assert_eq(int(run.snapshot()["round_index"]), 2)
	## 6 回合重基线后的 R2：前左 2★ 呼噜棉棉压阵，其余四格 1★（乌鳢、柯基、水豚、仓鼠）
	assert_eq(str(run.enemy_field_piece(Board.Slot.FRONT_LEFT).get("unit_id", "")), "snore_cotton")
	assert_eq(int(run.enemy_field_piece(Board.Slot.FRONT_LEFT).get("star", 0)), 2, "R2 前左是 2★ 呼噜")
	assert_eq(
		str(run.enemy_field_piece(Board.Slot.FRONT_RIGHT).get("unit_id", "")), "snakehead_guard"
	)
	assert_eq(str(run.enemy_field_piece(Board.Slot.BACK_LEFT).get("unit_id", "")), "corgi_wiggle")
	assert_eq(
		str(run.enemy_field_piece(Board.Slot.BACK_MIDDLE).get("unit_id", "")), "capybara_drift"
	)
	assert_eq(str(run.enemy_field_piece(Board.Slot.BACK_RIGHT).get("unit_id", "")), "hamster_cheek")
	assert_eq(int(run.enemy_field_piece(Board.Slot.BACK_RIGHT).get("star", 0)), 1)


func test_lineup_view_shows_official_enemy_names_not_buzhenzhong() -> void:
	## LINEUP 中间页取消后，敌方星级 / 无名字的观感在战斗相位核对。
	var demo: Node = preload("res://view/run_demo.tscn").instantiate()
	add_child(demo)
	if str(demo._run.shop_event().get("state", "")) == "pending":
		assert_true(demo._run.skip_shop_event())
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(demo._run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	demo._on_fight()
	demo._playing = false
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "直接进入战斗相位")
	var front_panel: PanelContainer = demo._enemy_slots[Board.Slot.FRONT_LEFT]
	var front: Label = front_panel.get_node("VBoxContainer/Name")
	assert_eq(front.text, "", "棋盘不再显示棋子名")
	assert_false(front.visible, "敌格名字标签收起")
	assert_string_contains(
		(front_panel.get_node("VBoxContainer/Star") as Label).text, "★1", "战斗须展示敌方星级"
	)
	var mid_panel: PanelContainer = demo._enemy_slots[Board.Slot.BACK_MIDDLE]
	var mid_star: Label = mid_panel.get_node("VBoxContainer/Star")
	assert_string_contains(mid_star.text, "★1", "后排敌格同样展示星级")
	assert_true(mid_star.visible, "有棋的敌格显示星级")
	## 竞技场棋盘：空位由底图草垫表达，不写「前/后」站位字，也不显示空名字位
	var empty: Label = demo._enemy_slots[Board.Slot.FRONT_RIGHT].get_node("VBoxContainer/Name")
	assert_eq(empty.text, "", "空的敌格不写站位提示")
	assert_false(empty.visible, "空位名字位收起")
	var empty_star: Label = demo._enemy_slots[Board.Slot.FRONT_RIGHT].get_node("VBoxContainer/Star")
	assert_false(empty_star.visible, "空位不显示星级")
	var back_empty: Label = demo._enemy_slots[Board.Slot.BACK_LEFT].get_node("VBoxContainer/Name")
	assert_eq(back_empty.text, "", "后排空格同样不写「后」")
	assert_false(back_empty.visible, "后排空位名字位收起")
	for slot in Board.SLOT_COUNT:
		var panel: PanelContainer = demo._enemy_slots[slot]
		var name_l: Label = panel.get_node("VBoxContainer/Name")
		assert_eq(name_l.text, "", "棋盘不显示棋子名/布阵中")
		assert_true(name_l.text.find("布阵中") < 0, "有棋或空位都不要再写布阵中")
	## 长按敌方格看只读说明，但不能改布阵
	var field_before: String = demo._run.field_unit_id(Board.Slot.FRONT_LEFT)
	demo._on_board_slot_long_press(false, Board.Slot.FRONT_LEFT)
	await get_tree().process_frame
	assert_true(demo._skill_info.panel.is_open(), "长按敌方格应打开只读说明")
	assert_eq(demo._run.field_unit_id(Board.Slot.FRONT_LEFT), field_before, "敌方只读说明不改布阵")
	assert_eq(demo._selected_field, -1)
	assert_eq(demo._selected_bench, -1)
	var player_btn := false
	for child in demo._player_slots[Board.Slot.FRONT_LEFT].get_children():
		if child is Button:
			player_btn = true
	assert_true(player_btn, "我方仍用先点再点")
	demo.queue_free()
