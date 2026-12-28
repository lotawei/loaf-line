class_name TutorialLifecycle
extends RefCounted

## 新手引导的流程编排 / 帧驱动块：show_step / advance / skip / sync_now /
## process / sync / battle_stage / battle_stage_ctrl 原样从 view/tutorial_overlay.gd
## 迁出（行为 / 文案 / 状态字段 / queue_redraw 零变化）。全 static，`host` 为
## TutorialOverlay 实例：动态读写其状态字段并调 host 既有 helper（不写具体类型、不反向引用
## TutorialOverlay 以避免 class_name 循环引用，同 tutorial_flow.gd /
## tutorial_overlay_view.gd）。


static func show_step(host, step_id: String, target_rect: Rect2 = Rect2()) -> void:
	## 宿主 / 测试入口：显示指定步骤；target_rect 为空时按当前控件自动取目标。
	if not host._step_by_id.has(step_id):
		return
	host._active = true
	host._step_id = step_id
	host._step_index = host._index_of(step_id)
	host._time = 0.0
	host._explicit_rect = target_rect
	host._stage_key = ""
	host._apply_step(host._step_by_id[step_id])
	host._set_visible_state(true)


static func advance(host) -> void:
	## 进入下一步；最后一步之后再前进一步 = 引导完成（写 tutorial_done）。
	if not host._active:
		return
	if host._step_index + 1 >= host._steps.size():
		host._finish()
		return
	host.show_step(str((host._steps[host._step_index + 1] as Dictionary).get("id", "")), Rect2())


static func skip(host) -> void:
	## 右上角「跳过」：立即写 tutorial_done 并收起，之后不再出现。
	if not host._active:
		return
	host._finish()


static func sync_now(host) -> void:
	## 截图 / 测试入口：暂停树里手动推进一次（与 _process 同一套逻辑）。
	if host._demo == null:
		return
	if not host._active:
		if host._should_start():
			host._start_from_state()
		return
	host._sync()
	host._tick_progress()
	host.queue_redraw()


static func process(host, delta: float) -> void:
	if host._demo == null:
		return
	if not host._active:
		if host._should_start():
			host._start_from_state()
		return
	host._time += delta
	host._sync()
	host._tick_progress()
	host.queue_redraw()


static func sync(host) -> void:
	## 状态变化时刷新：目标控件矩形、battle 分阶段文案、气泡内容与位置。
	var step: Dictionary = host._step_by_id.get(host._step_id, {})
	if step.is_empty():
		return
	var target_rect: Rect2 = host._explicit_rect
	var copy: Dictionary = step
	var stage_changed := false
	var stage_key := ""
	if host._explicit_rect.size.x <= 0.0:
		if host._step_id == "battle":
			var stage: String = host._battle_stage()
			stage_key = stage
			if stage != host._stage_key:
				host._stage_key = stage
				stage_changed = true
			var stages: Dictionary = (
				step.get("stages", {}) if step.get("stages") is Dictionary else {}
			)
			if stages.has(stage) and stages[stage] is Dictionary:
				copy = host._merged_step(step, stages[stage])
			var named := str(copy.get("target", ""))
			var ctrl: Control = (
				host._resolve_named_target(named) if named != "" else host._battle_stage_ctrl()
			)
			target_rect = host._canvas_rect(ctrl)
		else:
			target_rect = host._resolve_target_rect(step)
	copy = host._localized_copy(step, copy, stage_key)
	var kicker := str(copy.get("kicker", ""))
	var text: String = host._format_copy(str(copy.get("text", "")))
	var hint := str(copy.get("hint", ""))
	var placement := str(copy.get("placement", "above"))
	var bubble_y := float(copy.get("bubble_y", -1.0))
	var changed: bool = (
		stage_changed
		or target_rect != host._target_rect
		or kicker != host._kicker
		or text != host._text
		or hint != host._hint
		or placement != host._placement
		or not is_equal_approx(bubble_y, host._bubble_y)
	)
	if not changed:
		return
	host._target_rect = target_rect
	host._has_target = target_rect.size.x > 0.0 and target_rect.size.y > 0.0
	host._kicker = kicker
	host._text = text
	host._hint = hint
	host._placement = placement
	host._bubble_y = bubble_y
	host._refresh_bubble()


static func battle_stage(host) -> String:
	var phase := int(host._demo._run.snapshot().get("phase", -1))
	if phase == RunLoop.Phase.SHOP or phase == RunLoop.Phase.LINEUP:
		if not host._demo._run.shop_event_resolved():
			return "event_pending"
		return "shop_go"
	return "battle"


static func battle_stage_ctrl(host) -> Control:
	var phase := int(host._demo._run.snapshot().get("phase", -1))
	if phase == RunLoop.Phase.SHOP or phase == RunLoop.Phase.LINEUP:
		if not host._demo._run.shop_event_resolved():
			return host._demo._event_card as Control
		return host._demo._btn_shop_cta as Control
	return host._demo._hud_bar as Control
