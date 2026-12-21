extends GutTest

## 局外解锁（unlock-meta）：data/meta/unlocks.json 表校验 / UnlockTable 派生与登记 /
## meta.unlocks 持久化与老存档兼容 / 图鉴「手记」标签锁定提示与解锁内容 / 通关时结算短条提示。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const COLLECTION_SCENE := "res://view/collection.tscn"
const UNLOCKS_PATH := "res://data/meta/unlocks.json"


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	GameAssets.clear_cache()
	StoryCopy.reset()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	GameAssets.clear_cache()
	StoryCopy.reset()
	GameRouter.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _doc() -> Dictionary:
	assert_true(FileAccess.file_exists(UNLOCKS_PATH), "缺 data/meta/unlocks.json")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(UNLOCKS_PATH))
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "unlocks.json 须是 JSON 对象")
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


func _open_collection() -> Control:
	var packed := load(COLLECTION_SCENE) as PackedScene
	assert_not_null(packed)
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	return page


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev


func _force_clear(demo: Node, win: bool) -> void:
	## 直接驱动 run 走到 RUN_CLEAR / RUN_OVER（用 1★ 棋子避免顺带触发 3★ 节拍，只测解锁短条）。
	var run: RunLoop = demo._run
	var target := RunLoop.Phase.RUN_CLEAR if win else RunLoop.Phase.RUN_OVER
	var guard := 0
	while int(run.snapshot()["phase"]) != target:
		guard += 1
		if guard > 64:
			assert_true(false, "run did not reach end within 64 transitions")
			return
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
				run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
				run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			assert_true(run.go_to_lineup())
		elif phase == RunLoop.Phase.LINEUP:
			assert_true(run.begin_battle())
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": win})
		elif phase == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())
		else:
			assert_true(false, "unexpected phase %d" % phase)
			return


# —— 数据表 ——


func test_unlocks_data_valid_and_content_only() -> void:
	var doc := _doc()
	assert_eq(int(doc.get("schema_version", 0)), 1, "schema_version=1")
	var metrics: Variant = doc.get("metrics", {})
	assert_eq(typeof(metrics), TYPE_DICTIONARY, "metrics 应是对象")
	var entries := UnlockTable.entries()
	assert_gte(entries.size(), 5, "至少 5 条手记彩蛋")
	assert_eq(entries.size(), (doc.get("entries", []) as Array).size(), "条目都应归一化成功")
	var pool := RosterCatalog.pool_ids("pool_24")
	var seen: Array = []
	for entry in entries:
		var id := str(entry.get("id", ""))
		assert_true(id != "", "条目须有 id")
		assert_false(seen.has(id), "id 不得重复：%s" % id)
		seen.append(id)
		var title := str(entry.get("title", ""))
		var body := str(entry.get("body", ""))
		assert_true(title != "" and title.length() <= 8, "%s 标题 1~8 字：%s" % [id, title])
		assert_true(body != "" and body.length() <= 40, "%s 正文 1~40 字：%s" % [id, body])
		var metric := str(entry.get("metric", ""))
		assert_true((metrics as Dictionary).has(metric), "%s metric 须在 metrics：%s" % [id, metric])
		assert_gte(int(entry.get("count", 0)), 1, "%s count >= 1" % id)
		var unit_id := str(entry.get("unit_id", ""))
		assert_true(pool.has(unit_id), "%s unit_id 须在 24 池：%s" % [id, unit_id])
		# 纯内容：条目里不得有任何数值加成字段
		assert_false(entry.has("gold"), "%s 不得给金币" % id)
		assert_false(entry.has("reward"), "%s 不得有数值奖励" % id)


func test_default_meta_has_zero_unlocks_and_progress_text() -> void:
	var meta: Dictionary = GameSave.new().load_meta()
	assert_eq(meta.get("unlocks", []), [], "新存档无解锁")
	assert_eq(UnlockTable.unlocked_count(meta), 0)
	var first := UnlockTable.entry("first_clear")
	assert_false(first.is_empty(), "表里应有 first_clear")
	assert_false(UnlockTable.is_satisfied(first, meta), "0 通关不达标")
	assert_eq(UnlockTable.progress_text(first, meta), "还差 1 次通关", "通关 1 解锁提示")
	var lost := UnlockTable.entry("lost_3")
	assert_eq(UnlockTable.progress_text(lost, {"runs_lost": 1}), "还差 2 次失败")
	assert_eq(UnlockTable.progress_text(lost, {"runs_lost": 3}), "", "达标后不再显示还差")
	assert_eq(UnlockTable.entry("nope"), {}, "未知 id → {}")


func test_sync_registers_new_ids_once_and_handles_old_save() -> void:
	var meta := {"runs_cleared": 3}
	var new_ids := UnlockTable.sync(meta)
	assert_eq(new_ids, ["first_clear", "clear_3"], "3 通关一次登记两条（按表序）")
	assert_eq(meta.get("unlocks", []), ["first_clear", "clear_3"], "登记写回 meta")
	assert_eq(UnlockTable.sync(meta), [], "重复 sync 不再返回新解锁")
	# 老存档：有计数没 unlocks 字段，派生仍认解锁
	var old_meta := {"runs_cleared": 1}
	var first := UnlockTable.entry("first_clear")
	assert_true(UnlockTable.is_unlocked(first, old_meta), "老存档按计数派生已解锁")
	assert_eq(UnlockTable.sync(old_meta), ["first_clear"], "首次 sync 补登记，供提示一次")
	assert_eq(old_meta.get("unlocks", []), ["first_clear"])


func test_daily_cleared_metric_counts_cleared_days() -> void:
	var meta := {
		"daily_best":
		{
			"2026-12-19": {"cleared": false, "rounds": 2, "stars": 3, "leader": "", "score": 5},
			"2026-12-20": {"cleared": true, "rounds": 6, "stars": 9, "leader": "", "score": 900},
		}
	}
	var daily := UnlockTable.entry("daily_first")
	assert_eq(UnlockTable.metric_value("daily_cleared", meta), 1, "只数 cleared=true 的天")
	assert_true(UnlockTable.is_satisfied(daily, meta))
	assert_false(
		UnlockTable.is_satisfied(daily, {"daily_best": {"2026-12-19": {"cleared": false}}})
	)
	assert_eq(UnlockTable.progress_text(daily, {}), "还差 1 次每日挑战通关")


# —— GameSave meta 持久化 ——


func test_finish_run_persists_unlocks_and_returns_new_ids() -> void:
	var save := GameSave.new()
	var first := save.finish_run(true, 6, "stage_1")
	assert_eq(first, ["first_clear"], "首次通关解锁第一篇手记")
	assert_eq(save.load_meta().get("unlocks", []), ["first_clear"], "meta.unlocks 已持久化")
	assert_eq(save.unlocked_content(), ["first_clear"])
	assert_eq(save.finish_run(true, 6, "stage_1"), [], "第 2 次通关无新解锁")
	assert_eq(save.finish_run(true, 6, "stage_1"), ["clear_3"], "第 3 次通关解锁河堤常客")
	assert_eq(save.load_meta().get("unlocks", []), ["first_clear", "clear_3"])
	var lost1 := save.finish_run(false, 2, "stage_1")
	assert_eq(lost1, [], "失败 1 次不解锁")
	save.finish_run(false, 2, "stage_1")
	assert_eq(save.finish_run(false, 2, "stage_1"), ["lost_3"], "失败 3 次解锁输了也要吃饭")
	assert_true(save.load_meta().get("unlocks", []).has("lost_3"))


func test_sync_unlocks_for_daily_and_legacy_meta() -> void:
	var save := GameSave.new()
	var rec := DailyChallenge.make_record(
		{"cleared": true, "wins": 6, "rounds": 6, "stars": 5, "hearts": 2, "leader": "park_ranger"}
	)
	save.record_daily_result("2026-12-21", rec)
	assert_eq(save.load_meta().get("unlocks", []), [], "record_daily_result 只记当日最佳")
	assert_eq(save.sync_unlocks(), ["daily_first"], "每日挑战首次通关解锁今日不迟到")
	assert_eq(save.load_meta().get("unlocks", []), ["daily_first"], "sync 落盘")
	assert_eq(save.sync_unlocks(), [], "再次 sync 无新增")
	# 老存档（有计数、无 unlocks 字段）：load 归一化后 sync 补登记
	save.save_meta({"runs_cleared": 2, "runs_lost": 3})
	assert_eq(save.load_meta().get("unlocks", []), [])
	assert_eq(save.sync_unlocks(), ["first_clear", "lost_3"], "按表序补登记老存档已达标项")
	assert_eq(save.load_meta().get("unlocks", []), ["first_clear", "lost_3"])


# —— 图鉴「手记」标签 ——


func test_collection_journal_tab_locked_hints_then_unlocked_body() -> void:
	var page := _open_collection()
	await get_tree().process_frame
	var tab := page.find_child("BtnTab_journal", true, false) as Button
	assert_not_null(tab, "图鉴应有手记标签")
	assert_true(tab.text.begins_with("手记"), "标签文案：%s" % tab.text)
	assert_true(tab.text.contains("0/%d" % UnlockTable.entries().size()), "新存档 0 解锁：%s" % tab.text)
	tab.pressed.emit()
	await get_tree().process_frame
	var locked := page.find_child("JournalCard_lost_3", true, false)
	assert_not_null(locked, "应显示手记卡")
	if locked != null:
		var status_l := locked.find_child("JournalStatus_lost_3", true, false) as Label
		assert_not_null(status_l)
		assert_true(status_l.text.find("未解锁") >= 0, "未解锁提示：%s" % status_l.text)
		assert_true(status_l.text.find("还差 3 次失败") >= 0, "带进度提示：%s" % status_l.text)
		assert_null(locked.find_child("JournalBody_lost_3", true, false), "未解锁不露出正文")
		assert_null(locked.find_child("JournalSprite_lost_3", true, false), "未解锁不露立绘")

	# 通关 1 次后重开图鉴：手记 1/N，第一篇手记显示正文 + 立绘
	var save := GameSave.new()
	save.save_meta({"runs_cleared": 1})
	page.queue_free()
	await get_tree().process_frame
	var page2 := _open_collection()
	await get_tree().process_frame
	var tab2 := page2.find_child("BtnTab_journal", true, false) as Button
	assert_true(tab2.text.contains("1/%d" % UnlockTable.entries().size()), "1 解锁：%s" % tab2.text)
	tab2.pressed.emit()
	await get_tree().process_frame
	var card := page2.find_child("JournalCard_first_clear", true, false)
	assert_not_null(card)
	if card != null:
		var status_l := card.find_child("JournalStatus_first_clear", true, false) as Label
		assert_eq(status_l.text, "已解锁")
		var body_l := card.find_child("JournalBody_first_clear", true, false) as Label
		assert_not_null(body_l, "已解锁显示彩蛋正文")
		if body_l != null:
			assert_eq(body_l.text, str(UnlockTable.entry("first_clear").get("body", "")))
		var sprite := card.find_child("JournalSprite_first_clear", true, false) as TextureRect
		assert_not_null(sprite, "已解锁显示立绘")
		if sprite != null:
			assert_not_null(sprite.texture, "立绘纹理不为空")
	# 仍未解锁的条目保持锁定提示
	var still_locked := page2.find_child("JournalCard_clear_5", true, false)
	assert_not_null(still_locked)
	if still_locked != null:
		assert_null(still_locked.find_child("JournalBody_clear_5", true, false))


# —— 结算短条提示 ——


func test_run_clear_queues_unlock_toast_once() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = "bath_lifeguard"
	add_child_autofree(demo)
	await get_tree().process_frame
	var toast: StoryBeatToast = demo._story_beat_toast
	assert_not_null(toast)
	toast.clear()
	_force_clear(demo, true)
	demo._refresh_phase()
	assert_true(toast.is_active(), "通关应出解锁短条")
	assert_eq(toast.current_speaker(), "新解锁")
	assert_true(toast.current_text().contains("手记"), "短条文案：%s" % toast.current_text())
	assert_true(
		toast.current_text().contains(str(UnlockTable.entry("first_clear").get("title", ""))),
		"含条目标题：%s" % toast.current_text()
	)
	assert_eq(GameSave.new().unlocked_content(), ["first_clear"], "meta 已记解锁")
	toast.clear()
	demo._refresh_phase()
	assert_false(toast.is_active(), "同一趟不再重复提示")
