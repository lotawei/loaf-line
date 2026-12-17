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
	_demo._append_log("音效已%s" % ("关闭" if Sfx.muted else "打开"))


func start_or_resume(snapshot: Dictionary, leader_id: String) -> void:
	## 新开一趟（start_run + 可选带队人），或从断点快照恢复；两者最后都刷新相位。
	_demo._run_end_recorded = false
	if bool(_demo._preview_mock_active):
		snapshot = {}
	if not snapshot.is_empty() and RunSnapshot.restore(_demo._run, snapshot):
		_reset_transient()
		_demo._refresh_phase()
		return
	_demo._run.start_run(1)
	if leader_id != "":
		_demo._run.apply_leader(leader_id)
	_demo._refresh_phase()


func restore(snapshot: Dictionary) -> bool:
	## 已预建的 run_demo（标题页空闲时搭好）从断点恢复；失败返回 false 由调用方丢弃存档。
	if bool(_demo._preview_mock_active):
		## 本地预览货架 mock：忽略旧断点，直接新开一局看指定货架。
		_demo._run.start_run(1)
		_demo._run_end_recorded = false
		_reset_transient()
		_demo._refresh_phase()
		return true
	if not RunSnapshot.restore(_demo._run, snapshot):
		return false
	_demo._run_end_recorded = false
	_reset_transient()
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
	if phase == RunLoop.Phase.SHOP or phase == RunLoop.Phase.LINEUP:
		game_save.save_run(RunSnapshot.capture(run))
	elif phase == RunLoop.Phase.SETTLE:
		game_save.clear_run()
	elif phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
		if bool(_demo._run_end_recorded):
			return
		_demo._run_end_recorded = true
		game_save.finish_run(phase == RunLoop.Phase.RUN_CLEAR, int(snap.get("round_index", 1)))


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
	if d._skill_info != null:
		d._skill_info.close_panel()
	if d._phase != null:
		d._phase._last_phase = -1
