class_name TutorialFlow
extends RefCounted

## 新手引导的起停 / 推进 / 步骤应用块：_should_start / _start_from_state /
## _resolve_start_step / _tick_progress / _finish / _apply_step 原样从
## view/tutorial_overlay.gd 迁出（行为 / 文案 / 状态字段零变化）。
## 全 static，`host` 为 TutorialOverlay 实例：动态读写 `_active` / `_step_id` /
## `_step_index` / `_steps` / `_step_by_id` / `_done_checked` / `_done_cached` /
## `_stage_key` / `_target_rect` / `_explicit_rect` / `_has_target` / `_kicker` /
## `_text` / `_hint` / `_placement` / `_bubble_y` 并调 host 既有 helper
## （不写具体类型、不反向引用 TutorialOverlay 以避免 class_name 循环引用，
## 同 view/tutorial_targets.gd / view/tutorial_overlay_view.gd）。


static func should_start(host) -> bool:
	if host._active or host._demo == null or host._demo._run == null:
		return false
	if not host.is_visible_in_tree():
		return false
	var snap: Dictionary = host._demo._run.snapshot()
	if str(snap.get("leader_id", "")) == "":
		return false
	if int(snap.get("round_index", 0)) != 1:
		return false
	var phase := int(snap.get("phase", -1))
	if (
		phase != RunLoop.Phase.SHOP
		and phase != RunLoop.Phase.LINEUP
		and phase != RunLoop.Phase.BATTLE
	):
		return false
	if not host._done_checked:
		host._done_checked = true
		host._done_cached = GameSave.new().tutorial_done()
	return not host._done_cached


static func start_from_state(host) -> void:
	var step_id := resolve_start_step(host)
	if step_id == "":
		return
	host.show_step(step_id, Rect2())


static func resolve_start_step(host) -> String:
	## 中途进局（续玩 / 读档）按当前状态挑步骤，不把已完成的动作再教一遍。
	if host._steps.is_empty():
		return ""
	if not host._step_by_id.has("buy"):
		return str((host._steps[0] as Dictionary).get("id", ""))
	var phase := int(host._demo._run.snapshot().get("phase", -1))
	if phase == RunLoop.Phase.BATTLE:
		return "explain" if host._step_by_id.has("explain") else host._last_step_id()
	if host._has_field_unit():
		return "battle" if host._step_by_id.has("battle") else host._last_step_id()
	if phase == RunLoop.Phase.LINEUP or host._any_sold_offer():
		return "deploy" if host._step_by_id.has("deploy") else host._last_step_id()
	return "buy"


static func tick_progress(host) -> void:
	if not host._active:
		return
	match host._step_id:
		"buy":
			if host._any_sold_offer():
				host.advance()
		"deploy":
			if host._has_field_unit():
				host.advance()
		"battle":
			var phase := int(host._demo._run.snapshot().get("phase", -1))
			if (
				phase == RunLoop.Phase.BATTLE
				or phase == RunLoop.Phase.SETTLE
				or phase == RunLoop.Phase.RUN_CLEAR
				or phase == RunLoop.Phase.RUN_OVER
			):
				host.advance()
		_:
			pass


static func finish(host) -> void:
	## 完成 / 跳过：写 meta.tutorial_done=true，之后任何一趟都不再出现。
	GameSave.new().mark_tutorial_done()
	host._done_checked = true
	host._done_cached = true
	host._active = false
	host._step_id = ""
	host._step_index = -1
	host._stage_key = ""
	host._has_target = false
	host._target_rect = Rect2()
	host._explicit_rect = Rect2()
	host._time = 0.0
	host._set_visible_state(false)


static func apply_step(host, step: Dictionary) -> void:
	host._target_rect = Rect2()
	var copy: Dictionary = step
	var stage_key := ""
	if host._explicit_rect.size.x > 0.0:
		host._target_rect = host._explicit_rect
	elif str(step.get("id", "")) == "battle":
		var stage: String = host._battle_stage()
		host._stage_key = stage
		stage_key = stage
		var stages: Dictionary = step.get("stages", {}) if step.get("stages") is Dictionary else {}
		if stages.has(stage) and stages[stage] is Dictionary:
			copy = host._merged_step(step, stages[stage])
		var named := str(copy.get("target", ""))
		var ctrl: Control = (
			host._resolve_named_target(named) if named != "" else host._battle_stage_ctrl()
		)
		host._target_rect = host._canvas_rect(ctrl)
	else:
		host._target_rect = host._resolve_target_rect(step)
	copy = host._localized_copy(step, copy, stage_key)
	host._has_target = host._target_rect.size.x > 0.0 and host._target_rect.size.y > 0.0
	host._kicker = str(copy.get("kicker", ""))
	host._text = host._format_copy(str(copy.get("text", "")))
	host._hint = str(copy.get("hint", ""))
	host._placement = str(copy.get("placement", "above"))
	host._bubble_y = float(copy.get("bubble_y", -1.0))
	host._refresh_bubble()
