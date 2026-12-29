class_name StageSelectScreen
extends RefCounted

## 选关页组件（主流程内嵌 + stage_select 路由页复用）：
## 关卡卡按 StageService 索引顺序渲染（名字 / 站序 / 回合数 / 心数 / 事件数 / 首回合敌将立绘）；
## 未解锁卡不可选并显示解锁条件（通关上一关），已解锁卡点选后「出发」回调 on_depart(stage_id)。
## 只读关卡数据与传入的 meta，不直接读写存档（app_shell / 路由页传 meta 进 refresh）。
## 静态构建 / 关卡卡 / 文案与样式块已迁到 view/stage_select_parts.gd（宿主留同名薄委托）。

var _root: Control
var _canvas: LogicalCanvas
var _content: Control
var _list: VBoxContainer
var _selected: String = ""
## 预选关卡（结算卡「下一关」带路由参数进来）：refresh 重建卡片后自动重新选中；
## 锁定 / 未知时丢预选；用户点卡 (_select) 或 clear_selection 会清掉。
var _preselect: String = ""
var _cards: Dictionary = {}
var _locked: Dictionary = {}
var _btn_go: Button
var _hooks: Dictionary = {}


func build(parent: Control, hooks: Dictionary) -> Control:
	_hooks = hooks
	_selected = ""
	return StageSelectParts.build_chrome(self, parent)


func refresh(meta: Dictionary) -> void:
	## 按存档 meta 重画关卡卡：默认关必解锁，其余看 meta.unlocked_stages。
	## 重建后按 _preselect 重新选中（切语言 / 二次 refresh 保留预选；锁定则丢）。
	var keep_preselect := _preselect
	_clear_selection()
	_preselect = keep_preselect
	_cards.clear()
	_locked.clear()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var metas: Array = StageService.all_stage_meta(meta)
	for i in metas.size():
		var entry: Dictionary = metas[i]
		_list.add_child(_make_card(entry, metas, i))
	_apply_preselect()


func select_stage(stage_id: String) -> bool:
	## 预选已解锁关卡（结算卡「下一关」入口带路由参数进来）：选中并点亮出发 CTA；
	## 锁定 / 未知 / 空串返回 false 且不改当前选中（no-op）。
	if stage_id == "" or bool(_locked.get(stage_id, true)):
		return false
	_select(stage_id)
	_preselect = stage_id
	return true


func apply_safe_insets(insets: Dictionary) -> void:
	if _canvas == null:
		return
	_canvas.set_safe_insets(insets)


func clear_selection() -> void:
	_clear_selection()


func selected_stage_id() -> String:
	return _selected


func is_stage_locked(stage_id: String) -> bool:
	return bool(_locked.get(stage_id, true))


func _emit_hook(hook_name: String) -> void:
	if _hooks.has(hook_name):
		_hooks[hook_name].call()


func _apply_safe_insets() -> void:
	apply_safe_insets(DisplayLayout.current_insets())


func _clear_selection() -> void:
	_selected = ""
	_preselect = ""
	if _btn_go != null:
		_btn_go.disabled = true
	for id in _cards.keys():
		var card: PanelContainer = _cards[id]
		card.add_theme_stylebox_override("panel", _card_style(str(id), false))


func _make_card(entry: Dictionary, metas: Array, index: int) -> Control:
	return StageSelectParts.make_card(self, entry, metas, index)


func _apply_preselect() -> void:
	## refresh（含切语言重建）后把预选关卡重新选中；预选关卡在 meta 里已锁则丢预选。
	if _preselect == "":
		return
	if bool(_locked.get(_preselect, true)):
		_preselect = ""
		return
	select_stage(_preselect)


func _select(stage_id: String) -> void:
	if bool(_locked.get(stage_id, true)):
		return
	_preselect = ""
	_selected = stage_id
	_btn_go.disabled = false
	for id in _cards.keys():
		var card: PanelContainer = _cards[id]
		card.add_theme_stylebox_override("panel", _card_style(str(id), str(id) == stage_id))


func _on_go() -> void:
	if _selected == "" or bool(_locked.get(_selected, true)):
		return
	if _hooks.has("on_depart"):
		_hooks["on_depart"].call(_selected)


static func _card_style(_stage_id: String, selected: bool, locked: bool = false) -> StyleBox:
	return StageSelectParts.card_style(_stage_id, selected, locked)


static func _stage_summary(stage_id: String, order: int) -> String:
	return StageSelectParts.stage_summary(stage_id, order)


static func _stage_name(stage_id: String, raw: String) -> String:
	return StageSelectParts.stage_name(stage_id, raw)


static func _lock_hint(entry: Dictionary, metas: Array, index: int) -> String:
	return StageSelectParts.lock_hint(entry, metas, index)


static func _emblem_unit_id(stage_id: String) -> String:
	return StageSelectParts.emblem_unit_id(stage_id)
