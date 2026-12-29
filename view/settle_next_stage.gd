class_name SettleNextStage
extends RefCounted

## 结算卡「下一关」入口：通关 stage_1 后一键去下一关（带路由参数进选关页并预选）。
## - 只读展示 + 路由：不改 sim 规则 / run 快照 / 存档字段 / RNG / 平衡。
## - visible 四条件：phase == RUN_CLEAR、daily_date 为空（每日挑战不给下一关入口）、
##   StageService.next_stage_id(stage_id) 非空（线性链末尾 / 困难分支后无下一关）、
##   StageService.is_unlocked(next_id, meta)（meta 取 opts.meta，否则读存档 load_meta()）。
## - 文案：I18n.t("settle.next_stage", {"name": 关卡名})，关卡名走
##   I18n.content_text("stages", id, "name", raw)（与选关页 stage_name 同源）。
## - 点击由 run_demo_modals.gd 的 on_next_stage_pressed 走
##   GameRouter.to_scene(ROUTE_STAGE_SELECT, {"stage_id": next_id})（层级页压历史栈）。

const ROW_NAME := "SettleNextStageRow"
const BTN_NAME := "SettleNextStageBtn"
const BTN_SIZE := Vector2(260, 52)


static func build(settle_panel: VBoxContainer, callbacks: Dictionary = {}) -> Control:
	if settle_panel.get_node_or_null(ROW_NAME) != null:
		return settle_panel.get_node_or_null(ROW_NAME) as Control
	var row := CenterContainer.new()
	row.name = ROW_NAME
	row.visible = false
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var btn := Button.new()
	btn.name = BTN_NAME
	btn.visible = false
	btn.custom_minimum_size = BTN_SIZE
	UiArt.set_button_icon(btn, "go")
	UiArt.style_button(btn, "paper")
	var cb: Variant = callbacks.get("on_next_stage", null)
	if cb is Callable and (cb as Callable).is_valid():
		btn.pressed.connect(cb)
	row.add_child(btn)
	settle_panel.add_child(row)
	return row


static func refresh(settle_panel: VBoxContainer, run, opts: Dictionary = {}) -> void:
	## 刷文案 / 显隐；panel 或行不存在时安全早退（失败回退不崩）。
	if settle_panel == null:
		return
	var row := settle_panel.get_node_or_null(ROW_NAME) as Control
	if row == null:
		return
	var info := compute(run, opts)
	var visible := bool(info.get("visible", false))
	var text := str(info.get("text", ""))
	var next_id := str(info.get("next_id", "")) if visible else ""
	var btn := row.find_child(BTN_NAME, true, false) as Button
	if btn != null:
		btn.text = text
		btn.visible = visible
	row.visible = visible
	row.set_meta("next_id", next_id)
	row.set_meta("text", text)


static func compute(run, opts: Dictionary = {}) -> Dictionary:
	## 返回 {visible, next_id, text}；opts: daily_date(String) / meta(Dictionary)。
	var hidden := {"visible": false, "next_id": "", "text": ""}
	if run == null:
		return hidden
	if str(opts.get("daily_date", "")) != "":
		return hidden
	var snap: Dictionary = run.snapshot()
	if int(snap.get("phase", -1)) != RunLoop.Phase.RUN_CLEAR:
		return hidden
	var next_id := StageService.next_stage_id(str(snap.get("stage_id", "")))
	if next_id == "":
		return hidden
	if not StageService.is_unlocked(next_id, _meta_of(opts)):
		return hidden
	return {
		"visible": true,
		"next_id": next_id,
		"text": I18n.t("settle.next_stage", {"name": stage_name(next_id)}),
	}


static func current_next_id(settle_panel: VBoxContainer) -> String:
	## 当前结算卡上记着的下一关 id（隐藏 / 未建 / 无下一关返回空串）。
	if settle_panel == null:
		return ""
	var row := settle_panel.get_node_or_null(ROW_NAME) as Control
	if row == null or not row.visible:
		return ""
	return str(row.get_meta("next_id", ""))


static func stage_name(stage_id: String) -> String:
	var stage: Dictionary = StageService.load_stage(stage_id)
	var raw := str(stage.get("name", stage_id))
	return I18n.content_text("stages", stage_id, "name", raw)


static func _meta_of(opts: Dictionary) -> Dictionary:
	var raw: Variant = opts.get("meta", null)
	if typeof(raw) == TYPE_DICTIONARY:
		return raw as Dictionary
	return GameSave.new().load_meta()
