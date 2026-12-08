extends GutTest

## 战斗日志文案：满血单位被治疗（amount=0）不得进流，正常治疗保留数值，
## 其他事件类型不受这条过滤影响。

const NAMES := {"otter_towel": "水獭毛巾"}


func test_zero_heal_is_dropped_from_log() -> void:
	var line := RunDemoBattleFeed.format_event(
		{"type": "heal", "unit_id": "otter_towel", "amount": 0}, NAMES
	)
	assert_eq(line, "", "满血治疗不得入流")


func test_positive_heal_keeps_amount() -> void:
	var line := RunDemoBattleFeed.format_event(
		{"type": "heal", "unit_id": "otter_towel", "amount": 3}, NAMES
	)
	assert_string_contains(line, "治疗", "治疗文案不变")
	assert_string_contains(line, "+3", "真实治疗量保留")


func test_hit_and_status_lines_unaffected() -> void:
	assert_string_contains(
		RunDemoBattleFeed.format_event(
			{"type": "hit", "unit_id": "otter_towel", "amount": 2}, NAMES
		),
		"-2",
		"命中仍按原样输出"
	)
	assert_ne(
		RunDemoBattleFeed.format_event({"type": "faint", "unit_id": "otter_towel"}, NAMES),
		"",
		"倒下不该被治疗过滤带走"
	)


func test_full_hp_heal_in_real_battle_is_not_logged() -> void:
	## 真打一局：满血队友被奶时的 healed=0 事件必然出现，日志里不能有 +0。
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var battle := Battle.new(catalog)
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "snore_cotton")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "corgi_wiggle")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "hamster_cheek")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "sparrow_chorus")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_MIDDLE, "sparrow_chorus")
	battle.start()
	var guard := 0
	while guard < 300 and not battle.is_finished():
		battle.step()
		guard += 1
	var zero_heals := 0
	var shown_heals := 0
	for ev in battle.events():
		if str(ev.get("type", "")) != "heal":
			continue
		var line := RunDemoBattleFeed.format_event(ev, NAMES)
		if int(ev.get("amount", 0)) <= 0:
			zero_heals += 1
			assert_eq(line, "", "0 治疗必须整条丢掉")
		else:
			shown_heals += 1
			assert_string_contains(line, "+", "有效治疗仍要显示数值")
			assert_false(line.ends_with("+0"), "日志里不得出现 +0")
	assert_gt(zero_heals, 0, "该局应出现满血治疗，否则这条用例没验证到过滤")
	assert_gt(shown_heals, 0, "该局也应出现有效治疗，确认没把治疗整体关掉")
