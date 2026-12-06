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
