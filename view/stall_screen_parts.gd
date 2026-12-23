class_name StallScreenParts
extends RefCounted

## 摊位页商品卡构建 / 刷新块与静态样式 helper：原样从 view/stall_screen.gd 迁出（行为零变化）。
## 全 static，`host` 为 StallScreen 实例：动态读写 `_shelf` / `_cards` / `_selected_id` / `_meta`
## 并调 host 既有方法（不写具体类型以避免 class_name 循环引用，同 view/tutorial_copy_data.gd /
## view/synergy_detail_card.gd）。stall_screen.gd 保留同名薄委托，调用路径不变。

const SHELF_SIZE := Vector2(664, 656)
const CARD_SIZE := Vector2(324, 320)
const CARD_GAP := 16.0
const CARD_COLS := 2
const CARD_PAD := 20.0
const CARD_RADIUS := 32
const CARD_SELECTED_FILL := Color("FFE3CC")
const CTA_POS := Vector2(48, 1180)
const CTA_SIZE := Vector2(624, 112)


static func flat(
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


static func transparent_style(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	return sb


static func text_width(text: String, font_size: int, bold: bool) -> float:
	var font: Font = HomeTabBar.bold_font() if bold else HomeTabBar.regular_font()
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


static func build_cta(host) -> void:
	host._cta_container = Control.new()
	host._cta_container.name = "StallCta"
	host._cta_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._cta_container.position = CTA_POS
	host._cta_container.size = CTA_SIZE
	host._content.add_child(host._cta_container)

	host._cta_gradient = UiGradientRect.new()
	host._cta_gradient.name = "StallCtaGradient"
	host._cta_gradient.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._cta_container.add_child(host._cta_gradient)

	host._cta_button = Button.new()
	host._cta_button.name = "BtnStallAction"
	host._cta_button.focus_mode = Control.FOCUS_NONE
	host._cta_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		host._cta_button.add_theme_stylebox_override(state, transparent_style(36))
	host._cta_button.add_theme_font_size_override("font_size", 36)
	host._cta_button.add_theme_font_override("font", HomeTabBar.bold_font())
	host._cta_button.pressed.connect(host._on_cta_pressed)
	host._cta_container.add_child(host._cta_button)


static func populate_shelf(host, offers: Array) -> void:
	if offers.is_empty():
		host._shelf.add_child(make_empty_label())
		return
	for i in offers.size():
		build_offer_card(host, offers[i] as Dictionary, i)


static func make_empty_label() -> Label:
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


static func build_offer_card(host, offer: Dictionary, index: int) -> void:
	var offer_id := str(offer.get("id", ""))
	var card := Button.new()
	card.name = "StallOffer_%s" % offer_id
	card.focus_mode = Control.FOCUS_NONE
	card.position = Vector2(
		float(index % CARD_COLS) * (CARD_SIZE.x + CARD_GAP),
		float(index / CARD_COLS) * (CARD_SIZE.y + CARD_GAP)
	)
	card.size = CARD_SIZE
	card.pressed.connect(host._on_offer_pressed.bind(offer_id))
	host._shelf.add_child(card)

	var mark := Panel.new()
	mark.name = "StallOfferSelMark_%s" % offer_id
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_theme_stylebox_override("panel", flat(UiArt.COL_ACCENT, 4))
	mark.position = Vector2(0, 20)
	mark.size = Vector2(8, 56)
	card.add_child(mark)

	var pill_parts := build_card_pill(card, offer, offer_id)
	var name_label := build_card_name(card, offer, offer_id)
	var desc_label := build_card_desc(card, offer, offer_id)
	var badge_parts := build_card_badge(host, card, offer, offer_id)
	host._cards[offer_id] = {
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


static func refresh_card(host, offer: Dictionary) -> void:
	var offer_id := str(offer.get("id", ""))
	if not host._cards.has(offer_id):
		return
	var parts: Dictionary = host._cards[offer_id]
	var selected := offer_id == str(host._selected_id)
	var fill := CARD_SELECTED_FILL if selected else UiArt.COL_PAPER_HI
	var shadow := Color(UiArt.COL_ACCENT, 0.55) if selected else Color(UiArt.COL_SHADOW, 0.14)
	var shadow_size := 22 if selected else 14
	var card := parts["card"] as Button
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		card.add_theme_stylebox_override(
			state, flat(fill, CARD_RADIUS, shadow, shadow_size, Vector2(0, 8))
		)
	(parts["mark"] as Control).visible = selected

	var name_text := StallOffers.text_of(offer, "name")
	var inner_w := CARD_SIZE.x - CARD_PAD * 2.0
	var pill_w := clampf(text_width(name_text, 24, true) + 48.0, 140.0, inner_w)
	var pill := parts["pill"] as Panel
	pill.size = Vector2(pill_w, 52)
	var pill_label := parts["pill_label"] as Label
	pill_label.text = name_text
	pill_label.size = Vector2(pill_w - 36.0, 52)
	var name_label := parts["name"] as Label
	name_label.text = name_text
	(parts["desc"] as Label).text = StallOffers.text_of(offer, "desc")
	refresh_badge(host, parts, offer, offer_id, inner_w)


static func refresh_badge(
	host, parts: Dictionary, offer: Dictionary, offer_id: String, inner_w: float
) -> void:
	var owned := StallOffers.is_owned(host._meta, offer_id)
	var equipped := StallOffers.equipped_id(host._meta) == offer_id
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
		text_width(label_text, 22, true) + (66.0 if with_coin else 40.0), 96.0, inner_w
	)
	var fill := UiArt.COL_ACCENT if equipped else Color(UiArt.COL_PAPER_MID, 0.78)
	var badge := parts["badge"] as Panel
	badge.add_theme_stylebox_override("panel", flat(fill, 21))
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


static func build_card_pill(card: Control, offer: Dictionary, offer_id: String) -> Dictionary:
	var name_text := StallOffers.text_of(offer, "name")
	var inner_w := CARD_SIZE.x - CARD_PAD * 2.0
	var pill_w := clampf(text_width(name_text, 24, true) + 48.0, 140.0, inner_w)
	var pill := Panel.new()
	pill.name = "StallOfferPill_%s" % offer_id
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", flat(UiArt.COL_INK, 26))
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


static func build_card_name(card: Control, offer: Dictionary, offer_id: String) -> Label:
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


static func build_card_desc(card: Control, offer: Dictionary, offer_id: String) -> Label:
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


static func build_card_badge(
	host, card: Control, offer: Dictionary, offer_id: String
) -> Dictionary:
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
	refresh_badge(
		host, {"badge": badge, "badge_label": label, "coin": icon}, offer, offer_id, inner_w
	)
	return {"badge": badge, "label": label, "coin": icon}
