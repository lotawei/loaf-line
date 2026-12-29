extends GutTest

## 图鉴新遇见饰品提示（队列 `codex-item-seen-toast`，与棋子 `codex-seen-toast` 对称）：
## ① RunSaveBridge._record_seen_items 把 GameSaveCollection.record_seen_items 返回的新增 id 交给
##    demo.queue_item_seen_toasts(added)（无新增 / toast 空 / 无该方法均不崩）；
## ② RunDemoFrameGlue.queue_item_seen_toasts：一次只弹一条 beat（key item_seen:<ids>），
##    1 件报名字（story.item_seen_line），多件报数量（story.item_seen_line_many），top_y 走 story_beat_top_y；
## ③ 结算相位（RUN_CLEAR / RUN_OVER）只入册不弹；en_US 无中文残留；不改 sim 规则 / 不改存档语义。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()
	StoryCopy.reset()


func after_each() -> void:
	I18n.reset()
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = "bath_lifeguard"
	add_child_autofree(demo)
	await get_tree().process_frame
	return demo


func _visible_items(demo: Node) -> Array:
	## 本局当前可见（货架 item 报 / 场上 / 备战席 / 快照 run_items）的池内饰品 id（排序）。
	var run: RunLoop = demo._run
	var raw: Array = demo._save_bridge._collect_seen_items(run, run.snapshot())
	return CodexCollection.item_filter_pool(raw)


func _item_raw_name(item_id: String) -> String:
	var def: Dictionary = GameAssets.json("res://data/items/%s.json" % item_id)
	return str(def.get("name", item_id))


func _item_display_name(item_id: String) -> String:
	return I18n.content_text("items", item_id, "name", _item_raw_name(item_id))


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func test_single_new_item_toast_reports_its_name_and_no_repeat() -> void:
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	assert_not_null(toast, "叙事节拍短条存在")
	var run: RunLoop = demo._run
	run._memory.receive_item("yarn_ball")
	var save := GameSave.new()
	var items := _visible_items(demo)
	assert_true(items.size() > 0, "前提：本局可见至少 1 件饰品")
	var pick := str(items[0])
	## 先把除 pick 外的饰品都标成已遇见 → 本次只新增 pick 一件
	var meta_seen: Array = CodexCollection.item_pool_ids()
	meta_seen.erase(pick)
	save.save_meta({"seen_items": meta_seen})
	toast.clear()
	demo._save_bridge._record_seen_items(run, save, run.snapshot())
	assert_true(toast.is_active(), "新增一件 → 出短条")
	assert_eq(toast.current_key(), "item_seen:%s" % pick, "key 带新增饰品 id")
	assert_eq(toast.current_speaker(), I18n.t("story.item_seen_speaker"), "说话人走文案表")
	var item_name := _item_display_name(pick)
	assert_eq(
		toast.current_text(),
		I18n.t("story.item_seen_line", {"name": item_name}),
		"单件报名字：%s" % toast.current_text()
	)
	assert_true(toast.current_text().contains(item_name), "含饰品名")
	assert_eq(toast.pending_count(), 0, "一次 breakpoint 只弹一条")
	## 再记录一次：无新增 → 不再弹
	toast.clear()
	demo._save_bridge._record_seen_items(run, save, run.snapshot())
	assert_false(toast.is_active(), "已入册的不重弹")
	assert_true(GameSaveCollection.seen_items(save).has(pick), "pick 已入册")


func test_multiple_new_items_toast_reports_count_once() -> void:
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	var run: RunLoop = demo._run
	run._memory.receive_item("yarn_ball")
	run._memory.receive_item("bow")
	var save := GameSave.new()
	var items := _visible_items(demo)
	assert_true(items.size() > 1, "前提：本局可见多件饰品")
	save.save_meta({"seen_items": []})
	toast.clear()
	demo._save_bridge._record_seen_items(run, save, run.snapshot())
	assert_true(toast.is_active(), "多件新增 → 出短条")
	assert_eq(
		toast.current_text(),
		I18n.t("story.item_seen_line_many", {"count": items.size()}),
		"多件报数量：%s" % toast.current_text()
	)
	assert_eq(toast.pending_count(), 0, "多件也只弹一条（不刷屏）")
	assert_eq(GameSaveCollection.seen_items(save).size(), items.size(), "全部入册")


func test_no_new_items_no_toast() -> void:
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	var run: RunLoop = demo._run
	run._memory.receive_item("yarn_ball")
	var save := GameSave.new()
	save.save_meta({"seen_items": CodexCollection.item_pool_ids()})
	toast.clear()
	demo._save_bridge._record_seen_items(run, save, run.snapshot())
	assert_false(toast.is_active(), "无新增不弹短条")


func test_settle_phase_records_but_skips_toast() -> void:
	## 结算屏（RUN_CLEAR）不叠收集提示（「新解锁」短条在那时播），但照常入册。
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	var run: RunLoop = demo._run
	run._memory.receive_item("yarn_ball")
	_force_clear(demo)
	demo._refresh_phase()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR, "前提：已通关")
	var save := GameSave.new()
	save.save_meta({"seen_items": []})
	toast.clear()
	demo._save_bridge._record_seen_items(run, save, run.snapshot())
	assert_false(toast.is_active(), "RUN_CLEAR 不弹新遇见饰品短条")
	assert_true(GameSaveCollection.seen_items(save).has("yarn_ball"), "饰品照常入册")


func test_item_seen_toast_uses_en_us_copy_without_cjk() -> void:
	assert_true(I18n.set_locale("en_US"))
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	var run: RunLoop = demo._run
	run._memory.receive_item("yarn_ball")
	var save := GameSave.new()
	var items := _visible_items(demo)
	var pick := str(items[0])
	var meta_seen: Array = CodexCollection.item_pool_ids()
	meta_seen.erase(pick)
	save.save_meta({"seen_items": meta_seen})
	toast.clear()
	demo._save_bridge._record_seen_items(run, save, run.snapshot())
	assert_true(toast.is_active(), "en_US 同样出短条")
	assert_false(_has_cjk(toast.current_speaker()), "说话人无中文残留：%s" % toast.current_speaker())
	assert_false(_has_cjk(toast.current_text()), "正文无中文残留：%s" % toast.current_text())
	assert_eq(
		toast.current_text(),
		I18n.t("story.item_seen_line", {"name": _item_display_name(pick)}),
		"en 单件文案同源"
	)
	## 多件英文文案
	save.save_meta({"seen_items": []})
	toast.clear()
	demo._save_bridge._record_seen_items(run, save, run.snapshot())
	assert_false(_has_cjk(toast.current_text()), "en 多件文案无中文：%s" % toast.current_text())


func test_queue_item_seen_toasts_guards_and_thin_delegate() -> void:
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	toast.clear()
	demo.queue_item_seen_toasts([])
	assert_false(toast.is_active(), "空 ids 不出短条")
	toast.clear()
	demo.queue_item_seen_toasts(["yarn_ball"])
	assert_true(toast.is_active(), "run_demo 薄委托可用")
	assert_eq(toast.current_key(), "item_seen:yarn_ball")
	assert_eq(
		toast.current_text(),
		I18n.t("story.item_seen_line", {"name": _item_display_name("yarn_ball")}),
		"名字与图鉴饰品卡同源（content_text items/name）"
	)
	toast.clear()
	## toast 缺失（如 UI 未建）时不崩、无短条
	demo._story_beat_toast = null
	RunDemoFrameGlue.queue_item_seen_toasts(demo, ["yarn_ball"])
	demo._story_beat_toast = toast
	## 源码契约：run_demo 只留薄委托，实现落在 run_demo_frame_glue.gd；桥接调用 demo 方法
	var run_demo_src := FileAccess.get_file_as_string("res://view/run_demo.gd")
	assert_true(
		run_demo_src.contains("RunDemoFrameGlue.queue_item_seen_toasts(self, ids)"), "薄委托源码契约"
	)
	var bridge_src := FileAccess.get_file_as_string("res://view/run_save_bridge.gd")
	assert_true(bridge_src.contains("queue_item_seen_toasts"), "桥接调用 queue_item_seen_toasts")
	assert_true(
		bridge_src.contains("record_seen_items(game_save, ids)"), "桥接取 record_seen_items 返回值"
	)


func _force_clear(demo: Node) -> void:
	var run: RunLoop = demo._run
	var guard := 0
	while int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_CLEAR:
		guard += 1
		if guard > 64:
			assert_true(false, "run did not reach RUN_CLEAR within 64 transitions")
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
			run.debug("finish_battle", {"won": true})
		elif phase == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())
		else:
			assert_true(false, "unexpected phase %d" % phase)
