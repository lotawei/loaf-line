class_name RunDemoPhase
extends RefCounted

## 四屏相位切换：按 RunLoop.Phase 决定哪块 UI 亮、哪些动画状态清、
## 并把该相位要画的内容交给商店视图 / 文案 / 战场播放 / 结算卡。

var _demo: Node
var _last_phase: int = -1


static func settle_action_icon(phase: int) -> String:
	## 结算主按钮图标按相位取：整趟结束（RUN_CLEAR / RUN_OVER）是「再来一局」→ refresh，
	## 中途结算（SETTLE）是「回商店」→ back。不按按钮文案猜，避免切语言/改文案就失效。
	if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
		return "refresh"
	return "back"


func setup(demo: Node) -> void:
	_demo = demo


func refresh() -> void:
	var snap: Dictionary = _demo._run.snapshot()
	## view 不再展示 LINEUP 中间页：任何路径落到 LINEUP（旧调用方 / 战斗中断续玩恢复）
	## 都在表现层收回商店，主 CTA 会按场上棋子变成「开始本回合」。
	if int(snap["phase"]) == RunLoop.Phase.LINEUP:
		if _demo._run.return_to_shop_from_lineup():
			snap = _demo._run.snapshot()
	var phase := int(snap["phase"])
	if phase == RunLoop.Phase.SHOP:
		_consume_leader_stage_notice()
	var entering_battle := phase == RunLoop.Phase.BATTLE and _last_phase != RunLoop.Phase.BATTLE
	if phase != RunLoop.Phase.BATTLE:
		## 离开战场先收仍在飞的特效 / 受击链 / 冲刺：它们手里攥着战斗相位的卡片基准，
		## 若不先收掉，重排后收尾会把旧位置写回去（回商店棋子永久偏移）。
		## 还没到点的施法前摇也在这里作废，避免前摇计时器跨相位落地。
		_demo._playback.cancel_cast()
		if _demo._fx != null:
			_demo._fx.flush_transients()
		_demo._vfx.clear_live()
		_demo._lunge.cancel_all()
	## 棋盘先按相位落到对应固定逻辑矩形（战斗/结算 stage；商店 stage_compact），再重画棋子
	ArenaBoard.present(_demo._board_block, phase == RunLoop.Phase.SHOP)
	_demo._hud_bar.refresh(snap)
	if _demo._synergy_bar != null:
		_demo._synergy_bar.refresh(_demo._run, phase)
	if _demo._battle_synergy != null:
		_demo._battle_synergy.sync_phase(_demo._run, phase, entering_battle)
	_demo._battle_exit.refresh(phase)
	_demo._shop_card.visible = phase == RunLoop.Phase.SHOP
	if _demo._shop_card.visible:
		_demo._shop_sheet.phase.text = RunDemoCopy.shop_phase_line(
			int(snap["round_index"]), _demo._run.shop_event_resolved()
		)
	_demo._skill_banner.set_idle_text(
		I18n.t("battle.vs_round", {"round": int(snap["round_index"])})
	)
	_demo._skill_stage.visible = phase != RunLoop.Phase.SHOP
	_demo._board_block.visible = (
		phase == RunLoop.Phase.SHOP
		or phase == RunLoop.Phase.BATTLE
		or phase == RunLoop.Phase.SETTLE
	)
	## 商店不需要看对面：把敌阵整块收起来，避免「我方怎么有空位」的误读
	var show_enemy := phase != RunLoop.Phase.SHOP
	## 棋盘上下「敌方在上 后3 前2 / 我方在下 前2 后3」标签已评估为无关字样：节点保留，任何相位都不显示。
	_demo._enemy_side_label.visible = false
	_demo._player_side_label.visible = false
	if _demo._enemy_wrap != null:
		_demo._enemy_wrap.visible = show_enemy
	## 棋盘吃满剩余空间（内容是居中的），商店紧贴底部按内容高度排
	_demo._board_block.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if phase != RunLoop.Phase.BATTLE and _demo._fx != null:
		## 战斗收尾：收掉闪白/星花与冲刺位移，保住倒地姿势（结算仍要看阵亡结果）；
		## 回商店时下面还会把所有卡片连姿态一起清成中性待机。
		_demo._refresh_battle_cards()
	if phase != RunLoop.Phase.BATTLE:
		_demo._paused = false
		_demo._pause_card.visible = false
	_demo._battle_bar.visible = phase == RunLoop.Phase.BATTLE and not _demo._paused
	_demo._battle_dock.visible = _demo._battle_bar.visible
	_demo._pause_card.visible = phase == RunLoop.Phase.BATTLE and _demo._paused
	_demo._settle_card.visible = (
		phase == RunLoop.Phase.SETTLE
		or phase == RunLoop.Phase.RUN_CLEAR
		or phase == RunLoop.Phase.RUN_OVER
	)
	var run_end_page := RunEndChrome.present_full_page(
		_demo._settle_card, _demo._modal_dim, _demo._board_block, phase, _demo._hud_bar
	)
	var modal_on: bool = (
		(_demo._settle_card.visible and not run_end_page) or _demo._pause_card.visible
	)
	_demo._modal_dim.visible = modal_on
	_demo._modal_layer.mouse_filter = (
		Control.MOUSE_FILTER_STOP if modal_on or run_end_page else Control.MOUSE_FILTER_IGNORE
	)
	_demo._copy.refresh_sell_button()
	if not _demo._settle_card.visible:
		_demo._settle_card.scale = Vector2.ONE
		_demo._settle_card.modulate = Color(1, 1, 1, 1)
		_demo._settle_card.pivot_offset = Vector2.ZERO
		_demo._settle_key = ""
	_demo._log_card.visible = _demo._log_enabled and RunPhaseChrome.shows_action_log(phase)
	if not _demo._log_card.visible:
		_demo._log_lines.clear()
		_demo._log.text = ""
	if phase == RunLoop.Phase.SHOP:
		sanitize_selection()
		## 从战斗回来时把动画状态机与卡片姿态一起清掉：否则 slot_anims 里的 faint 帧、
		## 受击链残留的位移/歪斜/压扁会跟着进商店，表现成「棋子放歪/看不到精灵」。
		_clear_field_cards()
		_demo._highlight.clear()
		_demo._status_overlay.clear()
		_demo._bubble_text.clear()
		_demo._float_text.clear()
		_demo._shop_view.rebuild_event_row()
		_demo._shop_view.rebuild_shop()
		_demo._shop_view.rebuild_shop_bench()
		## 商店相位没有 Battle，_refresh_battle_cards() 直接 return，必须单独重画我方 5 格
		_demo._refresh_lineup_field_cards()
		_demo._shop_view.refresh_shop_actions()
	elif phase == RunLoop.Phase.BATTLE:
		if entering_battle:
			_enter_battle()
		else:
			## 普通刷新只重画 chrome + 卡片，不重置游标、不重放历史事件。
			_demo._refresh_battle_cards()
	elif _demo._settle_card.visible:
		show_settle()
	_last_phase = phase


func _enter_battle() -> void:
	## 真正进入 BATTLE：归零游标/拍计时、清表现状态、首次消费开场事件。
	## 只有相位从非 BATTLE 切进来才调用（测试直调 refresh 也会走到），
	## 之后任何重画都不会再重放历史，避免音效/特效/顿帧被重复触发。
	_demo._event_cursor = 0
	_demo._beat_timer = 0.0
	_demo._playback.cancel_cast()
	_demo._playing = not _demo._paused
	_demo._btn_pause.text = I18n.t("battle.pause")
	_demo._highlight.clear()
	_demo._status_overlay.clear()
	_demo._bubble_text.clear()
	_demo._float_text.clear()
	var cursor_before: int = _demo._event_cursor
	_demo._playback.drain_events()
	if _demo._event_cursor == cursor_before:
		_demo._refresh_battle_cards()
	var notice := str(_demo._run.snapshot().get("battle_notice", ""))
	if notice != "":
		_demo._skill_banner.show_event_notice(notice)
		_demo._append_log("[color=#8A6A00]%s[/color]" % notice)


func _clear_field_cards() -> void:
	## 双方 10 张棋盘卡统一收尾：清字典 + 逐张 reset_card（两层姿态/位移/基准 meta 全归零）。
	var panels: Array = []
	for slot in Board.SLOT_COUNT:
		if _demo._player_slots.has(slot):
			panels.append(_demo._player_slots[slot])
		if _demo._enemy_slots.has(slot):
			panels.append(_demo._enemy_slots[slot])
	_demo._fx.clear_all_cards(panels)


func sanitize_selection() -> void:
	## 买完/放完刷新相位时校正选择，而不是一律清空 —— 否则刚买的棋子立刻丢失选中，
	## 玩家点棋盘毫无反应（「买了上不了阵」）。
	var phase := int(_demo._run.snapshot()["phase"])
	if phase != RunLoop.Phase.SHOP and phase != RunLoop.Phase.LINEUP:
		_demo._selected_bench = -1
		_demo._selected_field = -1
		return
	if _demo._selected_bench >= _demo._run.bench_count() or _demo._selected_bench < -1:
		_demo._selected_bench = -1
	if _demo._selected_field >= 0 and _demo._run.field_unit_id(_demo._selected_field) == "":
		_demo._selected_field = -1


func show_settle() -> void:
	var snap: Dictionary = _demo._run.snapshot()
	var info: Dictionary = _demo._run.settle_info()
	var won := bool(info.get("won", false))
	_demo._settle_title.text = str(info.get("title", ""))
	_demo._settle_title.add_theme_color_override(
		"font_color", UiArt.COL_ACCENT if won else UiArt.COL_PINK
	)
	var note := str(info.get("consequence", ""))
	var hearts := int(snap["hearts"])
	var max_hearts := int(snap.get("max_hearts", RunEconomy.starting_hearts()))
	var wins := int(snap["wins"])
	var wins_to_clear := int(snap["wins_to_clear"])
	_demo._settle_note.visible = true
	_demo._settle_note.text = RunDemoCopy.settle_note(note, hearts, max_hearts, wins, wins_to_clear)
	RunBattleAwards.refresh(_demo._settle_panel, _demo._run.last_battle_report)
	RunItemCosts.refresh(_demo._settle_panel, _demo._run)
	## 首次刷新发生在 save_breakpoint() 之前（那边才把新解锁 id 写进 _run_new_stage_unlocks），
	## 这里先按 pre_meta 预览同口径的新解锁关卡，随后落盘结果保持一致。
	var new_stage_ids: Array = _demo._run_new_stage_unlocks
	if new_stage_ids.is_empty() and int(snap["phase"]) == RunLoop.Phase.RUN_CLEAR:
		new_stage_ids = _demo._save_bridge._new_stage_unlocks(_demo._run)
	SettleStageUnlock.refresh(
		_demo._settle_panel,
		_demo._run,
		{"daily_date": str(_demo._daily_date), "new_stage_ids": new_stage_ids}
	)
	SettleCoinReward.refresh(
		_demo._settle_panel,
		_demo._run,
		{"daily_date": str(_demo._daily_date), "recorded": bool(_demo._run_end_recorded)}
	)
	SettleNextStage.refresh(
		_demo._settle_panel,
		_demo._run,
		{"daily_date": str(_demo._daily_date), "meta": _next_stage_meta_preview(new_stage_ids)}
	)
	_refresh_daily_share(int(snap["phase"]))
	StorySettlePanel.refresh(
		_demo._settle_panel,
		_demo._run,
		_demo._catalog,
		int(snap["phase"]),
		_demo._run.last_battle_report
	)
	var actions: Array = _demo._run.settle_actions()
	_demo._settle_btn.text = (
		str(actions[0]) if not actions.is_empty() else I18n.t("settle.fallback_action")
	)
	UiArt.set_button_icon(_demo._settle_btn, settle_action_icon(int(snap["phase"])))
	UiArt.style_button(_demo._settle_btn, "primary")
	RunEndChrome.apply(_demo._settle_panel, int(snap["phase"]))
	_demo._battle_bar.visible = false
	## 棋盘保留在场上（死亡单位维持倒地姿势），由玩家点「回商店」才进入下一场
	var settle_key := "%d:%d" % [int(snap["round_index"]), int(snap["phase"])]
	if settle_key != _demo._settle_key:
		_demo._settle_key = settle_key
		play_settle_fx(bool(info.get("won", false)))
	_demo._append_log(
		RunDemoCopy.settle_log_line(
			_demo._settle_title.text, hearts, max_hearts, wins, wins_to_clear
		)
	)


func play_settle_fx(won: bool) -> void:
	SettleFx.play(_demo, _demo._settle_card, _demo._settle_title, won)
	_demo._sfx.play("win" if won else "lose")


func _next_stage_meta_preview(new_stage_ids: Array) -> Dictionary:
	## 结算卡「下一关」读 meta 判解锁：首次刷新早于 save_breakpoint（finish_run 才写 unlocked_stages），
	## 这里先按 pre_meta + 本次新解锁关做预览，落盘后读到的结果一致（同 SettleStageUnlock 口径）。
	var meta: Dictionary = GameSave.new().load_meta()
	for raw_id in new_stage_ids:
		meta = StageService.unlock_stage(meta, str(raw_id))
	return meta


func _refresh_daily_share(phase: int) -> void:
	## 每日挑战成绩卡：整趟结束（RUN_CLEAR / RUN_OVER）时把本趟记录纯合并进 meta.daily_best 预览
	## （save_breakpoint 随后落盘同一份记录），成绩卡与落盘结果一致；主线不传每日日期 → 隐藏。
	var daily_date := str(_demo._daily_date)
	var best_map: Dictionary = {}
	if daily_date != "":
		var meta: Dictionary = GameSave.new().load_meta()
		best_map = DailyChallenge.normalize_best_map(meta.get("daily_best", {}))
		if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
			var record: Dictionary = _demo._save_bridge._daily_record(_demo._run, phase)
			var merged: Dictionary = DailyChallenge.merge_best(meta, daily_date, record)
			best_map = DailyChallenge.normalize_best_map(merged.get("daily_best", {}))
	DailyShareCard.refresh(
		_demo._settle_panel,
		daily_date,
		best_map,
		phase,
		{"on_toast": Callable(_demo, "_toast_show")}
	)


func _consume_leader_stage_notice() -> void:
	## 进入新阶段时 sim 留了一条通知；这里只消费并出气泡横幅（文案取 data 的 name/text）。
	var stage := LeaderRuntime.take_stage_notice(_demo._run)
	if stage.is_empty():
		return
	var index := int(stage.get("index", 0))
	var prefix := I18n.t("leader.stage_prefix")
	if index == 2:
		prefix = I18n.t("leader.stage_awaken")
	elif index == 3:
		prefix = I18n.t("leader.stage_boost")
	var leader_id := str(stage.get("leader_id", ""))
	var stage_name := I18n.content_text(
		"leaders", leader_id, "stage%d_name" % index, str(stage.get("name", ""))
	)
	var title := "%s：%s" % [prefix, stage_name]
	var text := I18n.content_text(
		"leaders", leader_id, "stage%d_text" % index, str(stage.get("text", ""))
	)
	_demo._toast_show(title, text)
	_demo._append_log("[color=#8A6A00]%s · %s[/color]" % [title, text])
