extends GutTest

## view/tutorial_flow.gd（TutorialFlow：起停 / 推进 / 步骤应用块）直测
## + TutorialOverlay 薄委托 / 源码契约。
## 从 view/tutorial_overlay.gd 原样迁出：行为 / 文案 / 状态字段不变，不新增 public 入口。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const FLOW_SCRIPT := preload("res://view/tutorial_flow.gd")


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
	add_child_autofree(fake)
	return fake


func _new_demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = "warm_pad_keeper"
	add_child_autofree(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	return demo


func test_thin_delegates_and_source_contract() -> void:
	var overlay := TutorialOverlay.new()
	for name_kept in [
		"_should_start",
		"_start_from_state",
		"_resolve_start_step",
		"_tick_progress",
		"_finish",
		"_apply_step",
	]:
		assert_true(overlay.has_method(name_kept), "TutorialOverlay.%s 保留薄委托" % name_kept)
	overlay.free()
	for method_name in [
		"should_start",
		"start_from_state",
		"resolve_start_step",
		"tick_progress",
		"finish",
		"apply_step",
	]:
		assert_true(_has_method(FLOW_SCRIPT, method_name), "TutorialFlow.%s 迁出实现" % method_name)
	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/tutorial_overlay.gd")
	)
	assert_ne(src, "", "读到 view/tutorial_overlay.gd 源码")
	assert_true(
		src.split("\n").size() <= 220, "tutorial_overlay.gd 应 ≤220 行（现 %d）" % src.split("\n").size()
	)
	for gone in [
		"if _active or _demo == null or _demo._run == null",
		"_done_cached = GameSave.new().tutorial_done()",
		"GameSave.new().mark_tutorial_done()",
		'_bubble_y = float(copy.get("bubble_y", -1.0))',
		"_target_rect = _explicit_rect",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 tutorial_overlay.gd：%s" % gone)
	for delegate in [
		"TutorialFlow.should_start(self)",
		"TutorialFlow.start_from_state(self)",
		"TutorialFlow.resolve_start_step(self)",
		"TutorialFlow.tick_progress(self)",
		"TutorialFlow.finish(self)",
		"TutorialFlow.apply_step(self, step)",
	]:
		assert_true(src.contains(delegate), "tutorial_overlay.gd 应委托：%s" % delegate)
	var flow_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/tutorial_flow.gd")
	)
	assert_ne(flow_src, "", "读到 view/tutorial_flow.gd 源码")
	assert_false(flow_src.contains("TutorialOverlay."), "tutorial_flow.gd 不反向引用 TutorialOverlay")


func test_should_start_gates_and_done_cache() -> void:
	var overlay: TutorialOverlay = await _new_overlay()
	var fake := _new_fake()
	overlay._demo = fake
	assert_true(overlay._should_start(), "SHOP / R1 / 有带队人 / 未完成 → 可开始")
	assert_true(overlay._done_checked, "首次检查置 _done_checked")
	assert_false(overlay._done_cached, "_done_cached 记录未完成")
	## 缓存：写盘后已检查过就不再重读（_done_cached 仍为 false → 仍 true）
	GameSave.new().mark_tutorial_done()
	assert_true(overlay._should_start(), "已检查过不重复读盘，沿用缓存")
	overlay._done_checked = false
	assert_false(overlay._should_start(), "重新检查后读到已完成 → false")
	assert_true(overlay._done_cached, "缓存刷新为已完成")

	## 四类守门（先重置缓存为未完成，逐条打开）
	overlay._done_checked = true
	overlay._done_cached = false
	overlay._active = true
	assert_false(overlay._should_start(), "已激活不再开始")
	overlay._active = false
	overlay.visible = false
	assert_false(overlay._should_start(), "不在可见树 → false")
	overlay.visible = true
	overlay._demo = null
	assert_false(overlay._should_start(), "无 demo → false")
	overlay._demo = fake
	fake._run = null
	assert_false(overlay._should_start(), "无 run → false")
	fake._run = FakeRun.new()
	fake._run.snap["leader_id"] = ""
	assert_false(overlay._should_start(), "无带队人 → false")
	fake._run.snap["leader_id"] = "warm_pad_keeper"
	fake._run.snap["round_index"] = 2
	assert_false(overlay._should_start(), "不是第 1 回合 → false")
	fake._run.snap["round_index"] = 1
	fake._run.snap["phase"] = RunLoop.Phase.SETTLE
	assert_false(overlay._should_start(), "SETTLE 相位 → false")
	for phase in [RunLoop.Phase.SHOP, RunLoop.Phase.LINEUP, RunLoop.Phase.BATTLE]:
		fake._run.snap["phase"] = phase
		assert_true(overlay._should_start(), "phase=%d 可开始" % phase)


func test_resolve_start_step_branches() -> void:
	var overlay: TutorialOverlay = await _new_overlay()
	var fake := _new_fake()
	overlay._demo = fake
	fake._run.snap["phase"] = RunLoop.Phase.BATTLE
	assert_eq(overlay._resolve_start_step(), "explain", "BATTLE 相位 → explain")

	fake._run.snap["phase"] = RunLoop.Phase.SHOP
	fake._run.field[2] = "otter_towel"
	assert_eq(overlay._resolve_start_step(), "battle", "场上有棋 → battle")
	fake._run.field.clear()

	fake._run.snap["phase"] = RunLoop.Phase.LINEUP
	assert_eq(overlay._resolve_start_step(), "deploy", "LINEUP 相位 → deploy")
	fake._run.snap["phase"] = RunLoop.Phase.SHOP
	fake._run.offers = [{"sold": true}]
	assert_eq(overlay._resolve_start_step(), "deploy", "已售货架卡 → deploy")
	fake._run.offers = []
	assert_eq(overlay._resolve_start_step(), "buy", "普通开局 → buy")

	## 缺步表兜底：无 buy 用首步；无 explain/battle/deploy 用末步
	overlay._steps = [{"id": "only"}]
	overlay._step_by_id = {"only": {"id": "only"}}
	assert_eq(overlay._resolve_start_step(), "only", "无 buy → 首步 id")
	overlay._steps = []
	overlay._step_by_id = {}
	assert_eq(overlay._resolve_start_step(), "", "空步表 → 空串")

	overlay._steps = [{"id": "buy"}, {"id": "deploy"}, {"id": "battle"}]
	overlay._step_by_id = {
		"buy": {"id": "buy"}, "deploy": {"id": "deploy"}, "battle": {"id": "battle"}
	}
	fake._run.snap["phase"] = RunLoop.Phase.BATTLE
	assert_eq(overlay._resolve_start_step(), "battle", "无 explain → 末步")
	overlay._step_by_id.erase("battle")
	overlay._steps = [{"id": "buy"}, {"id": "deploy"}]
	fake._run.field[0] = "otter_towel"
	assert_eq(overlay._resolve_start_step(), "deploy", "无 battle → 末步")
	overlay._step_by_id.erase("deploy")
	overlay._steps = [{"id": "buy"}]
	fake._run.field.clear()
	fake._run.offers = [{"sold": true}]
	fake._run.snap["phase"] = RunLoop.Phase.SHOP
	assert_eq(overlay._resolve_start_step(), "buy", "无 deploy 回 buy")


func test_tick_progress_advances_by_step_and_finish_writes_meta() -> void:
	var overlay: TutorialOverlay = await _new_overlay()
	var fake := _new_fake()
	overlay._demo = fake
	overlay.show_step("buy")
	assert_true(overlay._active, "show_step 后激活")
	assert_eq(overlay._step_id, "buy")
	assert_eq(overlay._step_index, 0)

	overlay._tick_progress()
	assert_eq(overlay._step_id, "buy", "未买 → 不动")
	fake._run.offers = [{"sold": true}]
	overlay._tick_progress()
	assert_eq(overlay._step_id, "deploy", "已售 → buy 推进到 deploy")
	fake._run.offers = []

	overlay._tick_progress()
	assert_eq(overlay._step_id, "deploy", "场上无棋 → 不动")
	fake._run.field[0] = "otter_towel"
	overlay._tick_progress()
	assert_eq(overlay._step_id, "battle", "场上有棋 → deploy 推进到 battle")

	fake._run.snap["phase"] = RunLoop.Phase.SHOP
	overlay._tick_progress()
	assert_eq(overlay._step_id, "battle", "SHOP 相位 → 不动")
	for phase in [
		RunLoop.Phase.BATTLE,
		RunLoop.Phase.SETTLE,
		RunLoop.Phase.RUN_CLEAR,
		RunLoop.Phase.RUN_OVER,
	]:
		overlay.show_step("battle")
		fake._run.snap["phase"] = phase
		overlay._tick_progress()
		assert_eq(overlay._step_id, "explain", "phase=%d → battle 推进到 explain" % phase)

	overlay._tick_progress()
	assert_eq(overlay._step_id, "explain", "explain 步不自动推进")
	assert_true(overlay._catcher.visible, "explain 步显示点击捕获层")

	overlay.advance()
	finish_checks(overlay, "advance 末步")

	## skip 也走 finish（换一份空存档，确保写盘可观测）
	SaveStore.set_shared(MemorySaveStore.new())
	overlay._done_checked = false
	overlay.show_step("buy")
	assert_true(overlay._active, "再次显示 buy 步")
	overlay.skip()
	finish_checks(overlay, "skip")


func finish_checks(overlay: TutorialOverlay, label: String) -> void:
	assert_true(GameSave.new().tutorial_done(), "%s：写 meta.tutorial_done" % label)
	assert_false(overlay._active, "%s：收起" % label)
	assert_eq(overlay._step_id, "", "%s：清 _step_id" % label)
	assert_eq(overlay._step_index, -1, "%s：清 _step_index" % label)
	assert_eq(overlay._stage_key, "", "%s：清 _stage_key" % label)
	assert_false(overlay._has_target, "%s：清 _has_target" % label)
	assert_eq(overlay._target_rect, Rect2(), "%s：清 _target_rect" % label)
	assert_eq(overlay._explicit_rect, Rect2(), "%s：清 _explicit_rect" % label)
	assert_eq(overlay._time, 0.0, "%s：清 _time" % label)
	assert_true(overlay._done_checked and overlay._done_cached, "%s：缓存已完成" % label)
	assert_false(overlay._bubble.visible, "%s：气泡隐藏" % label)
	assert_false(overlay._skip_btn.visible, "%s：跳过钮隐藏" % label)
	assert_false(overlay._catcher.visible, "%s：捕获层隐藏" % label)


func test_apply_step_three_paths_and_copy_fields() -> void:
	var demo := await _new_demo()
	var overlay: TutorialOverlay = demo._tutorial
	assert_not_null(overlay, "引导实例已建")
	overlay.set_process(false)

	## 1) 显式矩形优先
	overlay._explicit_rect = Rect2(12.0, 34.0, 56.0, 78.0)
	var buy_step: Dictionary = overlay._step_by_id["buy"]
	overlay._apply_step(buy_step)
	assert_eq(overlay._target_rect, Rect2(12.0, 34.0, 56.0, 78.0), "显式矩形直接落 _target_rect")
	assert_true(overlay._has_target, "显式矩形非空 → _has_target")
	assert_eq(overlay._kicker, str(buy_step.get("kicker", "")), "kicker 落值")
	assert_eq(overlay._text, overlay._format_copy(str(buy_step.get("text", ""))), "text 落值")
	assert_eq(overlay._hint, str(buy_step.get("hint", "")), "hint 落值")
	assert_eq(overlay._placement, str(buy_step.get("placement", "above")), "placement 落值")
	assert_eq(overlay._bubble_y, float(buy_step.get("bubble_y", -1.0)), "bubble_y 落值")
	assert_eq(overlay._text_label.text, overlay._text, "气泡文案已刷新")

	## 2) 普通目标：按步骤解析目标矩形
	overlay._explicit_rect = Rect2()
	overlay._apply_step(buy_step)
	var expected_rect: Rect2 = overlay._canvas_rect(overlay._first_offer_button())
	assert_eq(overlay._target_rect, expected_rect, "普通步骤走 _resolve_target_rect")
	assert_true(expected_rect.size.x > 0.0, "货架首卡矩形非空")

	## 3) battle 分阶段：按当前 stage 合并子文案
	var battle_step: Dictionary = overlay._step_by_id["battle"]
	overlay._apply_step(battle_step)
	var stage: String = overlay._battle_stage()
	var stages: Dictionary = battle_step.get("stages", {})
	var merged: Dictionary = overlay._merged_step(battle_step, stages[stage])
	var expected_text := str(overlay._localized_copy(battle_step, merged, stage).get("text", ""))
	assert_eq(overlay._stage_key, stage, "battle 步记录 _stage_key")
	assert_eq(stage, "event_pending", "开局事件未处理 → event_pending")
	assert_eq(overlay._text, expected_text, "battle 子舞台文案落值")

	## 处理事件后重启新一轮（或直接改 stage）走 shop_go 分支
	demo._run.skip_shop_event()
	overlay._apply_step(battle_step)
	assert_eq(overlay._stage_key, "shop_go", "事件已处理 → shop_go")
	var merged_go: Dictionary = overlay._merged_step(battle_step, stages["shop_go"])
	assert_eq(
		overlay._text,
		str(overlay._localized_copy(battle_step, merged_go, "shop_go").get("text", "")),
		"shop_go 子舞台文案落值"
	)


func test_start_from_state_shows_resolved_step() -> void:
	var overlay: TutorialOverlay = await _new_overlay()
	var fake := _new_fake()
	overlay._demo = fake
	fake._run.snap["phase"] = RunLoop.Phase.BATTLE
	overlay._start_from_state()
	assert_true(overlay._active, "_start_from_state 激活引导")
	assert_eq(overlay._step_id, "explain", "按 BATTLE 相位直接落到 explain")
	assert_eq(overlay._step_index, 3, "索引对应 explain")

	overlay._steps = []
	overlay._step_by_id = {}
	overlay._active = false
	overlay._start_from_state()
	assert_false(overlay._active, "无步表时不启动")
