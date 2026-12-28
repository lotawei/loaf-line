extends GutTest

## view/tutorial_lifecycle.gd（TutorialLifecycle：流程编排 / 帧驱动块）直测
## + TutorialOverlay 薄委托 / 源码契约。
## 从 view/tutorial_overlay.gd 原样迁出：行为 / 文案 / 状态字段不变，不新增 public 入口。

const LIFECYCLE_SCRIPT := preload("res://view/tutorial_lifecycle.gd")


class FakeRun:
	extends RefCounted
	var snap: Dictionary = {"leader_id": "warm_pad_keeper", "round_index": 1, "phase": 0}
	var field: Dictionary = {}
	var offers: Array = []
	var resolved: bool = true

	func snapshot() -> Dictionary:
		return snap

	func field_unit_id(slot: int) -> String:
		return str(field.get(slot, ""))

	func shop_offers() -> Array:
		return offers

	func shop_event_resolved() -> bool:
		return resolved


class FakeDemo:
	extends Node
	var _run: FakeRun
	var _canvas: Control
	var _shop_row: HBoxContainer
	var _shop_sheet: ShopSheet
	var _hud_bar: Control
	var _event_card: Control
	var _btn_shop_cta: Control


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func _has_method(script: Script, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


func _is_static(script: Script, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return int(m.get("flags", 0)) & METHOD_FLAG_STATIC != 0
	return false


func _new_overlay() -> TutorialOverlay:
	var overlay := TutorialOverlay.new()
	overlay._load_data()
	add_child_autofree(overlay)
	overlay.set_process(false)
	await get_tree().process_frame
	return overlay


func _new_fake() -> FakeDemo:
	var fake := FakeDemo.new()
	fake._run = FakeRun.new()
	fake._event_card = Control.new()
	fake._btn_shop_cta = Control.new()
	fake._hud_bar = Control.new()
	fake.add_child(fake._event_card)
	fake.add_child(fake._btn_shop_cta)
	fake.add_child(fake._hud_bar)
	add_child_autofree(fake)
	return fake


func test_thin_delegates_and_source_contract() -> void:
	var overlay := TutorialOverlay.new()
	for name_kept in [
		"show_step",
		"advance",
		"skip",
		"sync_now",
		"_sync",
		"_battle_stage",
		"_battle_stage_ctrl",
		"_process"
	]:
		assert_true(overlay.has_method(name_kept), "TutorialOverlay.%s 保留薄委托" % name_kept)
	overlay.free()
	for method_name in [
		"show_step",
		"advance",
		"skip",
		"sync_now",
		"process",
		"sync",
		"battle_stage",
		"battle_stage_ctrl"
	]:
		assert_true(
			_has_method(LIFECYCLE_SCRIPT, method_name), "TutorialLifecycle.%s 迁出实现" % method_name
		)
		assert_true(
			_is_static(LIFECYCLE_SCRIPT, method_name), "TutorialLifecycle.%s 全 static" % method_name
		)
	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/tutorial_overlay.gd")
	)
	assert_ne(src, "", "读到 view/tutorial_overlay.gd 源码")
	var line_count: int = src.split("\n").size()
	assert_true(line_count <= 220, "tutorial_overlay.gd 应 ≤220 行（现 %d）" % line_count)
	for gone in [
		"if not _step_by_id.has(step_id):",
		"if _step_index + 1 >= _steps.size():",
		"_time += delta",
		"stage_changed",
		"is_equal_approx(bubble_y, _bubble_y)",
		"shop_event_resolved()",
		"var step: Dictionary = _step_by_id.get(_step_id, {})",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 tutorial_overlay.gd：%s" % gone)
	for delegate in [
		"TutorialLifecycle.show_step(self, step_id, target_rect)",
		"TutorialLifecycle.advance(self)",
		"TutorialLifecycle.skip(self)",
		"TutorialLifecycle.sync_now(self)",
		"TutorialLifecycle.process(self, delta)",
		"TutorialLifecycle.sync(self)",
		"TutorialLifecycle.battle_stage(self)",
		"TutorialLifecycle.battle_stage_ctrl(self)",
	]:
		assert_true(src.contains(delegate), "tutorial_overlay.gd 应委托：%s" % delegate)
	var loop_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/tutorial_lifecycle.gd")
	)
	assert_ne(loop_src, "", "读到 view/tutorial_lifecycle.gd 源码")
	assert_true(
		loop_src.split("\n").size() <= 140,
		"tutorial_lifecycle.gd 应 ≤140 行（现 %d）" % loop_src.split("\n").size()
	)
	assert_false(
		loop_src.contains("TutorialOverlay."), "tutorial_lifecycle.gd 不反向引用 TutorialOverlay"
	)
	assert_true(loop_src.contains("host.queue_redraw()"), "helper 保留 queue_redraw")


func test_show_step_sets_state_and_unknown_step_noop() -> void:
	var overlay: TutorialOverlay = await _new_overlay()
	overlay._demo = _new_fake()
	assert_false(overlay.is_active(), "初始未激活")
	overlay.show_step("buy")
	assert_true(overlay.is_active(), "show_step 激活")
	assert_eq(overlay.current_step_id(), "buy")
	assert_eq(overlay._step_index, 0, "buy 索引 0")
	assert_eq(overlay._time, 0.0, "show_step 归零 _time")
	assert_eq(overlay._stage_key, "", "show_step 清 _stage_key")
	assert_true(overlay._bubble.visible, "气泡显示")
	assert_true(overlay._skip_btn.visible, "跳过钮显示")

	overlay._time = 3.0
	overlay.show_step("deploy", Rect2(1.0, 2.0, 3.0, 4.0))
	assert_eq(overlay.current_step_id(), "deploy")
	assert_eq(overlay._step_index, 1)
	assert_eq(overlay._time, 0.0, "再次 show_step 归零 _time")
	assert_eq(overlay._explicit_rect, Rect2(1.0, 2.0, 3.0, 4.0), "显式矩形记录")
	assert_eq(overlay._target_rect, Rect2(1.0, 2.0, 3.0, 4.0), "显式矩形落 _target_rect")

	overlay._time = 1.5
	overlay.show_step("nope", Rect2(9.0, 9.0, 9.0, 9.0))
	assert_eq(overlay.current_step_id(), "deploy", "未知 step 不改 _step_id")
	assert_eq(overlay._step_index, 1, "未知 step 不改 _step_index")
	assert_eq(overlay._time, 1.5, "未知 step 不清 _time")
	assert_eq(overlay._explicit_rect, Rect2(1.0, 2.0, 3.0, 4.0), "未知 step 不改 _explicit_rect")


func test_advance_steps_and_finish_on_last_step() -> void:
	var overlay: TutorialOverlay = await _new_overlay()
	overlay._demo = _new_fake()
	overlay.advance()
	assert_false(overlay.is_active(), "未激活 advance 无操作")

	overlay.show_step("buy")
	overlay.advance()
	assert_eq(overlay.current_step_id(), "deploy", "buy → deploy")
	overlay.advance()
	assert_eq(overlay.current_step_id(), "battle", "deploy → battle")
	overlay.advance()
	assert_eq(overlay.current_step_id(), "explain", "battle → explain")
	assert_false(GameSave.new().tutorial_done(), "最后一步前不写 tutorial_done")
	overlay.advance()
	assert_true(GameSave.new().tutorial_done(), "末步再 advance 写 tutorial_done")
	assert_false(overlay.is_active(), "完成后收起")
	assert_eq(overlay.current_step_id(), "")
	assert_eq(overlay._step_index, -1)
	assert_eq(overlay._stage_key, "")
	assert_eq(overlay._time, 0.0)
	assert_false(overlay._bubble.visible, "气泡隐藏")
	assert_false(overlay._skip_btn.visible, "跳过钮隐藏")

	overlay.advance()
	assert_false(overlay.is_active(), "finish 后再 advance 无操作")


func test_sync_now_starts_and_syncs_active_step() -> void:
	var overlay: TutorialOverlay = await _new_overlay()
	overlay.sync_now()
	assert_false(overlay.is_active(), "无 demo → no-op")
	var fake := _new_fake()
	overlay._demo = fake
	overlay.sync_now()
	assert_true(overlay.is_active(), "未激活且 _should_start → 启动")
	assert_eq(overlay.current_step_id(), "buy", "从 buy 步开始")

	overlay._text = "stale"
	overlay._kicker = "stale"
	overlay.sync_now()
	var buy_step: Dictionary = overlay._step_by_id["buy"]
	assert_eq(overlay._kicker, str(buy_step.get("kicker", "")), "激活后 sync_now 走 _sync")
	assert_ne(overlay._text, "stale", "激活后 sync_now 重算文案")
	assert_eq(overlay.current_step_id(), "buy", "未买时 _tick_progress 不推进")

	fake._run.offers = [{"sold": true}]
	overlay.sync_now()
	assert_eq(overlay.current_step_id(), "deploy", "激活后 sync_now 走 _tick_progress 推进步骤")

	overlay._step_id = "ghost"
	overlay._kicker = "keep"
	overlay.sync_now()
	assert_eq(overlay._kicker, "keep", "_sync 遇空 step 早退")


func test_process_accumulates_time_and_guards() -> void:
	var bare := TutorialOverlay.new()
	bare._process(1.0)
	assert_false(bare.is_active(), "无 demo 的 _process 直接返回")
	assert_eq(bare._time, 0.0)
	bare.free()

	var overlay: TutorialOverlay = await _new_overlay()
	overlay._demo = _new_fake()
	overlay._process(0.5)
	assert_true(overlay.is_active(), "未激活时 _process 按 _should_start 启动")
	assert_eq(overlay.current_step_id(), "buy")
	assert_eq(overlay._time, 0.0, "启动那一帧早退不累加 delta")
	overlay._process(0.25)
	assert_almost_eq(overlay._time, 0.25, 0.0001, "激活后累加 delta")
	overlay._process(0.5)
	assert_almost_eq(overlay._time, 0.75, 0.0001, "逐帧累加")

	overlay.skip()
	assert_false(overlay.is_active())
	overlay._process(0.5)
	assert_false(overlay.is_active(), "完成后 _process 不再启动")
	assert_eq(overlay._time, 0.0, "完成后不动 _time")


func test_battle_stage_and_ctrl_and_helper_direct_calls() -> void:
	var overlay: TutorialOverlay = await _new_overlay()
	var fake := _new_fake()
	overlay._demo = fake

	fake._run.resolved = false
	assert_eq(overlay._battle_stage(), "event_pending", "事件未处理 → event_pending")
	assert_eq(overlay._battle_stage_ctrl(), fake._event_card, "指向事件条")

	fake._run.resolved = true
	assert_eq(overlay._battle_stage(), "shop_go", "事件已处理 → shop_go")
	assert_eq(overlay._battle_stage_ctrl(), fake._btn_shop_cta, "指向主 CTA")

	fake._run.snap["phase"] = RunLoop.Phase.LINEUP
	fake._run.resolved = false
	assert_eq(overlay._battle_stage(), "event_pending", "LINEUP 同 SHOP 分支")
	assert_eq(overlay._battle_stage_ctrl(), fake._event_card)

	fake._run.snap["phase"] = RunLoop.Phase.BATTLE
	assert_eq(overlay._battle_stage(), "battle", "BATTLE → battle")
	assert_eq(overlay._battle_stage_ctrl(), fake._hud_bar, "指向 HUD")

	assert_eq(TutorialLifecycle.battle_stage(overlay), overlay._battle_stage(), "helper 直调同源 stage")
	assert_eq(
		TutorialLifecycle.battle_stage_ctrl(overlay),
		overlay._battle_stage_ctrl(),
		"helper 直调同源 ctrl"
	)
	TutorialLifecycle.show_step(overlay, "buy")
	assert_eq(overlay.current_step_id(), "buy", "helper 直调 show_step 生效")
	overlay._kicker = "stale"
	TutorialLifecycle.sync(overlay)
	assert_eq(
		overlay._kicker, str(overlay._step_by_id["buy"].get("kicker", "")), "helper 直调 sync 生效"
	)
	overlay._time = 1.0
	TutorialLifecycle.process(overlay, 0.5)
	assert_almost_eq(overlay._time, 1.5, 0.0001, "helper 直调 process 累加 delta")
