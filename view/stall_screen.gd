class_name StallScreen
extends RefCounted

## 摊位页组件（`stall` 路由页复用；队列 `stall-page`，规格 docs/design/stall/README.md §4）：
## Header（杂货摊 56 粗 + 副标 + 余额胶囊读取真实 meta.coins 千分位）+ 摊主（复用 BossLady 小尺寸 + 气泡 + 名牌）
## + 货架 StallShelf（2 列称号卡：程序化深色胶囊预览 / name / desc / 价格·已拥有·佩戴中角标，选中态橙纸底 + 橙投影 + 左侧橙标）
## + 唯一主 CTA BtnStallAction（购买·N 金 / 还差 N 金 禁用 / 佩戴 / 佩戴中 禁用）+ 底部 HomeTabBar（store active）。
## 规则只在 stall-store（core/stall_offers.gd / GameSave.stall_*）：view 只读 meta 展示并调用存档 API，不写规则。
## 文案全部走 i18n（stall.* 静态文案 + content_text 的 stall 商品 name/desc）。

const TITLE_POS := Vector2(28, 44)
const HEADER_SIZE := Vector2(664, 100)
const TITLE_SIZE := Vector2(440, 74)
const SUBTITLE_SIZE := Vector2(440, 30)
const BALANCE_POS := Vector2(492, 44)
const BALANCE_SIZE := Vector2(200, 60)
const KEEPER_POS := Vector2(44, 164)
const KEEPER_SIZE := Vector2(176, 258)
const KEEPER_PLATE_POS := Vector2(22, 430)
const KEEPER_PLATE_SIZE := Vector2(220, 36)
const BUBBLE_POS := Vector2(256, 176)
const BUBBLE_SIZE := Vector2(436, 116)
const SHELF_POS := Vector2(28, 500)
const SHELF_SIZE := Vector2(664, 656)
const CARD_SIZE := Vector2(324, 320)
const CARD_GAP := 16.0
const CARD_COLS := 2
const CARD_PAD := 20.0
const CARD_RADIUS := 32
const CTA_POS := Vector2(48, 1180)
const CTA_SIZE := Vector2(624, 112)
const TOAST_POS := Vector2(48, 1300)
const TOAST_SIZE := Vector2(624, 36)
const TOAST_HOLD_S := 1.4
const TOAST_FADE_S := 0.35
const CARD_SELECTED_FILL := Color("FFE3CC")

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
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	if shadow_size > 0 and shadow_color.a > 0.001:
		sb.shadow_color = shadow_color
		sb.shadow_size = shadow_size
		sb.shadow_offset = shadow_offset
	return sb


static func _transparent_style(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	return sb


static func _text_width(text: String, font_size: int, bold: bool) -> float:
	var font: Font = HomeTabBar.bold_font() if bold else HomeTabBar.regular_font()
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _initial_meta(hooks: Dictionary) -> Dictionary:
	var raw: Variant = hooks.get("meta", null)
	if typeof(raw) == TYPE_DICTIONARY:
		return (raw as Dictionary).duplicate(true)
	return GameSave.new().load_meta()


func _build_header() -> void:
	var header := Control.new()
	header.name = "StallHeader"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.position = TITLE_POS
	header.size = HEADER_SIZE
	_content.add_child(header)

	var title := Label.new()
	title.name = "StallTitle"
	title.text = I18n.t("stall.title")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_font_override("font", HomeTabBar.bold_font())
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title.position = Vector2.ZERO
	title.size = TITLE_SIZE
	header.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "StallSubtitle"
	subtitle.text = I18n.t("stall.subtitle")
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	subtitle.position = Vector2(0, 68)
	subtitle.size = SUBTITLE_SIZE
	header.add_child(subtitle)

	var capsule := Panel.new()
	capsule.name = "StallBalance"
	capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capsule.add_theme_stylebox_override(
		"panel",
		_flat(Color(UiArt.COL_PAPER_HI, 0.96), 30, Color(UiArt.COL_SHADOW, 0.14), 12, Vector2(0, 4))
	)
	capsule.position = BALANCE_POS
	capsule.size = BALANCE_SIZE
	_content.add_child(capsule)

	var icon := TextureRect.new()
	icon.name = "StallCoinIcon"
	icon.texture = UiIcons.texture("coin", UiArt.COL_ACCENT)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.position = Vector2(18, 15)
	icon.size = Vector2(30, 30)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capsule.add_child(icon)

	_balance_value = Label.new()
	_balance_value.name = "StallBalanceValue"
	_balance_value.text = balance_text(_meta)
	_balance_value.position = Vector2(58, 8)
	_balance_value.size = Vector2(126, 44)
	_balance_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_balance_value.clip_text = true
	_balance_value.add_theme_font_size_override("font_size", 28)
	_balance_value.add_theme_font_override("font", HomeTabBar.bold_font())
	_balance_value.add_theme_color_override("font_color", UiArt.COL_INK)
	_balance_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capsule.add_child(_balance_value)


func _build_keeper() -> void:
	var boss := BossLady.new()
	boss.name = "StallKeeper"
	boss.custom_minimum_size = KEEPER_SIZE
	boss.position = KEEPER_POS
	boss.size = KEEPER_SIZE
	boss.tapped.connect(_on_keeper_tapped)
	_content.add_child(boss)

	var plate := Panel.new()
	plate.name = "StallKeeperPlate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", _flat(Color(UiArt.COL_INK, 0.85), 18))
	plate.position = KEEPER_PLATE_POS
	plate.size = KEEPER_PLATE_SIZE
	_content.add_child(plate)

	var label := Label.new()
	label.name = "StallKeeperLabel"
	label.text = I18n.t("stall.keeper")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.add_child(label)


func _on_keeper_tapped() -> void:
	if _bubble_anim != null and is_instance_valid(_bubble_anim):
		_bubble_anim.restart()


func _build_bubble() -> void:
	var bubble := Panel.new()
	bubble.name = "StallBubble"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_theme_stylebox_override(
		"panel",
		_flat(Color(UiArt.COL_PAPER_HI, 0.96), 28, Color(UiArt.COL_SHADOW, 0.12), 10, Vector2(0, 4))
	)
	bubble.position = BUBBLE_POS
	bubble.size = BUBBLE_SIZE
	_content.add_child(bubble)

	var label := Label.new()
	label.name = "StallBubbleLabel"
	label.text = I18n.t("stall.bubble")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = Vector2(20, 14)
	label.size = Vector2(396, 88)
	bubble.add_child(label)
	_bubble_anim = UiMotionAnimator.attach_pop(bubble)


func _build_shelf() -> void:
	_shelf = Control.new()
	_shelf.name = "StallShelf"
	_shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shelf.position = SHELF_POS
	_shelf.size = SHELF_SIZE
	_content.add_child(_shelf)


func _build_cta() -> void:
	_cta_container = Control.new()
	_cta_container.name = "StallCta"
	_cta_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cta_container.position = CTA_POS
	_cta_container.size = CTA_SIZE
	_content.add_child(_cta_container)

	_cta_gradient = UiGradientRect.new()
	_cta_gradient.name = "StallCtaGradient"
	_cta_gradient.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cta_container.add_child(_cta_gradient)

	_cta_button = Button.new()
	_cta_button.name = "BtnStallAction"
	_cta_button.focus_mode = Control.FOCUS_NONE
	_cta_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		_cta_button.add_theme_stylebox_override(state, _transparent_style(36))
	_cta_button.add_theme_font_size_override("font_size", 36)
	_cta_button.add_theme_font_override("font", HomeTabBar.bold_font())
	_cta_button.pressed.connect(_on_cta_pressed)
	_cta_container.add_child(_cta_button)


func _build_toast() -> void:
	_toast = Label.new()
	_toast.name = "StallToast"
	_toast.text = ""
	_toast.modulate.a = 0.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_font_override("font", HomeTabBar.bold_font())
	_toast.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.position = TOAST_POS
	_toast.size = TOAST_SIZE
	_content.add_child(_toast)
	_toast_timer = Timer.new()
	_toast_timer.name = "StallToastTimer"
	_toast_timer.one_shot = true
	_toast_timer.wait_time = TOAST_HOLD_S
	_toast_timer.timeout.connect(_on_toast_timeout)
	_content.add_child(_toast_timer)


func _build_tab_bar() -> void:
	var tab_bar := HomeTabBar.new()
	tab_bar.build(
		_content,
		{
			"on_home": func() -> void: _on_back_hook(),
			"on_collection": func() -> void: GameRouter.to_scene(GameRouter.ROUTE_COLLECTION),
			"on_stall": func() -> void: pass,
			"on_profile": func() -> void: GameRouter.to_scene(GameRouter.ROUTE_PROFILE),
		},
		"store"
	)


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
	if offers.is_empty():
		_shelf.add_child(_make_empty_label())
		return
	for i in offers.size():
		_build_offer_card(offers[i] as Dictionary, i)


func _make_empty_label() -> Label:
	var empty := Label.new()
	empty.name = "StallEmpty"
	empty.text = I18n.t("stall.empty")
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty.add_theme_font_size_override("font_size", 24)
	empty.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty.position = Vector2.ZERO
	empty.size = SHELF_SIZE
	return empty


func _build_offer_card(offer: Dictionary, index: int) -> void:
	var offer_id := str(offer.get("id", ""))
	var card := Button.new()
	card.name = "StallOffer_%s" % offer_id
	card.focus_mode = Control.FOCUS_NONE
	card.position = Vector2(
		float(index % CARD_COLS) * (CARD_SIZE.x + CARD_GAP),
		float(index / CARD_COLS) * (CARD_SIZE.y + CARD_GAP)
	)
	card.size = CARD_SIZE
	card.pressed.connect(_on_offer_pressed.bind(offer_id))
	_shelf.add_child(card)

	var mark := Panel.new()
	mark.name = "StallOfferSelMark_%s" % offer_id
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_theme_stylebox_override("panel", _flat(UiArt.COL_ACCENT, 4))
	mark.position = Vector2(0, 20)
	mark.size = Vector2(8, 56)
	card.add_child(mark)

	var pill_parts := _build_card_pill(card, offer, offer_id)
	var name_label := _build_card_name(card, offer, offer_id)
	var desc_label := _build_card_desc(card, offer, offer_id)
	var badge_parts := _build_card_badge(card, offer, offer_id)
	_cards[offer_id] = {
		"card": card,
		"mark": mark,
		"pill": pill_parts["pill"],
		"pill_label": pill_parts["label"],
		"name": name_label,
		"desc": desc_label,
		"badge": badge_parts["badge"],
		"badge_label": badge_parts["label"],
		"coin": badge_parts["coin"],
	}


func _refresh_card(offer: Dictionary) -> void:
	var offer_id := str(offer.get("id", ""))
	if not _cards.has(offer_id):
		return
	var parts: Dictionary = _cards[offer_id]
	var selected := offer_id == _selected_id
	var fill := CARD_SELECTED_FILL if selected else UiArt.COL_PAPER_HI
	var shadow := Color(UiArt.COL_ACCENT, 0.55) if selected else Color(UiArt.COL_SHADOW, 0.14)
	var shadow_size := 22 if selected else 14
	var card := parts["card"] as Button
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		card.add_theme_stylebox_override(
			state, _flat(fill, CARD_RADIUS, shadow, shadow_size, Vector2(0, 8))
		)
	(parts["mark"] as Control).visible = selected

	var name_text := StallOffers.text_of(offer, "name")
	var inner_w := CARD_SIZE.x - CARD_PAD * 2.0
	var pill_w := clampf(_text_width(name_text, 24, true) + 48.0, 140.0, inner_w)
	var pill := parts["pill"] as Panel
	pill.size = Vector2(pill_w, 52)
	var pill_label := parts["pill_label"] as Label
	pill_label.text = name_text
	pill_label.size = Vector2(pill_w - 36.0, 52)
	var name_label := parts["name"] as Label
	name_label.text = name_text
	(parts["desc"] as Label).text = StallOffers.text_of(offer, "desc")
	_refresh_badge(parts, offer, offer_id, inner_w)


func _refresh_badge(parts: Dictionary, offer: Dictionary, offer_id: String, inner_w: float) -> void:
	var owned := StallOffers.is_owned(_meta, offer_id)
	var equipped := StallOffers.equipped_id(_meta) == offer_id
	var label_text := ""
	var with_coin := false
	if equipped:
		label_text = I18n.t("stall.badge_equipped")
	elif owned:
		label_text = I18n.t("stall.owned")
	else:
		with_coin = true
		label_text = I18n.t("stall.price", {"price": int(offer.get("price", 0))})
	var badge_w := clampf(
		_text_width(label_text, 22, true) + (66.0 if with_coin else 40.0), 96.0, inner_w
	)
	var fill := UiArt.COL_ACCENT if equipped else Color(UiArt.COL_PAPER_MID, 0.78)
	var badge := parts["badge"] as Panel
	badge.add_theme_stylebox_override("panel", _flat(fill, 21))
	badge.size = Vector2(badge_w, 42)
	var label := parts["badge_label"] as Label
	label.text = label_text
	label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI if equipped else UiArt.COL_INK)
	label.position = Vector2(44, 0) if with_coin else Vector2.ZERO
	label.size = Vector2(badge_w - 58.0, 42) if with_coin else Vector2(badge_w, 42)
	label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_LEFT if with_coin else HORIZONTAL_ALIGNMENT_CENTER
	)
	(parts["coin"] as TextureRect).visible = with_coin


func _build_card_pill(card: Control, offer: Dictionary, offer_id: String) -> Dictionary:
	var name_text := StallOffers.text_of(offer, "name")
	var inner_w := CARD_SIZE.x - CARD_PAD * 2.0
	var pill_w := clampf(_text_width(name_text, 24, true) + 48.0, 140.0, inner_w)
	var pill := Panel.new()
	pill.name = "StallOfferPill_%s" % offer_id
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _flat(UiArt.COL_INK, 26))
	pill.position = Vector2(CARD_PAD, 18)
	pill.size = Vector2(pill_w, 52)
	card.add_child(pill)

	var label := Label.new()
	label.name = "StallOfferPillLabel_%s" % offer_id
	label.text = name_text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	label.position = Vector2(18, 0)
	label.size = Vector2(pill_w - 36.0, 52)
	pill.add_child(label)
	return {"pill": pill, "label": label}


func _build_card_name(card: Control, offer: Dictionary, offer_id: String) -> Label:
	var label := Label.new()
	label.name = "StallOfferName_%s" % offer_id
	label.text = StallOffers.text_of(offer, "name")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	label.position = Vector2(CARD_PAD, 80)
	label.size = Vector2(CARD_SIZE.x - CARD_PAD * 2.0, 40)
	card.add_child(label)
	return label


func _build_card_desc(card: Control, offer: Dictionary, offer_id: String) -> Label:
	var label := Label.new()
	label.name = "StallOfferDesc_%s" % offer_id
	label.text = StallOffers.text_of(offer, "desc")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	label.position = Vector2(CARD_PAD, 124)
	label.size = Vector2(CARD_SIZE.x - CARD_PAD * 2.0, 102)
	card.add_child(label)
	return label


func _build_card_badge(card: Control, offer: Dictionary, offer_id: String) -> Dictionary:
	var badge := Panel.new()
	badge.name = "StallOfferBadge_%s" % offer_id
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.position = Vector2(CARD_PAD, 252)
	card.add_child(badge)
	var label := Label.new()
	label.name = "StallOfferBadgeLabel_%s" % offer_id
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	badge.add_child(label)
	var icon := TextureRect.new()
	icon.name = "StallOfferCoin_%s" % offer_id
	icon.texture = UiIcons.texture("coin", UiArt.COL_ACCENT_DK)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.position = Vector2(16, 9)
	icon.size = Vector2(24, 24)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(icon)
	var inner_w := CARD_SIZE.x - CARD_PAD * 2.0
	_refresh_badge({"badge": badge, "badge_label": label, "coin": icon}, offer, offer_id, inner_w)
	return {"badge": badge, "label": label, "coin": icon}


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
	if _toast_timer != null and _toast_timer.is_inside_tree():
		_toast_timer.start()


func _on_toast_timeout() -> void:
	if _toast == null or not is_instance_valid(_toast):
		return
	var tween := _toast.create_tween()
	tween.tween_property(_toast, "modulate:a", 0.0, TOAST_FADE_S)


func _on_back_hook() -> void:
	if _hooks.has("on_back"):
		_hooks["on_back"].call()
