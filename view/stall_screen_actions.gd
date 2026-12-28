class_name StallScreenActions
extends RefCounted

## 摊位页动作块：原样从 view/stall_screen.gd 迁出（全 static，host 动态读写字段，不反向引用 StallScreen）。


## 重新读 meta 派生内容：余额、货架卡片（角标 / 选中态）、CTA 四态。卡片节点建一次，后续原地刷新。
static func refresh(host) -> void:
	var offers := StallOffers.offers()
	host._validate_selection(offers)
	_refresh_balance(host)
	for raw in offers:
		StallScreenParts.refresh_card(host, raw as Dictionary)
	_refresh_cta(host, offers)


static func _refresh_balance(host) -> void:
	if host._balance_value != null and is_instance_valid(host._balance_value):
		host._balance_value.text = host.balance_text(host._meta)


static func _refresh_cta(host, offers: Array) -> void:
	if host._cta_container == null:
		return
	if offers.is_empty() or host._selected_id == "":
		host._cta_container.visible = false
		return
	host._cta_container.visible = true
	var offer: Dictionary = StallOffers.find(host._selected_id)
	var state: String = host.cta_state(host._meta, host._selected_id)
	var enabled: bool = state == "buy" or state == "equip"
	host._cta_button.text = _cta_text(host, state, offer)
	host._cta_button.disabled = not enabled
	if enabled:
		_style_cta_enabled(host)
	else:
		_style_cta_disabled(host)


static func _cta_text(host, state: String, offer: Dictionary) -> String:
	match state:
		"buy":
			return I18n.t("stall.cta_buy", {"price": int(offer.get("price", 0))})
		"missing":
			return I18n.t(
				"stall.cta_missing", {"gap": StallOffers.gap(host._meta, host._selected_id)}
			)
		"equip":
			return I18n.t("stall.cta_equip")
		"equipped":
			return I18n.t("stall.cta_equipped")
	return ""


static func _style_cta_enabled(host) -> void:
	host._cta_gradient.setup(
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
		host._cta_button.add_theme_color_override(
			color_key,
			(
				Color(UiArt.COL_PAPER_HI, 0.86)
				if color_key == "font_pressed_color"
				else UiArt.COL_PAPER_HI
			)
		)


static func _style_cta_disabled(host) -> void:
	host._cta_gradient.setup(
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
		host._cta_button.add_theme_color_override(color_key, muted)


static func _on_offer_pressed(host, offer_id: String) -> void:
	if host._selected_id == offer_id:
		return
	host._selected_id = offer_id
	refresh(host)


static func _on_cta_pressed(host) -> void:
	if host._selected_id == "":
		return
	var offer: Dictionary = StallOffers.find(host._selected_id)
	if offer.is_empty():
		return
	_apply_selected_action(host, offer)


static func _apply_selected_action(host, offer: Dictionary) -> void:
	var state: String = host.cta_state(host._meta, host._selected_id)
	var display_name: String = StallOffers.text_of(offer, "name")
	var save := GameSave.new()
	if state == "buy":
		if not save.stall_buy(host._selected_id):
			_show_toast(host, I18n.t("stall.insufficient"))
			return
		_after_action(host, save, I18n.t("stall.buy_success", {"name": display_name}))
	elif state == "equip":
		if not save.stall_equip(host._selected_id):
			return
		_after_action(host, save, I18n.t("stall.equip_success", {"name": display_name}))


static func _after_action(host, save: GameSave, toast_text: String) -> void:
	host._meta = save.load_meta()
	refresh(host)
	_show_toast(host, toast_text)


static func _show_toast(host, text: String) -> void:
	host._toast.text = text
	host._toast.modulate.a = 1.0
	var timer: Timer = host._toast_timer
	if timer != null and is_instance_valid(timer) and timer.is_inside_tree():
		timer.start()


static func _on_toast_timeout(host) -> void:
	if host._toast == null or not is_instance_valid(host._toast):
		return
	var tween: Tween = host._toast.create_tween()
	tween.tween_property(host._toast, "modulate:a", 0.0, StallScreenBuild.TOAST_FADE_S)
