class_name RunSaveBridge
extends RefCounted

## 局内断点存档接线：run_demo 只在启动/相位刷新/恢复时调这里。
## 规则快照与恢复在 RunLoop.export_state/restore_state；落盘在 GameSave/SaveStore（platform/）。
## 断点时机：进入商店 / 布阵（每次相位刷新落盘）；结算 / 通关 / 失败清档（通关失败记入 meta）。
## 中途战斗被打断：最后一次落盘是开战前的布阵快照，继续时回到本回合布阵相位重新开战。

var _demo: Node


func setup(demo: Node) -> void:
	_demo = demo


func apply_settings() -> void:
	## 启动时把存档里的设置应用到全局音效与触觉壳。
	var settings: Dictionary = GameSave.new().load_settings()
	Sfx.muted = bool(settings.get("sfx_muted", false))
	if _demo._shell != null:
		_demo._shell.haptic_enabled = bool(settings.get("haptics", true))


func toggle_sfx_muted() -> void:
	Sfx.muted = not Sfx.muted
	GameSave.new().set_sfx_muted(Sfx.muted)
	_demo._append_log(I18n.t("battle.oplog.sfx_off" if Sfx.muted else "battle.oplog.sfx_on"))


func start_or_resume(snapshot: Dictionary, leader_id: String) -> void:
	## 新开一趟（start_run + 可选带队人），或从断点快照恢复；两者最后都刷新相位。
	## 每日挑战按日期 seed 开局（DailyChallenge.seed_for_date），主线仍固定 seed 1。
	_demo._run_end_recorded = false
	_demo._run_new_stage_unlocks = []
	if not snapshot.is_empty() and RunSnapshot.restore(_demo._run, snapshot):
		_reset_transient()
		_restore_story_beats(snapshot)
		_demo._refresh_phase()
		return
	var daily_date := _daily_date()
	var seed_value := DailyChallenge.seed_for_date(daily_date) if daily_date != "" else 1
	_demo._run.start_run(seed_value)
	if _demo._story_beats != null:
		_demo._story_beats.reset()
	if _demo._story_beat_toast != null:
		_demo._story_beat_toast.clear()
	if leader_id != "":
		_demo._run.apply_leader(leader_id)
	_demo._refresh_phase()


func _daily_date() -> String:
	## 当前这趟是否为每日挑战（run_demo._daily_date 记日期键；主线为空串）。
	var raw: Variant = _demo.get("_daily_date")
	return str(raw) if raw != null else ""


func restore(snapshot: Dictionary) -> bool:
	## 已预建的 run_demo（标题页空闲时搭好）从断点恢复；失败返回 false 由调用方丢弃存档。
	if not RunSnapshot.restore(_demo._run, snapshot):
		return false
	_demo._run_end_recorded = false
	_demo._run_new_stage_unlocks = []
	_reset_transient()
	_restore_story_beats(snapshot)
	_demo._refresh_phase()
	return true


func save_breakpoint() -> void:
	## 每次相位刷新调用：商店/布阵落盘；结算/通关/失败清掉进行中的一趟。
	var run: RunLoop = _demo._run
	var snap: Dictionary = run.snapshot()
	if str(snap.get("leader_id", "")) == "":
		return
	var phase := int(snap.get("phase", -1))
	var game_save := GameSave.new()
	_record_seen_units(run, game_save)
	_record_star3_units(run, game_save)
	_record_seen_items(run, game_save, snap)
	var daily_date := _daily_date()
	if daily_date != "":
		## 每日挑战独立于主线存档：不写/不清 run 槽，只在整趟通关/失败时合并当日最佳。
		if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
			if bool(_demo._run_end_recorded):
				return
			_demo._run_end_recorded = true
			game_save.record_daily_result(daily_date, _daily_record(run, phase))
			_notify_unlocks(game_save.sync_unlocks())
		return
	if phase == RunLoop.Phase.SHOP or phase == RunLoop.Phase.LINEUP:
		var snapshot: Dictionary = RunSnapshot.capture(run)
		## 叙事节拍已播出 key / 连败计数跟着断点走（sim 快照不认这个键，恢复时由本类读出）。
		if _demo._story_beats != null:
			snapshot["story_beats"] = _demo._story_beats.state()
		game_save.save_run(snapshot)
	elif phase == RunLoop.Phase.SETTLE:
		game_save.clear_run()
	elif phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
		if bool(_demo._run_end_recorded):
			return
		_demo._run_end_recorded = true
		if phase == RunLoop.Phase.RUN_CLEAR:
			## 新解锁关卡：必须在 finish_run 写入 meta 之前按 pre_meta 判定（只读展示用）。
			_demo._run_new_stage_unlocks = _new_stage_unlocks(run, game_save)
		var new_ids: Array = game_save.finish_run(
			phase == RunLoop.Phase.RUN_CLEAR,
			int(snap.get("round_index", 1)),
			str(snap.get("stage_id", run._stage_id)),
			int(snap.get("wins", 0))
		)
		_notify_unlocks(new_ids)


func _new_stage_unlocks(run, game_save: GameSave = null) -> Array:
	## 本次通关新解锁的关卡 id：StageService.stages_unlocked_by(stage_id) 里 pre_meta 尚未解锁的。
	## 只读判定（不改存档 / run 快照 / 规则）；每日挑战不解锁关卡；非 RUN_CLEAR 返回空。
	if run == null:
		return []
	if _daily_date() != "":
		return []
	var snap: Dictionary = run.snapshot()
	if int(snap.get("phase", -1)) != RunLoop.Phase.RUN_CLEAR:
		return []
	var save_obj: GameSave = game_save if game_save != null else GameSave.new()
	var pre_meta: Dictionary = save_obj.load_meta()
	var out: Array = []
	for stage_key in StageService.stages_unlocked_by(str(snap.get("stage_id", run._stage_id))):
		if not StageService.is_unlocked(stage_key, pre_meta):
			out.append(stage_key)
	return out


func _record_seen_units(run: RunLoop, game_save: GameSave) -> void:
	## 图鉴收集目标：本局出现在货架 / 场上 / 备战席 / 战斗（敌阵）的棋子记入 meta.seen_units，
	## 只计 pool_24（CodexCollection.filter_pool）；主线与每日挑战共用，不改规则、不动 run 快照语义。
	## 首次遇见的新增 id 交给 run_demo.queue_seen_toasts（复用叙事节拍短条，非阻塞、只提示）。
	var ids: Array = CodexCollection.filter_pool(_collect_seen_units(run))
	if ids.is_empty():
		return
	var added: Array = game_save.record_seen_units(ids)
	if added.is_empty():
		return
	var phase := int(run.snapshot().get("phase", -1))
	if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
		## 结算屏不叠收集提示（「新解锁」短条在那时播），照常入册。
		return
	if _demo == null or not _demo.has_method("queue_seen_toasts"):
		return
	_demo.queue_seen_toasts(added)


func _record_star3_units(run: RunLoop, game_save: GameSave) -> void:
	## 图鉴 3★ 达成收集：场上 / 备战席里 star>=3 的棋子记入 meta.star3_units（只计 pool_24）；
	## 只读 run 棋子，不改规则、不动 run 快照语义；无新增不写盘。
	var ids: Array = CodexCollection.filter_pool(_collect_star3_units(run))
	if ids.is_empty():
		return
	GameSaveCollection.record_star3_units(game_save, ids)


func _record_seen_items(run: RunLoop, game_save: GameSave, snap: Dictionary) -> void:
	## 图鉴饰品收集：货架 item 报 / 场上 / 备战席骨架的 item_id + 快照 run_items（本局获得过的饰品）
	## 记入 meta.seen_items，只计 data/items 池（CodexCollection.item_filter_pool）；只读 run / 快照，
	## 不改规则、不动 run 槽语义；无新增不写盘（不走 GameSave public 方法，直调 GameSaveCollection）。
	## 首次遇见的新增 id 交给 run_demo.queue_item_seen_toasts（结算屏不叠收集提示，只入册）。
	var ids: Array = CodexCollection.item_filter_pool(_collect_seen_items(run, snap))
	if ids.is_empty():
		return
	var added: Array = GameSaveCollection.record_seen_items(game_save, ids)
	if added.is_empty():
		return
	var phase := int(run.snapshot().get("phase", -1))
	if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
		## 结算屏不叠收集提示（「新解锁」短条在那时播），照常入册。
		return
	if _demo == null or not _demo.has_method("queue_item_seen_toasts"):
		return
	_demo.queue_item_seen_toasts(added)


func _collect_seen_items(run, snap: Dictionary) -> Array:
	var out: Array = []
	for raw_offer in run.shop_offers():
		if typeof(raw_offer) == TYPE_DICTIONARY:
			_push_seen_id(out, (raw_offer as Dictionary).get("item_id", ""))
	for slot in Board.SLOT_COUNT:
		_push_seen_id(out, run.field_piece(slot).get("item_id", ""))
	for index in run.bench_count():
		_push_seen_id(out, run.bench_piece(index).get("item_id", ""))
	var run_items: Variant = snap.get("run_items", [])
	if typeof(run_items) == TYPE_ARRAY:
		for raw in run_items as Array:
			_push_seen_id(out, raw)
	return out


func _collect_star3_units(run: RunLoop) -> Array:
	var out: Array = []
	for slot in Board.SLOT_COUNT:
		_push_star3_id(out, run.field_piece(slot))
	for index in run.bench_count():
		_push_star3_id(out, run.bench_piece(index))
	return out


func _push_star3_id(out: Array, piece: Dictionary) -> void:
	if int(piece.get("star", 1)) < 3:
		return
	var uid := str(piece.get("unit_id", ""))
	if uid != "":
		out.append(uid)


func _collect_seen_units(run: RunLoop) -> Array:
	var out: Array = []
	for raw_offer in run.shop_offers():
		if typeof(raw_offer) == TYPE_DICTIONARY:
			_push_seen_id(out, (raw_offer as Dictionary).get("unit_id", ""))
	for slot in Board.SLOT_COUNT:
		_push_seen_id(out, run.field_piece(slot).get("unit_id", ""))
	for index in run.bench_count():
		_push_seen_id(out, run.bench_piece(index).get("unit_id", ""))
	if run.battle() != null:
		for slot in Board.SLOT_COUNT:
			_push_seen_id(out, run.enemy_field_piece(slot).get("unit_id", ""))
	return out


func _push_seen_id(out: Array, raw: Variant) -> void:
	var uid := str(raw) if raw != null else ""
	if uid != "":
		out.append(uid)


func _notify_unlocks(ids: Array) -> void:
	## 局外解锁（图鉴「手记」彩蛋）：有新解锁就交给 run_demo 的短条提示（只提示，不改规则）。
	if ids.is_empty() or _demo == null or not _demo.has_method("queue_unlock_toasts"):
		return
	_demo.queue_unlock_toasts(ids)


func _daily_record(run: RunLoop, phase: int) -> Dictionary:
	## 一局每日挑战的事实快照 → DailyChallenge 记录（星级 = 场上 + 备战席棋子星级总和）。
	var snap: Dictionary = run.snapshot()
	var stars := 0
	for slot in Board.SLOT_COUNT:
		var field_piece: Dictionary = run.field_piece(slot)
		if not field_piece.is_empty():
			stars += int(field_piece.get("star", 1))
	for index in run.bench_count():
		var bench_piece: Dictionary = run.bench_piece(index)
		stars += int(bench_piece.get("star", 1))
	return (
		DailyChallenge
		. make_record(
			{
				"cleared": phase == RunLoop.Phase.RUN_CLEAR,
				"wins": int(snap.get("wins", 0)),
				"rounds": int(snap.get("round_index", 1)),
				"stars": stars,
				"hearts": int(snap.get("hearts", 0)),
				"leader": str(snap.get("leader_id", "")),
			}
		)
	)


func _restore_story_beats(snapshot: Dictionary) -> void:
	## 断点恢复：读回已播节拍 + 连败计数，并按当前进度压制（不重播）。
	var beats: StoryBeats = _demo._story_beats
	if beats == null:
		return
	beats.restore(snapshot.get("story_beats", {}))
	beats.suppress_for_resume(_demo._run)
	if _demo._story_beat_toast != null:
		_demo._story_beat_toast.clear()


func _reset_transient() -> void:
	## 恢复断点前清掉表现层临时态（选中、日志、特效、技能浮层、相位缓存），避免串上一趟。
	var d: Node = _demo
	d._event_cursor = 0
	d._playing = false
	d._beat_timer = 0.0
	d._paused = false
	d._selected_bench = -1
	d._selected_field = -1
	d._pre_battle_field.clear()
	d._highlight.clear()
	d._status_overlay.clear()
	d._bubble_text.clear()
	d._bubble_ttl.clear()
	d._float_text.clear()
	d._float_ttl.clear()
	d._log_lines.clear()
	d._settle_key = ""
	if d._story_beats != null:
		d._story_beats.reset()
	if d._story_beat_toast != null:
		d._story_beat_toast.clear()
	if d._skill_info != null:
		d._skill_info.close_panel()
	if d._phase != null:
		d._phase._last_phase = -1
