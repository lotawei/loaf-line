class_name LeaderScreen
extends RefCounted

## 带队人选择页 v2（`ux-leader-v2`）：三张纸卡（精灵纸底 + 名字/短句/被动/成长阶段小格）+
## 底部悬浮栏（返回 + 渐变出发 CTA）+ 有断点时的继续入口。
## 静态构建 / 带队人卡 / 样式块在 view/leader_parts.gd（宿主留同名薄委托）。

const LEADER_ORDER := LeaderParts.LEADER_ORDER

var _root: Control
var _canvas: LogicalCanvas
var _content: Control
var _selected: String = ""
var _cards: Dictionary = {}
var _btn_go: Button
var _btn_go_gradient: UiGradientRect
var _btn_continue: Button
var _hooks: Dictionary = {}


func build(parent: Control, hooks: Dictionary) -> Control:
	_hooks = hooks
	_selected = ""
	return LeaderParts.build_chrome(self, parent)


func apply_safe_insets(insets: Dictionary) -> void:
	## 测试 / 旋转分屏变化时重喂安全区：只动画布整体 transform，画布内逻辑坐标不变。
	if _canvas == null:
		return
	_canvas.set_safe_insets(insets)


func _apply_safe_insets() -> void:
	apply_safe_insets(DisplayLayout.current_insets())


func selected_leader_id() -> String:
	return _selected


func _make_card(leader_id: String, def: Dictionary) -> Control:
	return LeaderParts.make_card(self, leader_id, def)


func clear_selection() -> void:
	## 每次进入选择页都从「没选」开始：没选不能出发，也不带上一趟的选择。
	_select("")


func _select(leader_id: String) -> void:
	_selected = leader_id
	_btn_go.disabled = _selected == ""
	if _btn_go_gradient != null:
		_btn_go_gradient.visible = not _btn_go.disabled
	for id in _cards.keys():
		var card: PanelContainer = _cards[id]
		LeaderParts.set_card_selected(card, str(id), str(id) == leader_id)


static func _card_style(selected: bool) -> StyleBox:
	return LeaderParts.card_style(selected)


func _on_go() -> void:
	if _selected == "":
		return
	if _hooks.has("on_depart"):
		_hooks["on_depart"].call(_selected)
