extends GutTest

## 局中叙事节拍（data/story/beats.json + StoryBeats 触发逻辑 + StoryBeatToast 非阻塞短条）：
## 数据覆盖与长度、回合开始/赛点/连败/3★ 各触发一次、断点恢复不重播、短条自动淡出可点掉不挡操作。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const BEATS_PATH := "res://data/story/beats.json"
const MAX_LINE_CHARS := 32


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	StoryCopy.reset()


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _beats_doc() -> Dictionary:
	assert_true(FileAccess.file_exists(BEATS_PATH), "缺 data/story/beats.json")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BEATS_PATH))
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "beats.json 须是 JSON 对象")
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


func _run() -> RunLoop:
	var run := RunLoop.new(_catalog())
	run.start_run(1)
	return run


func _ensure_field(run: RunLoop) -> void:
	if run.field_unit_id(0) != "":
		return
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	for slot in Board.SLOT_COUNT:
		if run.field_unit_id(slot) == "":
			assert_true(run.place_from_bench(0, slot), "上阵失败")
			return


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()


func _play_to_settle(run: RunLoop, won: bool) -> void:
	## 从 SHOP 打一场停在 SETTLE（不自动回商店）。
	_skip_event(run)
	_ensure_field(run)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	run.debug("finish_battle", {"won": won})
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE, "应进结算")


func _play_round(run: RunLoop, won: bool) -> void:
	_play_to_settle(run, won)
	assert_true(run.return_to_shop(), "应能回商店")


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	return demo


func test_beats_data_covers_all_triggers_and_short_lines() -> void:
	var doc := _beats_doc()
	assert_eq(int(doc.get("schema_version", 0)), 1, "beats.json 应有 schema_version=1")
	var beats: Variant = doc.get("beats", {})
	assert_eq(typeof(beats), TYPE_DICTIONARY, "beats 应是对象")
	if typeof(beats) != TYPE_DICTIONARY:
		return
	var table: Dictionary = beats
	var round_open: Variant = table.get("round_open", {})
	assert_eq(typeof(round_open), TYPE_DICTIONARY, "应有 round_open")
	if typeof(round_open) == TYPE_DICTIONARY:
		var rounds: Dictionary = round_open
		assert_true(rounds.has("1"), "round_open 须覆盖第 1 回合")
		assert_true(rounds.has("final"), "round_open 须覆盖 final（决赛/末段）")
		for key in rounds.keys():
			assert_true(
				str(key) == "final" or int(str(key)) >= 1, "round_open 键应为正整数或 final：%s" % key
			)
			_assert_beat_entry(rounds[key], "round_open.%s" % key)
	assert_eq(typeof(table.get("match_point", {})), TYPE_DICTIONARY, "应有 match_point")
	_assert_beat_entry(table.get("match_point", {}), "match_point")
	var streak: Variant = table.get("losing_streak", [])
	assert_eq(typeof(streak), TYPE_ARRAY, "losing_streak 应是数组")
	if typeof(streak) == TYPE_ARRAY:
		var list: Array = streak
		assert_true(list.size() >= 2, "连败至少两档（2 连败 / 3 连败）")
		var prev := 0
		for entry in list:
			assert_eq(typeof(entry), TYPE_DICTIONARY, "连败档应是对象")
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var losses := int((entry as Dictionary).get("losses", 0))
			assert_gt(losses, prev, "losses 应严格递增且 ≥2 起")
			prev = losses
			_assert_beat_entry(entry, "losing_streak.%d" % losses)
	assert_eq(typeof(table.get("star3", {})), TYPE_DICTIONARY, "应有 star3")
	_assert_beat_entry(table.get("star3", {}), "star3")
	assert_true(
		str((table.get("star3", {}) as Dictionary).get("line", "")).contains("{name}"),
		"star3 文案须有 {name} 占位"
	)


func _assert_beat_entry(raw: Variant, label: String) -> void:
	assert_eq(typeof(raw), TYPE_DICTIONARY, "%s 应是对象" % label)
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var entry: Dictionary = raw
	var speaker := str(entry.get("speaker", ""))
	var line := str(entry.get("line", ""))
	assert_true(speaker != "", "%s 须有 speaker" % label)
	assert_true(line != "", "%s 须有 line" % label)
	assert_true(
		line.length() <= MAX_LINE_CHARS, "%s 文案过长（%d>%d）" % [label, line.length(), MAX_LINE_CHARS]
	)
	assert_false(line.contains("敌方") or line.contains("对面"), "%s 只写我方视角" % label)


func test_story_copy_beats_is_loaded_and_deterministic() -> void:
	var table := StoryCopy.beats()
	assert_true(table.has("round_open"), "StoryCopy.beats() 应读到数据")
	assert_eq(
		str((table["round_open"] as Dictionary)["1"].get("line", "")),
		str(StoryCopy.beats()["round_open"]["1"].get("line", "")),
		"连续读取结果一致"
	)
	table.clear()
	assert_true(StoryCopy.beats().has("round_open"), "外部改动返回副本不影响缓存")


func test_round_open_fires_once_per_round_and_uses_final_beat() -> void:
	var catalog := _catalog()
	var run := _run()
	var beats := StoryBeats.new()
	var first: Array = beats.on_phase(run, RunLoop.Phase.SHOP, catalog)
	assert_eq(first.size(), 1, "第 1 回合商店应出一条回合开始")
	assert_eq(str(first[0].get("key", "")), "round_open:1")
	assert_eq(str(first[0].get("line", "")), str(StoryCopy.beats()["round_open"]["1"]["line"]))
	assert_true(str(first[0].get("speaker", "")) != "", "节拍带说话人")
	assert_true(beats.on_phase(run, RunLoop.Phase.SHOP, catalog).is_empty(), "同回合不重播")
	_run_rounds(run, [true, true])
	assert_eq(int(run.snapshot()["round_index"]), 3)
	var third: Array = beats.on_phase(run, RunLoop.Phase.SHOP, catalog)
	assert_eq(third.size(), 1, "进入第 3 回合出一句")
	assert_eq(str(third[0].get("key", "")), "round_open:3")
	assert_true(beats.on_phase(run, RunLoop.Phase.SHOP, catalog).is_empty())
	## 再赢 3 场到第 6 回合（wins 5）；为了让回合数走到末段，插一场败局。
	## 当前 round_index=3, wins=2, hearts=5 → 败、胜、胜 → round_index 6（>= cap）→ final
	_run_rounds(run, [false, true, true])
	assert_eq(int(run.snapshot()["round_index"]), 6)
	assert_eq(int(run.snapshot()["wins"]), 4)
	var last: Array = beats.on_phase(run, RunLoop.Phase.SHOP, catalog)
	var keys: Array = []
	for beat in last:
		keys.append(str(beat.get("key", "")))
	assert_true(keys.has("round_open:final"), "末段用 final 文案：%s" % str(keys))
	assert_eq(str(last[0].get("line", "")), str(StoryCopy.beats()["round_open"]["final"]["line"]))


func _run_rounds(run: RunLoop, outcomes: Array) -> void:
	for won in outcomes:
		_play_round(run, bool(won))


func test_match_point_fires_once_when_one_win_from_clear() -> void:
	var catalog := _catalog()
	var run := _run()
	var beats := StoryBeats.new()
	beats.on_phase(run, RunLoop.Phase.SHOP, catalog)
	## 败、胜、胜、胜、胜 → 第 6 回合 wins 4；再胜一场 → wins 5（cap-1）回商店即赛点
	_run_rounds(run, [false, true, true, true, true, true])
	var snap: Dictionary = run.snapshot()
	assert_eq(int(snap["wins"]), int(snap["wins_to_clear"]) - 1, "应正好差一胜通关")
	assert_eq(int(snap["phase"]), RunLoop.Phase.SHOP)
	var out: Array = beats.on_phase(run, snap["phase"], catalog)
	var keys: Array = []
	for beat in out:
		keys.append(str(beat.get("key", "")))
	assert_true(keys.has("match_point"), "差一胜应出赛点节拍：%s" % str(keys))
	assert_eq(
		str(out[keys.find("match_point")].get("line", "")),
		str(StoryCopy.beats()["match_point"]["line"])
	)
	assert_true(beats.on_phase(run, int(snap["phase"]), catalog).is_empty(), "赛点只出一次")
	assert_eq(int(run.snapshot()["wins"]), 5, "on_phase 不改规则状态")


func test_losing_streak_counts_settle_losses_once_and_resets_on_win() -> void:
	var catalog := _catalog()
	var run := _run()
	var beats := StoryBeats.new()
	beats.on_phase(run, RunLoop.Phase.SHOP, catalog)
	_play_to_settle(run, false)
	assert_true(beats.on_phase(run, RunLoop.Phase.SETTLE, catalog, false).is_empty(), "1 连败不出")
	assert_true(beats.on_phase(run, RunLoop.Phase.SETTLE, catalog, false).is_empty(), "同一次结算不重复计数")
	assert_eq(int(beats.state().get("loss_streak", -1)), 1, "只计 1 次连败")
	assert_true(run.return_to_shop())
	beats.on_phase(run, int(run.snapshot()["phase"]), catalog)
	_play_to_settle(run, false)
	var streak2: Array = beats.on_phase(run, RunLoop.Phase.SETTLE, catalog, false)
	assert_eq(streak2.size(), 1, "2 连败应出一句")
	assert_eq(str(streak2[0].get("key", "")), "losing_streak:2")
	assert_eq(int(beats.state().get("loss_streak", 0)), 2)
	assert_true(beats.on_phase(run, RunLoop.Phase.SETTLE, catalog, false).is_empty())
	assert_true(run.return_to_shop())
	beats.on_phase(run, int(run.snapshot()["phase"]), catalog)
	_play_to_settle(run, true)
	beats.on_phase(run, RunLoop.Phase.SETTLE, catalog, true)
	assert_eq(int(beats.state().get("loss_streak", -1)), 0, "赢一场重置连败")
	assert_true(run.return_to_shop())
	beats.on_phase(run, int(run.snapshot()["phase"]), catalog)
	_play_to_settle(run, false)
	assert_true(beats.on_phase(run, RunLoop.Phase.SETTLE, catalog, false).is_empty(), "1 连败不出")
	assert_true(run.return_to_shop())
	beats.on_phase(run, int(run.snapshot()["phase"]), catalog)
	_play_to_settle(run, false)
	assert_true(
		beats.on_phase(run, RunLoop.Phase.SETTLE, catalog, false).is_empty(), "2 连败档每局只出一次（已播出过）"
	)
	assert_eq(int(beats.state().get("loss_streak", -1)), 2, "连败重新累到 2")


func test_star3_beat_fires_once_per_unit_with_name() -> void:
	var catalog := _catalog()
	var run := _run()
	var beats := StoryBeats.new()
	beats.on_phase(run, RunLoop.Phase.SHOP, catalog)
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(beats.on_phase(run, RunLoop.Phase.SHOP, catalog).is_empty(), "两张 2★ 还没合 3★")
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	var out: Array = beats.on_phase(run, RunLoop.Phase.SHOP, catalog)
	assert_eq(out.size(), 1, "合出 3★ 应出一条")
	assert_eq(str(out[0].get("key", "")), "star3:otter_towel")
	var unit_name := RunNames.unit(catalog, "otter_towel")
	var line := str(out[0].get("line", ""))
	assert_true(line.contains(unit_name), "文案应替换 {name}：%s" % line)
	assert_false(line.contains("{name}"), "占位符应被替换")
	assert_true(beats.on_phase(run, RunLoop.Phase.SHOP, catalog).is_empty(), "同一只 3★ 只出一次")
	assert_true(bool(run.debug("add_bench", {"unit_id": "snore_cotton", "star": 2})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "snore_cotton", "star": 2})))
	var second: Array = beats.on_phase(run, RunLoop.Phase.SHOP, catalog)
	assert_eq(second.size(), 1, "另一只 3★ 再出一条")
	assert_eq(str(second[0].get("key", "")), "star3:snore_cotton")


func test_state_roundtrip_and_resume_suppresses_replay() -> void:
	var catalog := _catalog()
	var run := _run()
	var beats := StoryBeats.new()
	var first: Array = beats.on_phase(run, RunLoop.Phase.SHOP, catalog)
	assert_eq(first.size(), 1)
	var st := beats.state()
	assert_true((st.get("seen", []) as Array).has("round_open:1"), "state 记住已播出 key")
	var restored := StoryBeats.new()
	restored.restore(st)
	assert_true(restored.on_phase(run, RunLoop.Phase.SHOP, catalog).is_empty(), "恢复后同回合不重播")
	## 老快照没有 story_beats 字段：suppress_for_resume 按当前进度补齐已看过
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	var legacy := StoryBeats.new()
	legacy.restore({})
	legacy.suppress_for_resume(run)
	var after: Array = legacy.on_phase(run, RunLoop.Phase.SHOP, catalog)
	for beat in after:
		assert_false(str(beat.get("key", "")).begins_with("star3:"), "恢复时已有的 3★ 不重播")
		assert_ne(str(beat.get("key", "")), "round_open:1", "恢复时当前回合不重播")
	## 连败计数随 state 往返
	var losses := StoryBeats.new()
	losses.restore({"seen": [], "loss_streak": 1})
	assert_eq(int(losses.state().get("loss_streak", 0)), 1)


func test_toast_is_non_blocking_queues_auto_fades_and_click_skips() -> void:
	var toast := StoryBeatToast.make()
	add_child_autofree(toast)
	await get_tree().process_frame
	assert_false(toast.is_active(), "初始不显示")
	toast.show_beat({"key": "a", "speaker": "小队长", "line": "第一句"}, 140.0)
	toast.show_beat({"key": "b", "speaker": "训练员", "line": "第二句"}, 140.0)
	assert_true(toast.is_active(), "入队即显示")
	assert_true(toast.visible)
	assert_eq(toast.current_text(), "第一句")
	assert_eq(toast.current_speaker(), "小队长")
	assert_eq(toast.pending_count(), 1, "第二条排队")
	assert_eq(toast.mouse_filter, Control.MOUSE_FILTER_IGNORE, "根节点不吃点击")
	var panel := toast.find_child("StoryBeatPanel", true, false) as Control
	assert_not_null(panel, "须有短条面板")
	assert_eq(panel.mouse_filter, Control.MOUSE_FILTER_STOP, "只有短条本体可点掉")
	toast.tick(StoryBeatToast.HOLD_SEC * 0.5)
	assert_true(toast.is_active(), "未到时间仍显示")
	assert_eq(toast.current_text(), "第一句", "显示中不切换")
	toast.tick(StoryBeatToast.HOLD_SEC)
	assert_eq(toast.current_text(), "第二句", "到点自动切下一条")
	assert_eq(toast.pending_count(), 0)
	toast.show_beat({"key": "c", "speaker": "小队长", "line": "第三句"}, 140.0)
	assert_eq(toast.pending_count(), 1)
	toast.skip_current()
	assert_eq(toast.current_text(), "第三句", "点掉当前条切下一条")
	toast.skip_current()
	assert_false(toast.is_active(), "队列空即收起")
	assert_false(toast.visible)
	toast.show_beat({"key": "d", "speaker": "小队长", "line": "第四句"}, 214.0)
	toast.tick(StoryBeatToast.HOLD_SEC + 1.0)
	assert_false(toast.is_active(), "到点自动淡出收起")
	toast.clear()
	assert_eq(toast.pending_count(), 0, "clear 清空队列")


func test_run_demo_shows_round_beat_once_and_resume_does_not_replay() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = "bath_lifeguard"
	add_child_autofree(demo)
	await get_tree().process_frame
	var toast: StoryBeatToast = demo._story_beat_toast
	assert_not_null(toast, "run_demo 应挂叙事节拍短条")
	assert_true(toast.is_active(), "新开一局第 1 回合应出节拍")
	var want := str(StoryCopy.beats()["round_open"]["1"]["line"])
	assert_eq(toast.current_text(), want, "显示第 1 回合文案")
	toast.clear()
	demo._refresh_phase()
	assert_false(toast.is_active(), "同回合再刷新不重播")
	## 3★：加两张 2★ 合并后刷新出现 star3 节拍
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	demo._refresh_phase()
	assert_true(toast.is_active(), "合出 3★ 应出节拍")
	assert_true(toast.current_text().contains(RunNames.unit(demo._catalog, "otter_towel")))
	toast.clear()
	## 断点快照带 story_beats：恢复后不重播第 1 回合
	var snap: Dictionary = RunSnapshot.capture(demo._run)
	snap["story_beats"] = demo._story_beats.state()
	demo.queue_free()
	await get_tree().process_frame
	var resumed: Node = RUN_DEMO.instantiate()
	resumed.pending_resume_snapshot = snap
	add_child_autofree(resumed)
	await get_tree().process_frame
	assert_false(resumed._story_beat_toast.is_active(), "断点恢复不重播已播节拍")
	## 老快照没有 story_beats 字段同样不重播当前回合
	resumed.queue_free()
	await get_tree().process_frame
	var legacy_snap: Dictionary = snap.duplicate(true)
	legacy_snap.erase("story_beats")
	var legacy: Node = RUN_DEMO.instantiate()
	legacy.pending_resume_snapshot = legacy_snap
	add_child_autofree(legacy)
	await get_tree().process_frame
	assert_false(legacy._story_beat_toast.is_active(), "老快照恢复也不重播")
