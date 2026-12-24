class_name StallScreen
extends RefCounted

## 摊位页组件（`stall` 路由页复用；队列 `stall-page`，规格 docs/design/stall/README.md §4）：
## Header（杂货摊 56 粗 + 副标 + 余额胶囊读取真实 meta.coins 千分位）+ 摊主（复用 BossLady 小尺寸 + 气泡 + 名牌）
## + 货架 StallShelf（2 列称号卡：程序化深色胶囊预览 / name / desc / 价格·已拥有·佩戴中角标，选中态橙纸底 + 橙投影 + 左侧橙标）
## + 唯一主 CTA BtnStallAction（购买·N 金 / 还差 N 金 禁用 / 佩戴 / 佩戴中 禁用）+ 底部 HomeTabBar（store active）。
## 规则只在 stall-store（core/stall_offers.gd / GameSave.stall_*）：view 只读 meta 展示并调用存档 API，不写规则。
## 文案全部走 i18n（stall.* 静态文案 + content_text 的 stall 商品 name/desc）。

const TITLE_POS := StallScreenBuild.TITLE_POS
const HEADER_SIZE := StallScreenBuild.HEADER_SIZE
const TITLE_SIZE := StallScreenBuild.TITLE_SIZE
const SUBTITLE_SIZE := StallScreenBuild.SUBTITLE_SIZE
const BALANCE_POS := StallScreenBuild.BALANCE_POS
const BALANCE_SIZE := StallScreenBuild.BALANCE_SIZE
const KEEPER_POS := StallScreenBuild.KEEPER_POS
const KEEPER_SIZE := StallScreenBuild.KEEPER_SIZE
const KEEPER_PLATE_POS := StallScreenBuild.KEEPER_PLATE_POS
const KEEPER_PLATE_SIZE := StallScreenBuild.KEEPER_PLATE_SIZE
const BUBBLE_POS := StallScreenBuild.BUBBLE_POS
const BUBBLE_SIZE := StallScreenBuild.BUBBLE_SIZE
const SHELF_POS := StallScreenBuild.SHELF_POS
const SHELF_SIZE := StallScreenParts.SHELF_SIZE
const CARD_SIZE := StallScreenParts.CARD_SIZE
const CARD_GAP := StallScreenParts.CARD_GAP
const CARD_COLS := StallScreenParts.CARD_COLS
const CARD_PAD := StallScreenParts.CARD_PAD
const CARD_RADIUS := StallScreenParts.CARD_RADIUS
const CTA_POS := StallScreenParts.CTA_POS
const CTA_SIZE := StallScreenParts.CTA_SIZE
const TOAST_POS := StallScreenBuild.TOAST_POS
const TOAST_SIZE := StallScreenBuild.TOAST_SIZE
const TOAST_HOLD_S := StallScreenBuild.TOAST_HOLD_S
const TOAST_FADE_S := StallScreenBuild.TOAST_FADE_S
const CARD_SELECTED_FILL := StallScreenParts.CARD_SELECTED_FILL

var _root: Control
var _canvas: LogicalCanvas
var _content: Control
var _hooks: Dictionary = {}
var _meta: Dictionary = {}
var _selected_id: String = ""
var _shelf: Control
var _cards: Dictionary = {}
var _balance_value: Label
var _cta_container: Control
var _cta_gradient: UiGradientRect
var _cta_button: Button
var _toast: Label
var _toast_timer: Timer
var _bubble_anim: UiMotionAnimator


func build(parent: Control, hooks: Dictionary = {}) -> Control:
	_hooks = hooks
	_meta = _initial_meta(hooks)
	_root = Control.new()
	_root.name = "StallScreen"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	parent.add_child(_root)

	_root.add_child(UiArt.make_background())
	## 首页同款暖纸洗色：让墨字 / 纸卡在森林底上可读。
	var scrim := ColorRect.new()
	scrim.name = "StallScrim"
	scrim.color = Color(UiArt.COL_PAPER, 0.68)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(scrim)

	_canvas = LogicalCanvas.new()
	_canvas.name = "StallCanvas"
	_root.add_child(_canvas)
	_canvas.set_safe_insets(DisplayLayout.current_insets())
	var vp := _root.get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_insets):
		vp.size_changed.connect(_apply_safe_insets)

	_content = Control.new()
	_content.name = "StallContent"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(_content)

	_build_header()
	_build_keeper()
	_build_bubble()
	_build_shelf()
	_build_cta()
	_build_toast()
	_build_tab_bar()
	_populate_shelf(StallOffers.offers())
	refresh()
	return _root


func apply_safe_insets(insets: Dictionary) -> void:
	if _canvas == null:
		return
	_canvas.set_safe_insets(insets)


func _apply_safe_insets() -> void:
	apply_safe_insets(DisplayLayout.current_insets())


func selected_offer_id() -> String:
	return _selected_id


## CTA 四态（纯函数，便于单测）：无此商品 → ""；已佩戴/已拥有→equipped/equip；未拥有 → buy/missing。
static func cta_state(meta: Dictionary, offer_id: String) -> String:
	if StallOffers.find(offer_id).is_empty():
		return ""
	if StallOffers.is_owned(meta, offer_id):
		return "equipped" if StallOffers.equipped_id(meta) == offer_id else "equip"
	return "buy" if StallOffers.can_afford(meta, offer_id) else "missing"


## 余额显示文本（纯函数）：真实 meta.coins 千分位（1260 → 1,260），负数按 0。
static func balance_text(meta: Dictionary) -> String:
	return HomeValueRoller.format_count(maxi(_as_int(meta.get("coins", 0)), 0))


static func _as_int(value: Variant) -> int:
	match typeof(value):
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return int(value)
		TYPE_STRING:
			return int(str(value)) if str(value).is_valid_int() else 0
	return 0


static func _flat(
	fill: Color,
	radius: int,
	shadow_color: Color = Color(0, 0, 0, 0),
	shadow_size: int = 0,
	shadow_offset: Vector2 = Vector2.ZERO
) -> StyleBoxFlat:
	return StallScreenParts.flat(fill, radius, shadow_color, shadow_size, shadow_offset)


static func _transparent_style(radius: int) -> StyleBoxFlat:
	return StallScreenParts.transparent_style(radius)


static func _text_width(text: String, font_size: int, bold: bool) -> float:
	return StallScreenParts.text_width(text, font_size, bold)


func _initial_meta(hooks: Dictionary) -> Dictionary:
	return StallScreenBuild.initial_meta(hooks)


func _build_header() -> void:
	StallScreenBuild.build_header(self)


func _build_keeper() -> void:
	StallScreenBuild.build_keeper(self)


func _on_keeper_tapped() -> void:
	StallScreenBuild.on_keeper_tapped(self)


func _build_bubble() -> void:
	StallScreenBuild.build_bubble(self)


func _build_shelf() -> void:
	StallScreenBuild.build_shelf(self)


func _build_cta() -> void:
	StallScreenBuild.build_cta(self)


func _build_toast() -> void:
	StallScreenBuild.build_toast(self)


func _build_tab_bar() -> void:
	StallScreenBuild.build_tab_bar(self)


## 重新读 meta 派生内容：余额、货架卡片（角标 / 选中态）、CTA 四态。卡片节点建一次，后续原地刷新。
func refresh() -> void:
	var offers := StallOffers.offers()
	_validate_selection(offers)
	_refresh_balance()
	for raw in offers:
		_refresh_card(raw as Dictionary)
	_refresh_cta(offers)


func _refresh_balance() -> void:
	if _balance_value != null and is_instance_valid(_balance_value):
		_balance_value.text = balance_text(_meta)


func _validate_selection(offers: Array) -> void:
	var ids: Array[String] = []
	for raw in offers:
		ids.append(str((raw as Dictionary).get("id", "")))
	if _selected_id != "" and ids.has(_selected_id):
		return
	_selected_id = ids[0] if not ids.is_empty() else ""


func _populate_shelf(offers: Array) -> void:
	StallScreenParts.populate_shelf(self, offers)


func _make_empty_label() -> Label:
	return StallScreenParts.make_empty_label()


func _build_offer_card(offer: Dictionary, index: int) -> void:
	StallScreenParts.build_offer_card(self, offer, index)


func _refresh_card(offer: Dictionary) -> void:
	StallScreenParts.refresh_card(self, offer)


func _refresh_badge(parts: Dictionary, offer: Dictionary, offer_id: String, inner_w: float) -> void:
	StallScreenParts.refresh_badge(self, parts, offer, offer_id, inner_w)


func _build_card_pill(card: Control, offer: Dictionary, offer_id: String) -> Dictionary:
	return StallScreenParts.build_card_pill(card, offer, offer_id)


func _build_card_name(card: Control, offer: Dictionary, offer_id: String) -> Label:
	return StallScreenParts.build_card_name(card, offer, offer_id)


func _build_card_desc(card: Control, offer: Dictionary, offer_id: String) -> Label:
	return StallScreenParts.build_card_desc(card, offer, offer_id)


func _build_card_badge(card: Control, offer: Dictionary, offer_id: String) -> Dictionary:
	return StallScreenParts.build_card_badge(self, card, offer, offer_id)


func _refresh_cta(offers: Array) -> void:
	if _cta_container == null:
		return
	if offers.is_empty() or _selected_id == "":
		_cta_container.visible = false
		return
	_cta_container.visible = true
	var offer := StallOffers.find(_selected_id)
	var state := cta_state(_meta, _selected_id)
	var enabled := state == "buy" or state == "equip"
	_cta_button.text = _cta_text(state, offer)
	_cta_button.disabled = not enabled
	if enabled:
		_style_cta_enabled()
	else:
		_style_cta_disabled()


func _cta_text(state: String, offer: Dictionary) -> String:
	match state:
		"buy":
			return I18n.t("stall.cta_buy", {"price": int(offer.get("price", 0))})
		"missing":
			return I18n.t("stall.cta_missing", {"gap": StallOffers.gap(_meta, _selected_id)})
		"equip":
			return I18n.t("stall.cta_equip")
		"equipped":
			return I18n.t("stall.cta_equipped")
	return ""


func _style_cta_enabled() -> void:
	_cta_gradient.setup(
		UiArt.COL_ACCENT_LT,
		UiArt.COL_ACCENT,
		36,
		Color(UiArt.COL_ACCENT_DK, 0.33),
		Vector2(0, 10),
		22
	)
	for color_key in [
		"font_color",
		"font_hover_color",
		"font_pressed_color",
		"font_focus_color",
		"font_disabled_color",
	]:
		_cta_button.add_theme_color_override(
			color_key,
			(
				Color(UiArt.COL_PAPER_HI, 0.86)
				if color_key == "font_pressed_color"
				else UiArt.COL_PAPER_HI
			)
		)


func _style_cta_disabled() -> void:
	_cta_gradient.setup(
		UiArt.COL_PAPER_MID,
		UiArt.COL_PAPER_DEEP,
		36,
		Color(UiArt.COL_SHADOW, 0.18),
		Vector2(0, 8),
		16
	)
	var muted := Color(UiArt.COL_WOOD_DK, 0.78)
	for color_key in [
		"font_color",
		"font_hover_color",
		"font_pressed_color",
		"font_focus_color",
		"font_disabled_color",
	]:
		_cta_button.add_theme_color_override(color_key, muted)


func _on_offer_pressed(offer_id: String) -> void:
	if _selected_id == offer_id:
		return
	_selected_id = offer_id
	refresh()


func _on_cta_pressed() -> void:
	if _selected_id == "":
		return
	var offer := StallOffers.find(_selected_id)
	if offer.is_empty():
		return
	_apply_selected_action(offer)


func _apply_selected_action(offer: Dictionary) -> void:
	var state := cta_state(_meta, _selected_id)
	var display_name := StallOffers.text_of(offer, "name")
	var save := GameSave.new()
	if state == "buy":
		if not save.stall_buy(_selected_id):
			_show_toast(I18n.t("stall.insufficient"))
			return
		_after_action(save, I18n.t("stall.buy_success", {"name": display_name}))
	elif state == "equip":
		if not save.stall_equip(_selected_id):
			return
		_after_action(save, I18n.t("stall.equip_success", {"name": display_name}))


func _after_action(save: GameSave, toast_text: String) -> void:
	_meta = save.load_meta()
	refresh()
	_show_toast(toast_text)


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_timer != null and is_instance_valid(_toast_timer) and _toast_timer.is_inside_tree():
		_toast_timer.start()


func _on_toast_timeout() -> void:
	if _toast == null or not is_instance_valid(_toast):
		return
	var tween := _toast.create_tween()
	tween.tween_property(_toast, "modulate:a", 0.0, TOAST_FADE_S)


func _on_back_hook() -> void:
	if _hooks.has("on_back"):
		_hooks["on_back"].call()
