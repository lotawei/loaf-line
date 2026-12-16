extends GutTest

## 正式试玩铬层：布阵不泄商店流水；未选备战时点场上是选中而非卖掉/撤回。


func test_action_log_hidden_during_lineup_and_shop() -> void:
	assert_false(RunPhaseChrome.shows_action_log(RunLoop.Phase.SHOP))
	assert_false(RunPhaseChrome.shows_action_log(RunLoop.Phase.LINEUP), "布阵屏不得露出买货/跳过/上阵流水")
	assert_true(RunPhaseChrome.shows_action_log(RunLoop.Phase.BATTLE))
	assert_false(RunPhaseChrome.shows_action_log(RunLoop.Phase.SETTLE))


func test_field_click_without_bench_is_select_not_sell_or_recall() -> void:
	assert_eq(RunPhaseChrome.field_click_without_bench_action(), "select")


func test_fight_hint_copy() -> void:
	assert_eq(RunPhaseChrome.empty_field_fight_hint(), "至少上一只才能开战")


func test_lineup_gestures_resolve_select_move_and_recall() -> void:
	var place: Dictionary = RunDemoGestures.resolve_field_press(0, -1, Board.Slot.FRONT_LEFT, false)
	assert_eq(str(place.get("op", "")), "place_bench")
	var select: Dictionary = RunDemoGestures.resolve_field_press(
		-1, -1, Board.Slot.FRONT_LEFT, true
	)
	assert_eq(str(select.get("op", "")), "select_field")
	var move: Dictionary = RunDemoGestures.resolve_field_press(
		-1, Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE, false
	)
	assert_eq(str(move.get("op", "")), "move")
	var recall: Dictionary = RunDemoGestures.resolve_bench_empty_press(Board.Slot.FRONT_LEFT)
	assert_eq(str(recall.get("op", "")), "recall")


func test_lineup_hint_is_single_clear_gesture_line() -> void:
	var hint := RunPhaseChrome.lineup_deploy_hint()
	assert_true(hint != "", "布阵提示不能为空")
	assert_true(hint.find("先点再点") >= 0, "提示须说明先点再点")
	assert_true(hint.find("布阵中") < 0, "不要把敌方「布阵中」再叠进提示行")
	assert_true(hint.find("跳过") < 0, "提示不得带商店事件文案")
	assert_true(hint.find("商店事件") < 0)
	## U+00B7 中点在部分字体上会变成方块乱码，提示行不用。
	assert_true(hint.find("\u00b7") < 0, "提示行不要用中点，以免缺字方块")
	assert_eq(hint.find("\n"), -1, "只保留一条提示，不要多行叠字")


func test_board_side_labels_are_readable_chinese_without_middle_dot() -> void:
	## 开战按钮与敌方后排之间的侧标签；须完整可读，不用中点以免缺字方块。
	var enemy := BoardViewLayout.enemy_side_label()
	var player := BoardViewLayout.player_side_label()
	assert_true(enemy.find("敌方") >= 0, "敌方侧标签须含「敌方」")
	assert_true(enemy.find("上") >= 0, "敌方侧标签须标明在上")
	assert_true(enemy.find("后") >= 0 and enemy.find("前") >= 0, "敌方侧标签须对称说明后前排")
	assert_true(player.find("我方") >= 0, "我方侧标签须含「我方」")
	assert_true(player.find("前2") >= 0 and player.find("后3") >= 0, "我方侧标签须保留前2后3说明")
	assert_true(enemy.find("\u00b7") < 0, "敌方侧标签不要用中点")
	assert_true(player.find("\u00b7") < 0, "我方侧标签不要用中点")
	assert_true(enemy.find("布阵中") < 0, "侧标签不是布阵中遮罩")
	assert_eq(enemy.find("\n"), -1)
	assert_eq(player.find("\n"), -1)


func test_lineup_hides_board_side_labels() -> void:
	## 棋盘上下「敌方在上 后3 前2 / 我方在下 前2 后3」被评估为无关字样：节点保留但任何相位都不显示。
	var demo: Node = preload("res://view/run_demo.tscn").instantiate()
	add_child(demo)
	if str(demo._run.shop_event().get("state", "")) == "pending":
		assert_true(demo._run.skip_shop_event())
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(demo._run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(demo._run.go_to_lineup())
	demo._refresh_phase()
	await get_tree().process_frame
	assert_false(demo._enemy_side_label.visible, "上阵不显示「敌方在上 后3 前2」")
	assert_false(demo._player_side_label.visible, "上阵不显示「我方在下 前2 后3」")
	assert_false(demo._enemy_side_label.is_visible_in_tree())
	assert_false(demo._player_side_label.is_visible_in_tree())
	assert_true(demo._run.go_to_lineup(), "view 收回商店后可再进上阵（sim 相位）")
	assert_true(demo._run.begin_battle())
	demo._refresh_phase()
	await get_tree().process_frame
	assert_false(demo._enemy_side_label.visible, "战斗相位也不显示敌方侧标签")
	assert_false(demo._player_side_label.visible, "战斗相位也不显示我方侧标签")
	demo.queue_free()
