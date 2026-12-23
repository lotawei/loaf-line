extends GutTest

## view/tutorial_copy_data.gd（TutorialCopyData：数据/文案块）与 view/tutorial_targets.gd
## （TutorialTargets：目标解析块）直测 + TutorialOverlay 薄委托 / 源码契约。
## 从 view/tutorial_overlay.gd 原样迁出：行为/文案/节点名不变，不新增 public 入口。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const COPY_SCRIPT := preload("res://view/tutorial_copy_data.gd")
const TARGETS_SCRIPT := preload("res://view/tutorial_targets.gd")


class FakeRun:
	extends RefCounted
	var wins: int = 3

	func snapshot() -> Dictionary:
		return {"wins_to_clear": wins}


class FakeDemo:
	extends Node
	var _run: FakeRun
	var _shop_row: HBoxContainer
	var _shop_sheet: ShopSheet
	var _canvas: Control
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


func _new_demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = "warm_pad_keeper"
	add_child_autofree(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	return demo


func test_default_data_merged_step_and_index_helpers() -> void:
	var data: Dictionary = TutorialCopyData.default_data()
	assert_eq(float(data.get("dim_alpha", 0.0)), 0.5, "内置兜底 dim_alpha")
	assert_eq(int(data.get("bubble_min_width", 0)), 420, "内置兜底 bubble_min_width")
	var steps: Array = data.get("steps", [])
	assert_eq(steps.size(), 4, "内置 4 步")
	assert_eq(str((steps[0] as Dictionary).get("id", "")), "buy")
	assert_eq(str((steps[3] as Dictionary).get("id", "")), "explain")
	var battle: Dictionary = steps[2]
	var stages: Dictionary = battle.get("stages", {})
	assert_true(stages.has("event_pending") and stages.has("shop_go"), "battle 两个子舞台")

	var merged: Dictionary = TutorialCopyData.merged_step(battle, stages["event_pending"])
	assert_eq(str(merged.get("id", "")), "battle", "合并保留基础字段")
	assert_eq(str(merged.get("text", "")), "先点「跳过」或「接受」处理事件", "覆盖 text")

	var overlay := TutorialOverlay.new()
	assert_eq(overlay._default_data(), data, "_default_data 薄委托同源")
	assert_eq(
		overlay._merged_step(battle, stages["shop_go"]),
		TutorialCopyData.merged_step(battle, stages["shop_go"]),
		"_merged_step 薄委托同源"
	)
	overlay._steps = steps.duplicate()
	overlay._step_by_id = {
		"buy": steps[0], "deploy": steps[1], "battle": steps[2], "explain": steps[3]
	}
	assert_eq(overlay._index_of("battle"), 2, "_index_of 按步骤 id 取索引")
	assert_eq(overlay._index_of("nope"), -1, "缺失步骤 -1")
	assert_eq(overlay._last_step_id(), "explain", "_last_step_id 取末步")
	overlay._steps = []
	assert_eq(overlay._last_step_id(), "", "空步骤表返回空串")
	overlay.free()


func test_load_data_reads_disk_table_and_clamps() -> void:
	var overlay := TutorialOverlay.new()
	overlay._load_data()
	assert_eq(overlay._steps.size(), 4, "读盘 data/ui/tutorial.json 的 4 步")
	assert_eq(overlay._step_by_id.keys().size(), 4, "步骤 id 索引四只")
	for step_id in ["buy", "deploy", "battle", "explain"]:
		assert_true(overlay._step_by_id.has(step_id), "步骤 id 在索引里：%s" % step_id)
	assert_true(overlay._dim_alpha >= 0.0 and overlay._dim_alpha <= 0.9, "dim_alpha 夹取 0~0.9")
	assert_true(overlay._bubble_min_width >= 120.0, "bubble_min_width 下限 120")
	var disk: Dictionary = GameAssets.json(TutorialCopyData.DATA_PATH)
	assert_eq(
		str((overlay._steps[0] as Dictionary).get("id", "")),
		str((disk["steps"][0] as Dictionary).get("id", ""))
	)
	overlay.free()


func test_localized_copy_en_us_and_format_rounds() -> void:
	var overlay := TutorialOverlay.new()
	overlay._load_data()
	assert_true(I18n.set_locale("en_US"), "切到 en_US 文案表")
	var battle_step: Dictionary = overlay._step_by_id["battle"]
	var stages: Dictionary = battle_step.get("stages", {})
	var loc_pending: Dictionary = overlay._localized_copy(
		battle_step, overlay._merged_step(battle_step, stages["event_pending"]), "event_pending"
	)
	assert_eq(
		str(loc_pending.get("text", "")),
		"Tap “Skip” or “Accept” to resolve the event first",
		"battle.event_pending 子舞台英文"
	)
	var loc_explain: Dictionary = overlay._localized_copy(
		overlay._step_by_id["explain"], overlay._step_by_id["explain"], ""
	)
	assert_eq(str(loc_explain.get("kicker", "")), "Step 4 of 4", "kicker 英文")
	assert_eq(str(loc_explain.get("hint", "")), "Tap anywhere to continue", "hint 英文")
	## 缺译条目（自定义 id 不在内容表）原样回退，不丢字段
	var raw_step := {"id": "custom_step", "kicker": "自定义", "text": "原文"}
	assert_eq(overlay._localized_copy(raw_step, raw_step, ""), raw_step, "缺译回退原数据文本")
	## {rounds}：无 demo 回落关卡 rounds.length（stage_1 = 6）
	var formatted: String = overlay._format_copy(str(loc_explain.get("text", "")))
	assert_true(formatted.find("{rounds}") < 0, "{rounds} 已替换：%s" % formatted)
	assert_true(formatted.find("6") >= 0, "默认关卡 6 回合：%s" % formatted)
	assert_eq(overlay._format_copy("没有占位符"), "没有占位符", "无占位符原样返回")
	## 有 run 快照时取 wins_to_clear
	var fake := FakeDemo.new()
	fake._run = FakeRun.new()
	add_child_autofree(fake)
	overlay._demo = fake
	assert_eq(
		overlay._format_copy("撑过 {rounds} 回合"), "撑过 3 回合", "_format_copy 取 run 快照 wins_to_clear"
	)
	overlay._demo = null
	assert_eq(overlay._format_copy("撑过 {rounds} 回合"), "撑过 6 回合", "无 demo 回落关卡 rounds.length")
	overlay.free()


func test_target_resolution_on_real_demo() -> void:
	var demo := await _new_demo()
	var overlay: TutorialOverlay = demo._tutorial
	assert_not_null(overlay, "引导实例已建")
	var first_offer: Control = overlay._first_offer_button()
	assert_true(first_offer is Button, "货架首个可买卡命中 Button")
	assert_true(overlay._resolve_named_target("offer") == first_offer, "命名目标 offer = 首个可买卡")
	var deploy: Control = overlay._deploy_button()
	assert_not_null(deploy, "空场「一键上阵」按钮可见")
	assert_true(overlay._resolve_named_target("auto") == deploy, "命名目标 auto = 一键上阵")
	assert_eq(str((deploy as Button).text), "一键上阵", "命名目标指向的仍是一键上阵")
	assert_true(overlay._resolve_named_target("fight") == demo._btn_shop_cta, "fight → 主 CTA")
	assert_true(overlay._resolve_named_target("go") == demo._btn_shop_cta, "go → 主 CTA")
	assert_true(overlay._resolve_named_target("event") == demo._event_card, "event → 事件条")
	assert_true(overlay._resolve_named_target("hud") == demo._hud_bar, "hud → HUD")
	assert_true(overlay._resolve_named_target("nope") == null, "未知命名目标 null")

	var buy_ctrl: Control = overlay._resolve_target_ctrl(overlay._step_by_id["buy"])
	assert_true(buy_ctrl == first_offer, "buy 步骤解析到货架首卡")
	var deploy_ctrl: Control = overlay._resolve_target_ctrl(overlay._step_by_id["deploy"])
	assert_true(deploy_ctrl == deploy, "deploy 步骤解析到一键上阵")
	var explain_ctrl: Control = overlay._resolve_target_ctrl(overlay._step_by_id["explain"])
	assert_true(explain_ctrl == demo._hud_bar, "explain 步骤解析到 HUD")
	var rect: Rect2 = overlay._resolve_target_rect(overlay._step_by_id["buy"])
	assert_true(rect.size.x > 0.0 and rect.size.y > 0.0, "buy 目标矩形非空")
	assert_eq(rect, overlay._canvas_rect(first_offer), "resolve_target_rect = canvas_rect(ctrl)")
	assert_true(overlay._has_target, "引导第 1 步已挂目标")

	assert_false(overlay._has_field_unit(), "开局场上无棋")
	assert_false(overlay._any_sold_offer(), "开局无已售货架卡")
	demo._on_buy(0)
	assert_true(overlay._any_sold_offer(), "买完出现已售货架卡")
	demo._on_auto_place()
	await get_tree().process_frame
	assert_true(overlay._has_field_unit(), "一键上阵后场上有棋")


func test_target_edges_null_hidden_and_untargeted() -> void:
	var overlay := TutorialOverlay.new()
	add_child_autofree(overlay)
	overlay._demo = null
	assert_eq(overlay._canvas_rect(null), Rect2(), "null ctrl → 空矩形")
	var hidden := Control.new()
	hidden.visible = false
	add_child_autofree(hidden)
	overlay._demo = FakeDemo.new()
	add_child_autofree(overlay._demo)
	assert_eq(overlay._canvas_rect(hidden), Rect2(), "不可见 ctrl → 空矩形")
	assert_eq(overlay._resolve_target_ctrl({"id": "buy"}), null, "无 demo 控件 → null")
	assert_eq(overlay._resolve_target_rect({"id": "buy"}), Rect2(), "不能解析的目标 → 空矩形")


func test_tutorial_overlay_keeps_thin_delegates_and_moved_impls_gone() -> void:
	var overlay := TutorialOverlay.new()
	for name_kept in [
		"_load_data",
		"_default_data",
		"_localized_copy",
		"_format_copy",
		"_index_of",
		"_last_step_id",
		"_merged_step",
		"_resolve_target_rect",
		"_resolve_target_ctrl",
		"_resolve_named_target",
		"_first_offer_button",
		"_deploy_button",
		"_canvas_rect",
		"_has_field_unit",
		"_any_sold_offer",
	]:
		assert_true(overlay.has_method(name_kept), "TutorialOverlay.%s 保留薄委托" % name_kept)
	overlay.free()
	for method_name in [
		"load_data",
		"default_data",
		"localized_copy",
		"format_copy",
		"index_of",
		"last_step_id",
		"merged_step",
	]:
		assert_true(_has_method(COPY_SCRIPT, method_name), "TutorialCopyData.%s 迁出实现" % method_name)
	for method_name in [
		"resolve_target_rect",
		"resolve_target_ctrl",
		"resolve_named_target",
		"first_offer_button",
		"deploy_button",
		"canvas_rect",
		"has_field_unit",
		"any_sold_offer",
	]:
		assert_true(
			_has_method(TARGETS_SCRIPT, method_name), "TutorialTargets.%s 迁出实现" % method_name
		)
	assert_eq(TutorialOverlay.DATA_PATH, TutorialCopyData.DATA_PATH, "DATA_PATH 常量别名同源")
	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/tutorial_overlay.gd")
	)
	assert_ne(src, "", "读到 view/tutorial_overlay.gd 源码")
	assert_true(
		src.split("\n").size() <= 560, "tutorial_overlay.gd 应 ≤560 行（现 %d）" % src.split("\n").size()
	)
	for gone in [
		"第 1 步 / 共 4 步",
		"_steps.append(step)",
		"xf.origin",
		"shop_row.get_children()",
		"load_run_stage"
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 tutorial_overlay.gd：%s" % gone)
	for delegate in [
		"TutorialCopyData.load_data(self)",
		"TutorialCopyData.localized_copy(step, copy, stage_key)",
		"TutorialCopyData.format_copy(self, text)",
		"TutorialTargets.resolve_target_rect(self, step)",
		"TutorialTargets.canvas_rect(self, ctrl)",
		"TutorialTargets.any_sold_offer(self)",
	]:
		assert_true(src.contains(delegate), "tutorial_overlay.gd 应委托：%s" % delegate)
	var copy_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/tutorial_copy_data.gd")
	)
	var targets_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/tutorial_targets.gd")
	)
	assert_false(
		copy_src.contains("TutorialOverlay."), "tutorial_copy_data.gd 不反向引用 TutorialOverlay"
	)
	assert_false(
		targets_src.contains("TutorialOverlay."), "tutorial_targets.gd 不反向引用 TutorialOverlay"
	)
