extends GutTest

## view/stall_screen_parts.gd（StallScreenParts：商品卡构建/刷新块 + 静态样式 helper）直测 +
## StallScreen 薄委托 / 源码契约。从 view/stall_screen.gd 原样迁出：节点名/文案/配色/尺寸/信号逐字不变。

const PARTS_SCRIPT := preload("res://view/stall_screen_parts.gd")
const OFFERS_PATH := "res://data/stall/offers.json"


func before_each() -> void:
	I18n.reset()
	GameAssets.clear_cache()
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
	I18n.reset()
	GameAssets.clear_cache()
	SaveStore.set_shared(MemorySaveStore.new())


func _has_method(script: Script, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


func _offer(offer_id: String = "title_nap_master") -> Dictionary:
	var offers := StallOffers.offers()
	for raw in offers:
		if str((raw as Dictionary).get("id", "")) == offer_id:
			return raw as Dictionary
	return {
		"id": offer_id, "kind": "title", "price": 3, "order": 1, "name": "午睡冠军", "desc": "睡着了也算赢"
	}


func _make_host(meta: Dictionary = {}, selected: String = "title_nap_master") -> StallScreen:
	var screen := StallScreen.new()
	screen._meta = meta.duplicate(true)
	screen._selected_id = selected
	screen._cards = {}
	var shelf := Control.new()
	shelf.name = "StallShelf"
	add_child_autofree(shelf)
	screen._shelf = shelf
	return screen


func test_style_helpers_flat_transparent_and_text_width() -> void:
	var sb: StyleBoxFlat = StallScreenParts.flat(
		Color("FFE3CC"), 32, Color(0, 0, 0, 0.2), 14, Vector2(0, 8)
	)
	assert_eq(sb.bg_color, Color("FFE3CC"), "flat 填充色")
	assert_eq(sb.corner_radius_top_left, 32, "flat 圆角")
	assert_eq(sb.border_width_left, 0, "flat 无描边")
	assert_eq(sb.shadow_size, 14, "flat 投影尺寸")
	assert_eq(sb.shadow_offset, Vector2(0, 8), "flat 投影偏移")
	var plain: StyleBoxFlat = StallScreenParts.flat(Color("FFFFFF"), 8)
	assert_eq(plain.shadow_size, 0, "无阴影参数不设投影")
	var clear: StyleBoxFlat = StallScreenParts.transparent_style(36)
	assert_eq(clear.bg_color, Color(0, 0, 0, 0), "透明样式无底色")
	assert_eq(clear.corner_radius_bottom_right, 36, "透明样式圆角")
	var w: float = StallScreenParts.text_width("午睡冠军", 24, true)
	assert_gt(w, 0.0, "文本宽为正")
	assert_eq(w, StallScreen._text_width("午睡冠军", 24, true), "StallScreen._text_width 薄委托同源")
	assert_eq(
		StallScreenParts.flat(Color("FFFFFF"), 8).bg_color,
		StallScreen._flat(Color("FFFFFF"), 8).bg_color,
		"StallScreen._flat 薄委托同源"
	)
	assert_eq(
		StallScreen._transparent_style(36).corner_radius_top_left,
		StallScreenParts.transparent_style(36).corner_radius_top_left,
		"StallScreen._transparent_style 薄委托同源"
	)


func test_build_offer_card_creates_nodes_and_records_parts() -> void:
	var meta := {"coins": 10, "stall_owned": [], "stall_equipped": ""}
	var screen := _make_host(meta)
	var offer := _offer("title_nap_master")
	StallScreenParts.build_offer_card(screen, offer, 0)
	assert_true(screen._cards.has("title_nap_master"), "卡片登记进 host._cards")
	var card := screen._shelf.get_child(0) as Button
	assert_not_null(card, "货架挂上商品卡 Button")
	assert_eq(card.name, "StallOffer_title_nap_master", "卡片节点名")
	assert_eq(card.position, Vector2.ZERO, "第 0 张卡位置")
	assert_eq(card.size, StallScreenParts.CARD_SIZE, "卡片尺寸 CARD_SIZE")
	var mark := card.get_node_or_null("StallOfferSelMark_title_nap_master") as Panel
	assert_not_null(mark, "选中橙标节点")
	assert_eq(mark.position, Vector2(0, 20), "橙标位置")
	assert_eq(mark.size, Vector2(8, 56), "橙标尺寸")
	var pill := card.get_node_or_null("StallOfferPill_title_nap_master") as Panel
	assert_not_null(pill, "称号胶囊预览")
	var pill_label := card.find_child("StallOfferPillLabel_title_nap_master", true, false) as Label
	assert_not_null(pill_label, "胶囊文案")
	if pill_label != null:
		assert_eq(pill_label.text, StallOffers.text_of(offer, "name"), "胶囊文案取 name")
	var name_label := card.get_node_or_null("StallOfferName_title_nap_master") as Label
	assert_not_null(name_label, "商品名")
	if name_label != null:
		assert_eq(name_label.text, StallOffers.text_of(offer, "name"))
	var desc := card.get_node_or_null("StallOfferDesc_title_nap_master") as Label
	assert_not_null(desc, "商品描述")
	if desc != null:
		assert_eq(desc.text, StallOffers.text_of(offer, "desc"))
	var badge := card.get_node_or_null("StallOfferBadge_title_nap_master") as Panel
	assert_not_null(badge, "角标容器")
	var badge_label := (
		card.find_child("StallOfferBadgeLabel_title_nap_master", true, false) as Label
	)
	assert_not_null(badge_label, "角标文案")
	var coin := card.find_child("StallOfferCoin_title_nap_master", true, false) as TextureRect
	assert_not_null(coin, "金币图标")
	if badge_label != null:
		assert_eq(badge_label.text, "3 金", "未拥有角标显示价格")
	if coin != null:
		assert_true(coin.visible, "价格角标显示金币图标")
	## 第 1 张卡按 2 列排到第二列
	StallScreenParts.build_offer_card(screen, _offer("title_floor_regular"), 1)
	var card2 := screen._shelf.get_child(1) as Button
	assert_eq(
		card2.position.x, StallScreenParts.CARD_SIZE.x + StallScreenParts.CARD_GAP, "第 2 张卡右移一格"
	)
	## 点卡信号仍接回 host._on_offer_pressed（只选中不购买）
	screen._cards.erase("title_floor_regular")
	card2.pressed.emit()
	assert_eq(screen._selected_id, "title_floor_regular", "点卡选中该商品")


func test_refresh_badge_price_owned_equipped_and_selection_style() -> void:
	var screen := _make_host({"coins": 10, "stall_owned": [], "stall_equipped": ""})
	var offer := _offer("title_nap_master")
	StallScreenParts.build_offer_card(screen, offer, 0)
	var card := screen._shelf.get_child(0) as Button
	var mark := card.get_node("StallOfferSelMark_title_nap_master") as Control
	var badge_label := (
		card.find_child("StallOfferBadgeLabel_title_nap_master", true, false) as Label
	)
	var coin := card.find_child("StallOfferCoin_title_nap_master", true, false) as TextureRect
	StallScreenParts.refresh_card(screen, offer)
	assert_true(mark.visible, "选中卡显示橙标")
	var sb := card.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(sb.bg_color, StallScreenParts.CARD_SELECTED_FILL, "选中卡橙纸底")
	assert_eq(sb.shadow_size, 22, "选中卡橙投影 22")

	## 未选中：纸高光底 + 投影 14
	screen._selected_id = "title_floor_regular"
	StallScreenParts.refresh_card(screen, offer)
	assert_false(mark.visible, "未选中卡隐藏橙标")
	sb = card.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(sb.bg_color, UiArt.COL_PAPER_HI, "未选中卡纸高光底")
	assert_eq(sb.shadow_size, 14, "未选中卡投影 14")

	## 已拥有未佩戴 → 已拥有，隐藏金币
	screen._meta = {"coins": 10, "stall_owned": ["title_nap_master"], "stall_equipped": ""}
	StallScreenParts.refresh_card(screen, offer)
	assert_eq(badge_label.text, "已拥有", "已拥有角标")
	assert_false(coin.visible, "已拥有角标不显示金币")
	assert_eq(badge_label.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "无金币居中")

	## 已佩戴 → 佩戴中，橙底纸字
	screen._meta = {
		"coins": 10, "stall_owned": ["title_nap_master"], "stall_equipped": "title_nap_master"
	}
	StallScreenParts.refresh_card(screen, offer)
	assert_eq(badge_label.text, "佩戴中", "佩戴中角标")
	var badge := card.get_node("StallOfferBadge_title_nap_master") as Panel
	var badge_sb := badge.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(badge_sb.bg_color, UiArt.COL_ACCENT, "佩戴中角标橙底")
	assert_eq(badge_label.get_theme_color("font_color"), UiArt.COL_PAPER_HI, "佩戴中纸色字")

	## 未知 id 的 refresh_card 静默跳过
	var before: Color = (card.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	StallScreenParts.refresh_card(screen, {"id": "missing_offer", "name": "x"})
	assert_eq((card.get_theme_stylebox("normal") as StyleBoxFlat).bg_color, before, "未登记卡刷新不崩不改")


func test_populate_shelf_empty_and_make_empty_label() -> void:
	var screen := _make_host({}, "")
	StallScreenParts.populate_shelf(screen, [])
	assert_eq(screen._shelf.get_child_count(), 1, "空表挂空态文案")
	var empty := screen._shelf.get_child(0) as Label
	assert_not_null(empty, "空态是 Label")
	assert_eq(empty.name, "StallEmpty", "空态节点名")
	assert_eq(empty.text, I18n.t("stall.empty"), "空态文案走 i18n")
	assert_eq(empty.size, StallScreenParts.SHELF_SIZE, "空态占满货架")
	assert_eq(screen._cards.size(), 0, "空表不登记卡片")
	## 非空：3 件称号各建一张卡
	var screen2 := _make_host({"coins": 10, "stall_owned": [], "stall_equipped": ""})
	StallScreenParts.populate_shelf(screen2, StallOffers.offers())
	assert_eq(screen2._shelf.get_child_count(), 3, "3 件商品建 3 张卡")
	assert_eq(screen2._cards.size(), 3, "3 件商品登记 3 条")
	## host 薄委托同源
	var screen3 := _make_host({"coins": 10, "stall_owned": [], "stall_equipped": ""})
	screen3._populate_shelf([])
	assert_not_null(
		screen3._shelf.find_child("StallEmpty", true, false), "host._populate_shelf 委托空表"
	)
	assert_eq(
		screen3._make_empty_label().text, I18n.t("stall.empty"), "host._make_empty_label 委托同源"
	)


func test_build_cta_creates_gradient_button_and_wires_press() -> void:
	var screen := StallScreen.new()
	screen._meta = {"coins": 10, "stall_owned": [], "stall_equipped": ""}
	screen._selected_id = ""
	var content := Control.new()
	content.name = "StallContent"
	add_child_autofree(content)
	screen._content = content
	StallScreenParts.build_cta(screen)
	var container := content.find_child("StallCta", true, false) as Control
	assert_not_null(container, "CTA 容器")
	if container != null:
		assert_eq(container.position, StallScreenParts.CTA_POS, "CTA 位置")
		assert_eq(container.size, StallScreenParts.CTA_SIZE, "CTA 尺寸")
	var gradient := content.find_child("StallCtaGradient", true, false)
	assert_true(gradient is UiGradientRect, "CTA 渐变圆角块（无描边）")
	var btn := content.find_child("BtnStallAction", true, false) as Button
	assert_not_null(btn, "主 CTA 按钮")
	if btn != null:
		assert_eq(btn.focus_mode, Control.FOCUS_NONE, "按钮无焦点框")
		assert_eq(btn.get_theme_font_size("font_size"), 36, "CTA 字号 36")
		var sb := btn.get_theme_stylebox("normal") as StyleBoxFlat
		assert_eq(sb.border_width_left, 0, "CTA 按钮样式无描边")
		assert_eq(sb.bg_color, Color(0, 0, 0, 0), "按钮本体透明（渐变在底层）")
	## host 薄委托同源建一次
	var screen2 := StallScreen.new()
	screen2._content = content
	screen2._build_cta()
	assert_eq(content.get_child_count(), 2, "host._build_cta 委托再建一套")


func test_stall_screen_keeps_thin_delegates_and_moved_impls_gone() -> void:
	var screen := StallScreen.new()
	for name_kept in [
		"_flat",
		"_transparent_style",
		"_text_width",
		"_build_cta",
		"_populate_shelf",
		"_make_empty_label",
		"_build_offer_card",
		"_refresh_card",
		"_refresh_badge",
		"_build_card_pill",
		"_build_card_name",
		"_build_card_desc",
		"_build_card_badge",
	]:
		assert_true(screen.has_method(name_kept), "StallScreen.%s 保留薄委托" % name_kept)
	for method_name in [
		"flat",
		"transparent_style",
		"text_width",
		"build_cta",
		"populate_shelf",
		"make_empty_label",
		"build_offer_card",
		"refresh_card",
		"refresh_badge",
		"build_card_pill",
		"build_card_name",
		"build_card_desc",
		"build_card_badge",
	]:
		assert_true(
			_has_method(PARTS_SCRIPT, method_name), "StallScreenParts.%s 迁出实现" % method_name
		)
	assert_eq(StallScreen.CARD_SIZE, StallScreenParts.CARD_SIZE, "CARD_SIZE 常量别名同源")
	assert_eq(StallScreen.SHELF_SIZE, StallScreenParts.SHELF_SIZE, "SHELF_SIZE 常量别名同源")
	assert_eq(StallScreen.CTA_POS, StallScreenParts.CTA_POS, "CTA_POS 常量别名同源")
	assert_eq(StallScreen.CARD_SELECTED_FILL, StallScreenParts.CARD_SELECTED_FILL, "选中底色常量同源")
	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/stall_screen.gd")
	)
	assert_ne(src, "", "读到 view/stall_screen.gd 源码")
	assert_true(
		src.split("\n").size() <= 540, "stall_screen.gd 应 ≤540 行（现 %d）" % src.split("\n").size()
	)
	for gone in [
		"sb.anti_aliasing = true",
		"var mark := Panel.new()",
		"var pill := Panel.new()",
		"var badge := Panel.new()",
		"StallOfferCoin_%s",
		"StallOfferPillLabel_%s",
		"StallCtaGradient",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 stall_screen.gd：%s" % gone)
	for delegate in [
		"StallScreenParts.flat(fill, radius, shadow_color, shadow_size, shadow_offset)",
		"StallScreenBuild.build_cta(self)",
		"StallScreenParts.populate_shelf(self, offers)",
		"StallScreenParts.build_offer_card(self, offer, index)",
		"StallScreenParts.refresh_card(self, offer)",
		"StallScreenParts.refresh_badge(self, parts, offer, offer_id, inner_w)",
		"StallScreenParts.build_card_badge(self, card, offer, offer_id)",
	]:
		assert_true(src.contains(delegate), "stall_screen.gd 应委托：%s" % delegate)
	var parts_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/stall_screen_parts.gd")
	)
	assert_ne(parts_src, "", "读到 view/stall_screen_parts.gd 源码")
	assert_false(parts_src.contains("StallScreen."), "stall_screen_parts.gd 不反向引用 StallScreen")
	assert_eq(GameAssets.exists(OFFERS_PATH), true, "商品表仍可读（不改 data）")
