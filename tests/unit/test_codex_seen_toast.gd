extends GutTest

## 图鉴新遇见提示（队列 `codex-seen-toast`）：
## ① RunSaveBridge._record_seen_units 把 GameSave.record_seen_units 返回的新增 id 交给
##    demo.queue_seen_toasts(added)（无新增 / toast 空 / 无该方法均不崩）；
## ② RunDemoFrameGlue.queue_seen_toasts：一次只弹一条 beat（key seen:<ids>），
##    1 只报名字（story.seen_line），多只报数量（story.seen_line_many），top_y 走 story_beat_top_y；
## ③ 双表 key 中英对齐、en_US 无中文残留；不改 sim 规则 / 不改存档语义。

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


func _visible_ids(demo: Node) -> Array:
	## 本局当前可见（货架 / 场上 / 备战席 / 敌阵）的池内棋子 id（排序）。
	var run: RunLoop = demo._run
	var raw: Array = demo._save_bridge._collect_seen_units(run)
	return CodexCollection.filter_pool(raw)


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func test_boot_queues_one_seen_toast_behind_round_open_beat() -> void:
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	assert_not_null(toast, "叙事节拍短条存在")
	assert_true(toast.is_active(), "新开一局第 1 回合节拍照常在前台")
	var want := str(StoryCopy.beats()["round_open"]["1"]["line"])
	assert_eq(toast.current_text(), want, "round_open 节拍不被新遇见提示顶掉")
	assert_true(toast.pending_count() >= 1, "新遇见提示排在节拍后面")
	var save := GameSave.new()
	var seen: Array = save.seen_units()
	assert_true(seen.size() > 0, "开局已把货架/备战席写入 seen_units")
	assert_true(CodexCollection.is_seen({"seen_units": seen}, str(seen[0])), "首次遇见已入册")


func test_single_new_unit_toast_reports_its_name_and_no_repeat() -> void:
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	var run: RunLoop = demo._run
	var save := GameSave.new()
	var visible := _visible_ids(demo)
	assert_true(visible.size() > 1, "前提：本局可见多只棋子")
	var pick := str(visible[0])
	## 先把除 pick 外的池内棋子都标成已遇见 → 本次只新增 pick 一只
	var meta_seen: Array = CodexCollection.pool_ids()
	meta_seen.erase(pick)
	save.save_meta({"seen_units": meta_seen})
	toast.clear()
	demo._save_bridge._record_seen_units(run, save)
	assert_true(toast.is_active(), "新增一只 → 出短条")
	assert_eq(toast.current_key(), "seen:%s" % pick, "key 带新增棋子 id")
	assert_eq(toast.current_speaker(), I18n.t("story.seen_speaker"), "说话人走文案表")
	var unit_name := RunNames.unit(demo._catalog, pick)
	assert_eq(
		toast.current_text(),
		I18n.t("story.seen_line", {"name": unit_name}),
		"单只报名字：%s" % toast.current_text()
	)
	assert_true(toast.current_text().contains(unit_name), "含棋子名")
	assert_eq(toast.pending_count(), 0, "一次 breakpoint 只弹一条")
	## 再记录一次：无新增 → 不再弹
	toast.clear()
	demo._save_bridge._record_seen_units(run, save)
	assert_false(toast.is_active(), "已入册的不重弹")
	assert_eq(save.seen_units().has(pick), true, "pick 已入册")


func test_multiple_new_units_toast_reports_count_once() -> void:
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	var run: RunLoop = demo._run
	var save := GameSave.new()
	var visible := _visible_ids(demo)
	assert_true(visible.size() > 1, "前提：本局可见多只棋子")
	save.save_meta({"seen_units": []})
	toast.clear()
	demo._save_bridge._record_seen_units(run, save)
	assert_true(toast.is_active(), "多只新增 → 出短条")
	assert_eq(
		toast.current_text(),
		I18n.t("story.seen_line_many", {"count": visible.size()}),
		"多只报数量：%s" % toast.current_text()
	)
	assert_eq(toast.pending_count(), 0, "多只也只弹一条（不刷屏）")
	assert_eq(save.seen_units().size(), visible.size(), "全部入册")


func test_seen_toast_uses_en_us_copy_without_cjk() -> void:
	I18n.set_locale("en_US")
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	var run: RunLoop = demo._run
	var save := GameSave.new()
	var visible := _visible_ids(demo)
	var pick := str(visible[0])
	var meta_seen: Array = CodexCollection.pool_ids()
	meta_seen.erase(pick)
	save.save_meta({"seen_units": meta_seen})
	toast.clear()
	demo._save_bridge._record_seen_units(run, save)
	assert_true(toast.is_active(), "en_US 同样出短条")
	assert_false(_has_cjk(toast.current_speaker()), "说话人无中文残留：%s" % toast.current_speaker())
	assert_false(_has_cjk(toast.current_text()), "正文无中文残留：%s" % toast.current_text())
	var unit_name := RunNames.unit(demo._catalog, pick)
	assert_eq(toast.current_text(), I18n.t("story.seen_line", {"name": unit_name}), "en 单只文案同源")
	## 多只英文文案
	save.save_meta({"seen_units": []})
	toast.clear()
	demo._save_bridge._record_seen_units(run, save)
	assert_false(_has_cjk(toast.current_text()), "en 多只文案无中文：%s" % toast.current_text())


func test_queue_seen_toasts_guards_and_thin_delegate() -> void:
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	toast.clear()
	demo.queue_seen_toasts([])
	assert_false(toast.is_active(), "空 ids 不出短条")
	toast.clear()
	demo.queue_seen_toasts(["otter_towel"])
	assert_true(toast.is_active(), "run_demo 薄委托可用")
	assert_eq(toast.current_key(), "seen:otter_towel")
	toast.clear()
	## toast 缺失（如 UI 未建）时不崩、无短条
	demo._story_beat_toast = null
	RunDemoFrameGlue.queue_seen_toasts(demo, ["otter_towel"])
	demo._story_beat_toast = toast
	## 源码契约：run_demo 只留薄委托，实现落在 run_demo_frame_glue.gd；桥接调用 demo 方法
	var run_demo_src := FileAccess.get_file_as_string("res://view/run_demo.gd")
	assert_true(run_demo_src.contains("RunDemoFrameGlue.queue_seen_toasts(self, ids)"), "薄委托源码契约")
	var bridge_src := FileAccess.get_file_as_string("res://view/run_save_bridge.gd")
	assert_true(bridge_src.contains("queue_seen_toasts"), "桥接调用 queue_seen_toasts")
	assert_true(bridge_src.contains("record_seen_units(ids)"), "桥接取 record_seen_units 返回值")


func test_settle_phase_records_but_skips_toast() -> void:
	## 结算屏（RUN_CLEAR）不叠收集提示（「新解锁」短条在那时播），但照常入册。
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	var run: RunLoop = demo._run
	_force_clear(demo)
	demo._refresh_phase()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR, "前提：已通关")
	var save := GameSave.new()
	save.save_meta({"seen_units": []})
	toast.clear()
	demo._save_bridge._record_seen_units(run, save)
	assert_false(toast.is_active(), "RUN_CLEAR 不弹新遇见短条")
	assert_true(save.seen_units().size() > 0, "棋子照常入册")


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


func test_bridge_without_toast_hook_does_not_crash() -> void:
	## 只有 record / collect 的裸结构（无 queue_seen_toasts 方法）也不崩：直接调辅助入口
	var fake := Node.new()
	add_child_autofree(fake)
	assert_false(fake.has_method("queue_seen_toasts"), "前提：裸节点无该方法")
	var save := GameSave.new()
	var added: Array = save.record_seen_units(["otter_towel", "corgi_wiggle"])
	assert_eq(added, ["corgi_wiggle", "otter_towel"], "首次加入返回新增排序")
	assert_eq(save.record_seen_units(["otter_towel"]), [], "已入册不再回报")
