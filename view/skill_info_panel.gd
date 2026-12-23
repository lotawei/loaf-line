class_name SkillInfoPanel
extends Control

## 角色技能说明浮层：只读模态层，木框暖垫，不挡我方棋盘/备战席/底部主操作按钮。
## 打开时全屏遮罩拦住底层所有点击；点遮罩或「关闭」关掉，点面板内部不关。
## 卡片构建 / 绘制 / 样式块已拆到 view/skill_info_panel_view.gd（SkillInfoPanelView），
## 宿主保留同名薄委托与常量别名，调用路径不变。

signal buy_pressed
signal closed

const COL_BORDER := SkillInfoPanelView.COL_BORDER
const COL_DMG := SkillInfoPanelView.COL_DMG
const COL_HEAL := SkillInfoPanelView.COL_HEAL
const COL_STATUS := SkillInfoPanelView.COL_STATUS
const COL_STAR3_BG := SkillInfoPanelView.COL_STAR3_BG

## 面板落位：战斗浮在上半部；商店的棋盘已放大到 230~1036，面板落在棋盘上半区
## （商店隐藏敌阵，只盖空草垫）——不挡我方棋子格、货架 / 备战席 / 底部按钮。
const DOCK_UPPER := "upper"
const DOCK_SHOP := "shop"
const UPPER_TOP := 168.0
const UPPER_HEIGHT := 520.0
const SHOP_TOP := 150.0
const SHOP_BOTTOM := 536.0
## 遮罩压暗：让焦点落在只读说明上，同时明示底层不可点
const MASK_COLOR := Color(0.10, 0.07, 0.05, 0.38)

var _mask: ColorRect
var _card: PanelContainer
var _scroll: ScrollContainer
var _body: VBoxContainer
var _title: Label
var _buy_btn: Button
var _close_btn: Button
var _foot_hint: Label
var _open: bool = false
var _mode: String = ""  ## shop / select / readonly
var _portrait: TextureRect
var _dock: String = DOCK_UPPER


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build()


func is_open() -> bool:
	return _open


func get_card() -> Control:
	return _card


func get_mask() -> Control:
	return _mask


func get_title_text() -> String:
	return _title.text if _title != null else ""


func has_buy_button() -> bool:
	return _buy_btn != null and _buy_btn.visible


func set_dock(dock: String) -> void:
	_dock = dock
	_apply_dock()


func get_dock() -> String:
	return _dock


func _apply_dock() -> void:
	if _card == null:
		return
	if _dock == DOCK_SHOP:
		_card.offset_top = SHOP_TOP
		_card.offset_bottom = SHOP_BOTTOM
		_scroll.custom_minimum_size = Vector2(0, 0)
	else:
		_card.offset_top = UPPER_TOP
		_card.offset_bottom = UPPER_TOP + UPPER_HEIGHT
		_scroll.custom_minimum_size = Vector2(0, 360)


func show_model(model: Dictionary, mode: String, portrait: Texture2D = null) -> void:
	_mode = mode
	_open = true
	visible = true
	_mask.visible = true
	_paint(model, portrait)
	_buy_btn.visible = mode == "shop" and model.has("price") and str(model.get("unit_id", "")) != ""
	if _buy_btn.visible:
		_buy_btn.text = I18n.t("skill_info.buy", {"price": int(model.get("price", 1))})
	_foot_hint.text = _hint_for(mode)
	## 提到最前，盖住棋盘上沿，但不盖底栏（靠位置）
	move_to_front()


func close_panel() -> void:
	if not _open:
		return
	_open = false
	visible = false
	if _mask != null:
		_mask.visible = false
	_mode = ""
	closed.emit()


func _hint_for(mode: String) -> String:
	return SkillInfoPanelView.hint_for(mode)


func _build() -> void:
	SkillInfoPanelView.build(self)


func _paint(model: Dictionary, portrait: Texture2D) -> void:
	SkillInfoPanelView.paint(self, model, portrait)


func _habit_progress_label(hd: Dictionary) -> Label:
	return SkillInfoPanelView.habit_progress_label(hd)


func _add_cost_label(cost: String) -> void:
	SkillInfoPanelView.add_cost_label(self, cost)


func _rich_skill_body(text: String) -> RichTextLabel:
	return SkillInfoPanelView.rich_skill_body(text)


func _color_current_damage(text: String) -> String:
	return SkillInfoPanelView.color_current_damage(text)


func _add_chip(parent: Control, text: String, fill: Color) -> void:
	SkillInfoPanelView.add_chip(parent, text, fill)


func _frame_style() -> StyleBox:
	return SkillInfoPanelView.frame_style()


func _on_mask_input(event: InputEvent) -> void:
	## 遮罩只认「按下」：长按抬手落在遮罩上（长按触发时面板才打开）不会误关面板。
	if not _open:
		return
	var pressed_on_mask := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed_on_mask = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		pressed_on_mask = (event as InputEventScreenTouch).pressed
	if not pressed_on_mask:
		return
	_mask.accept_event()
	close_panel()
