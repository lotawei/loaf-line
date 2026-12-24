extends GutTest

## 摊位 3/4（`stall-page`）：`stall` 路由 + StallScreen 组件——杂货摊标题 / 余额胶囊真实 coins 千分位 /
## 摊主复用 BossLady + 气泡 + 名牌 / 货架 3 件称号卡（程序化胶囊预览 + name + desc + 价格·已拥有·佩戴中角标）/
## 唯一主 CTA 四态（购买·N 金 / 还差 N 金 禁用 / 佩戴 / 佩戴中 禁用）/ 底部 HomeTabBar store active。
## 规则只在 stall-store：view 调 GameSave.stall_*，不写规则；文案双表 stall.* + en_US content 无中文残留。

const STALL_SCENE := "res://view/stall.tscn"
const APP_SHELL := preload("res://view/app_shell.tscn")
const OFFERS_PATH := "res://data/stall/offers.json"
const OFFER_IDS := ["title_nap_master", "title_floor_regular", "title_shop_legend"]

var _rec: Dictionary = {}
var _screen: StallScreen


func before_each() -> void:
	_rec = {}
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	GameAssets.clear_cache()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	GameAssets.clear_cache()
	GameRouter.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _seed_meta(meta: Dictionary) -> void:
	## 存档写入示例 meta（余额 / 已拥有 / 佩戴），页面经 GameSave 读真实 meta。
	GameSave.new().save_meta(meta.duplicate(true))


func _build(meta: Dictionary = {}) -> Control:
	_seed_meta(meta)
	var host := Control.new()
	add_child_autofree(host)
	_screen = StallScreen.new()
	var root := _screen.build(
		host, {"on_back": func() -> void: _rec["back"] = int(_rec.get("back", 0)) + 1}
	)
	root.visible = true
	return root


func _build_sized(host_size: Vector2, meta: Dictionary = {}) -> Control:
	_seed_meta(meta)
	var host := Control.new()
	host.name = "StallSizeHost"
	host.size = host_size
	add_child_autofree(host)
	_screen = StallScreen.new()
	var root := _screen.build(host, {"on_back": func() -> void: pass})
	root.visible = true
	for _i in 3:
		await get_tree().process_frame
	return root


func _cta(root: Node) -> Button:
	return root.find_child("BtnStallAction", true, false) as Button


func _badge_text(root: Node, offer_id: String) -> String:
	var label := root.find_child("StallOfferBadgeLabel_%s" % offer_id, true, false) as Label
	assert_not_null(label, "角标存在：%s" % offer_id)
	return label.text if label != null else ""


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4E00 and code <= 0x9FFF:
			return true
	return false


func test_route_registered_and_scene_exists() -> void:
	assert_true(GameRouter.has_route("stall"))
	assert_eq(GameRouter.ROUTE_STALL, "stall")
	assert_eq(GameRouter.scene_path("stall"), STALL_SCENE)
	assert_true(ResourceLoader.exists(STALL_SCENE), "stall 场景须存在")
	assert_false(GameRouter.is_debug_route("stall"), "摊位页不是调试页")
	assert_eq(str(GameRouter.route_meta("stall").get("title", "")), "杂货摊")
	assert_eq(GameRouter.route_for_scene_path(STALL_SCENE), "stall")
	assert_eq(GameRouter.cli_route(PackedStringArray(["--route=stall"])), "stall")
	assert_eq(GameRouter.validate_route("stall"), OK)


func test_screen_header_balance_keeper_shelf_and_store_tab_active() -> void:
	var root := _build({"coins": 1234, "stall_owned": [], "stall_equipped": ""})
	var title := root.find_child("StallTitle", true, false) as Label
	assert_not_null(title, "标题节点存在")
	if title != null:
		assert_eq(title.text, "杂货摊", "页面标题「杂货摊」")
		assert_eq(title.get_theme_font_size("font_size"), 56, "56 粗标题同首页/图鉴/我的")
	var subtitle := root.find_child("StallSubtitle", true, false) as Label
	assert_not_null(subtitle, "副标存在")
	var balance := root.find_child("StallBalanceValue", true, false) as Label
	assert_not_null(balance, "余额胶囊数值存在")
	if balance != null:
		assert_eq(balance.text, "1,234", "余额显示真实 meta.coins 千分位")
	assert_not_null(root.find_child("StallBalance", true, false), "余额胶囊 StallBalance 存在")
	assert_not_null(root.find_child("StallCoinIcon", true, false), "余额胶囊带 coin 图标")
	var keeper := root.find_child("StallKeeper", true, false)
	assert_not_null(keeper, "摊主复用 BossLady")
	assert_true(keeper is BossLady, "摊主节点是 BossLady 自绘（不画第二只）")
	var bubble := root.find_child("StallBubbleLabel", true, false) as Label
	assert_not_null(bubble, "气泡存在")
	if bubble != null:
		assert_eq(bubble.text, I18n.t("stall.bubble"))
	var plate := root.find_child("StallKeeperLabel", true, false) as Label
	assert_not_null(plate, "名牌存在")
	if plate != null:
		assert_eq(plate.text, I18n.t("stall.keeper"))
	assert_not_null(root.find_child("StallShelf", true, false), "货架 StallShelf 存在")
	for offer_id in OFFER_IDS:
		assert_not_null(
			root.find_child("StallOffer_%s" % offer_id, true, false), "商品卡存在：%s" % offer_id
		)
	var bar := root.find_child("HomeTabBar", true, false) as HomeTabBar
	assert_not_null(bar, "底部复用 HomeTabBar")
	if bar != null:
		assert_eq(bar.active_tab_id(), "store", "摊位 tab active")
		var store_pill := bar.find_child("TabPill_store", true, false) as Control
		assert_true(store_pill != null and store_pill.visible, "选中 store tab 显示橙色胶囊")


func test_cards_show_pill_name_desc_and_default_selection() -> void:
	var root := _build({"coins": 10, "stall_owned": [], "stall_equipped": ""})
	assert_eq(_screen.selected_offer_id(), "title_nap_master", "默认选第一件")
	var mark1 := root.find_child("StallOfferSelMark_title_nap_master", true, false) as Control
	var mark2 := root.find_child("StallOfferSelMark_title_floor_regular", true, false) as Control
	assert_not_null(mark1, "选中橙标节点存在")
	assert_not_null(mark2, "未选卡橙标节点存在")
	if mark1 != null:
		assert_true(mark1.visible, "默认第一张卡显示选中橙标")
	if mark2 != null:
		assert_false(mark2.visible, "未选卡不显示橙标")
	for offer_id in OFFER_IDS:
		var offer := StallOffers.find(offer_id)
		var pill := root.find_child("StallOfferPillLabel_%s" % offer_id, true, false) as Label
		var name_label := root.find_child("StallOfferName_%s" % offer_id, true, false) as Label
		var desc := root.find_child("StallOfferDesc_%s" % offer_id, true, false) as Label
		assert_not_null(pill, "称号胶囊预览：%s" % offer_id)
		assert_not_null(name_label, "商品名：%s" % offer_id)
		assert_not_null(desc, "商品描述：%s" % offer_id)
		if name_label != null:
			assert_eq(name_label.text, StallOffers.text_of(offer, "name"))
		if desc != null:
			assert_eq(desc.text, StallOffers.text_of(offer, "desc"))
	assert_eq(_cta(root).text, "购买 · 3 金", "默认选中第一件 → 购买 · 3 金")
	assert_false(_cta(root).disabled, "余额足可购买")
	## 点卡只选中不直接买：选中第二张 → 橙标换位、CTA 变 5 金、存档不变。
	var card2 := root.find_child("StallOffer_title_floor_regular", true, false) as Button
	card2.pressed.emit()
	assert_eq(_screen.selected_offer_id(), "title_floor_regular", "点卡选中第二件")
	var new_mark1 := root.find_child("StallOfferSelMark_title_nap_master", true, false) as Control
	var new_mark2 := (
		root.find_child("StallOfferSelMark_title_floor_regular", true, false) as Control
	)
	assert_true(new_mark2 != null and new_mark2.visible, "橙标换到第二张")
	assert_true(new_mark1 != null and not new_mark1.visible, "第一张橙标消失")
	assert_eq(_cta(root).text, "购买 · 5 金")
	var meta := GameSave.new().load_meta()
	assert_eq(int(meta.get("coins", 0)), 10, "点卡不扣款")
	assert_eq(meta.get("stall_owned", []), [], "点卡不写 owned")


func test_cta_four_states() -> void:
	var root := _build({"coins": 10, "stall_owned": [], "stall_equipped": ""})
	assert_eq(_cta(root).text, "购买 · 3 金")
	assert_false(_cta(root).disabled, "未拥有且余额足 → 购买可用")
	root = _build({"coins": 1, "stall_owned": [], "stall_equipped": ""})
	assert_eq(_cta(root).text, "还差 2 金", "未拥有且余额不足 → 还差 N 金")
	assert_true(_cta(root).disabled, "还差 N 金禁用")
	root = _build({"coins": 0, "stall_owned": ["title_nap_master"], "stall_equipped": ""})
	assert_eq(_cta(root).text, "佩戴", "已拥有未佩戴 → 佩戴")
	assert_false(_cta(root).disabled, "佩戴可用")
	root = _build(
		{"coins": 0, "stall_owned": ["title_nap_master"], "stall_equipped": "title_nap_master"}
	)
	assert_eq(_cta(root).text, "佩戴中", "已佩戴 → 佩戴中")
	assert_true(_cta(root).disabled, "佩戴中禁用")


func test_buy_deducts_coins_and_refreshes_balance_badge_cta() -> void:
	var root := _build({"coins": 10, "stall_owned": [], "stall_equipped": ""})
	_cta(root).pressed.emit()
	var meta := GameSave.new().load_meta()
	assert_eq(int(meta.get("coins", 0)), 7, "购买扣 3 金")
	assert_eq(meta.get("stall_owned", []), ["title_nap_master"], "写 owned")
	assert_eq(str(meta.get("stall_equipped", "")), "", "购买不自动佩戴")
	var balance := root.find_child("StallBalanceValue", true, false) as Label
	assert_eq(balance.text, "7", "余额即时刷新")
	assert_eq(_badge_text(root, "title_nap_master"), "已拥有", "角标变已拥有")
	assert_eq(_cta(root).text, "佩戴", "CTA 变佩戴")
	assert_false(_cta(root).disabled)
	var toast := root.find_child("StallToast", true, false) as Label
	assert_eq(toast.text, "购买成功 · 午睡冠军", "购买成功轻提示")
	assert_almost_eq(toast.modulate.a, 1.0, 0.001, "提示淡入可见")


func test_insufficient_disables_cta_and_press_does_not_buy() -> void:
	var root := _build({"coins": 1, "stall_owned": [], "stall_equipped": ""})
	var btn := _cta(root)
	assert_eq(btn.text, "还差 2 金")
	assert_true(btn.disabled, "余额不足禁用")
	btn.pressed.emit()
	var meta := GameSave.new().load_meta()
	assert_eq(int(meta.get("coins", 0)), 1, "买不起不扣款")
	assert_eq(meta.get("stall_owned", []), [], "买不起不写 owned")
	assert_eq(_badge_text(root, "title_nap_master"), "3 金", "角标仍是价格")


func test_equip_writes_equipped_and_refreshes_badge_and_cta() -> void:
	var root := _build({"coins": 0, "stall_owned": ["title_nap_master"], "stall_equipped": ""})
	var btn := _cta(root)
	assert_eq(btn.text, "佩戴")
	btn.pressed.emit()
	assert_eq(GameSave.new().stall_equipped(), "title_nap_master", "佩戴写入 meta.stall_equipped")
	assert_eq(GameSave.new().stall_equipped_title(), "午睡冠军", "佩戴称号文本走 content_text")
	assert_eq(_badge_text(root, "title_nap_master"), "佩戴中", "角标变佩戴中")
	btn = _cta(root)
	assert_eq(btn.text, "佩戴中", "CTA 变佩戴中")
	assert_true(btn.disabled, "佩戴中禁用")
	var toast := root.find_child("StallToast", true, false) as Label
	assert_eq(toast.text, "已佩戴 · 午睡冠军")


func test_empty_catalog_degrades_to_empty_state() -> void:
	GameAssets._json_cache[OFFERS_PATH] = {}
	var root := _build({})
	assert_not_null(root.find_child("StallEmpty", true, false), "空表降级显示空态文案")
	assert_null(root.find_child("StallOffer_title_nap_master", true, false), "空表不出商品卡")
	var cta := root.find_child("StallCta", true, false) as Control
	assert_true(cta != null and not cta.visible, "空表隐藏主 CTA")
	GameAssets.clear_cache()


func test_en_us_no_cjk_and_layout_fits_720x1560() -> void:
	for locale in ["zh_CN", "en_US"]:
		assert_true(I18n.set_locale(locale))
		var root := await _build_sized(
			Vector2(720, 1560),
			{
				"coins": 1234,
				"stall_owned": ["title_nap_master"],
				"stall_equipped": "title_nap_master",
			}
		)
		_assert_layout_at_720(root, locale)


func _assert_layout_at_720(root: Control, ctx: String) -> void:
	var view := Rect2(Vector2.ZERO, Vector2(720, 1560))
	var title := root.find_child("StallTitle", true, false) as Label
	var subtitle := root.find_child("StallSubtitle", true, false) as Label
	var balance := root.find_child("StallBalance", true, false) as Control
	var keeper := root.find_child("StallKeeper", true, false) as Control
	var bubble := root.find_child("StallBubble", true, false) as Control
	var shelf := root.find_child("StallShelf", true, false) as Control
	var cta := root.find_child("StallCta", true, false) as Control
	var bar := root.find_child("HomeTabBar", true, false) as Control
	for node in [title, subtitle, balance, keeper, bubble, shelf, cta, bar]:
		assert_not_null(node, "%s 关键节点存在" % ctx)
		if node != null:
			assert_true(
				view.grow(1.0).encloses(node.get_global_rect()),
				"%s %s 不出 720×1560（%s）" % [ctx, node.name, str(node.get_global_rect())]
			)
	if bar != null and cta != null:
		assert_lte(cta.get_global_rect().end.y, bar.get_global_rect().position.y, "CTA 不压底栏")
	if shelf != null and cta != null:
		assert_lte(shelf.get_global_rect().end.y, cta.get_global_rect().position.y, "货架不压 CTA")
	if keeper != null and shelf != null:
		assert_lte(keeper.get_global_rect().end.y, shelf.get_global_rect().position.y, "摊主不压货架")
	_assert_cards_layout_at_720(root, shelf, ctx)
	_assert_labels_fit(root, ctx)


func _assert_cards_layout_at_720(root: Control, shelf: Control, ctx: String) -> void:
	var cards: Array = []
	for offer_id in OFFER_IDS:
		var card := root.find_child("StallOffer_%s" % offer_id, true, false) as Control
		assert_not_null(card, "%s 商品卡存在：%s" % [ctx, offer_id])
		if card == null:
			continue
		cards.append(card)
		var cr: Rect2 = card.get_global_rect()
		assert_true(shelf.get_global_rect().grow(0.5).encloses(cr), "%s %s 在货架内" % [ctx, card.name])
		for child_name in [
			"StallOfferPill_%s" % offer_id,
			"StallOfferName_%s" % offer_id,
			"StallOfferDesc_%s" % offer_id,
			"StallOfferBadge_%s" % offer_id,
		]:
			var child := card.find_child(child_name, true, false) as Control
			assert_not_null(child, "%s 卡片子节点存在：%s" % [ctx, child_name])
			if child != null:
				assert_true(
					cr.grow(0.5).encloses(child.get_global_rect()), "%s %s 不出卡" % [ctx, child_name]
				)
	for i in cards.size():
		for j in range(i + 1, cards.size()):
			var a := (cards[i] as Control).get_global_rect()
			var b := (cards[j] as Control).get_global_rect()
			assert_false(a.intersects(b), "%s 商品卡不重叠" % ctx)


func _assert_labels_fit(root: Control, ctx: String) -> void:
	for node in root.find_children("*", "Label", true, false):
		var label := node as Label
		if label == null or not label.is_visible_in_tree() or label.text == "":
			continue
		if ctx == "en_US":
			assert_false(_has_cjk(label.text), "en_US 无中文残留：%s" % label.text)
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF or label.clip_text:
			if label.clip_text:
				assert_lte(
					label.get_combined_minimum_size().y,
					label.size.y + 1.5,
					"%s 裁切文本纵高不超矩形：%s" % [ctx, label.name]
				)
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF and not label.clip_text:
				if ctx == "en_US":
					var font := label.get_theme_font("font")
					var fs := label.get_theme_font_size("font_size")
					assert_not_null(font, "label 有字体：%s" % label.name)
					if font != null:
						var tw := (
							font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
						)
						assert_lte(
							tw,
							label.size.x + 1.5,
							"%s 文本宽不超矩形：%s（%.1f > %.1f）" % [ctx, label.name, tw, label.size.x]
						)
			continue
		## 自动换行（气泡 / 商品描述）：行数全可见且最小高不超矩形。
		assert_eq(
			label.get_visible_line_count(),
			label.get_line_count(),
			"%s 换行标签全部行可见：%s" % [ctx, label.name]
		)
		assert_lte(
			label.get_combined_minimum_size().y,
			label.size.y + 1.5,
			"%s 换行标签高度够用：%s" % [ctx, label.name]
		)


func test_cards_capsule_balance_and_cta_have_no_border() -> void:
	var root := await _build_sized(
		Vector2(720, 1560),
		{
			"coins": 1234,
			"stall_owned": ["title_nap_master"],
			"stall_equipped": "title_nap_master",
		}
	)
	var panel_names: Array = ["StallBalance", "StallBubble", "StallOfferPill_%s" % OFFER_IDS[0]]
	for offer_id in OFFER_IDS:
		panel_names.append("StallOffer_%s" % offer_id)
		panel_names.append("StallOfferBadge_%s" % offer_id)
	for node_name in panel_names:
		var node := root.find_child(node_name, true, false) as Control
		assert_not_null(node, "节点存在：%s" % node_name)
		if node == null:
			continue
		var style_name := "normal" if node is Button else "panel"
		var sb := node.get_theme_stylebox(style_name)
		assert_true(sb is StyleBoxFlat, "%s 用 StyleBoxFlat" % node_name)
		if sb is StyleBoxFlat:
			var flat := sb as StyleBoxFlat
			assert_eq(
				[
					flat.border_width_left,
					flat.border_width_top,
					flat.border_width_right,
					flat.border_width_bottom
				],
				[0, 0, 0, 0],
				"%s 无描边（视觉红线）" % node_name
			)
	var gradient := root.find_child("StallCtaGradient", true, false)
	assert_not_null(gradient, "CTA 用渐变圆角块")
	assert_true(gradient is UiGradientRect, "CTA 渐变块是 UiGradientRect（无描边）")


func test_house_tab_goes_back_and_collection_profile_route() -> void:
	var root := _build({})
	var bar := root.find_child("HomeTabBar", true, false) as HomeTabBar
	assert_not_null(bar)
	if bar == null:
		return
	var house := bar.find_child("Tab_house", true, false) as Button
	GameRouter.to_scene(GameRouter.ROUTE_COLLECTION)
	GameRouter.to_scene(GameRouter.ROUTE_STALL)
	house.pressed.emit()
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_MAIN, "历史非空时首页 tab 也直达 main")
	assert_eq(int(_rec.get("back", 0)), 0, "首页 tab 走 switch_tab 而非旧 on_back")
	var collection := bar.find_child("Tab_collection", true, false) as Button
	collection.pressed.emit()
	assert_eq(GameRouter.current_route, "collection", "点图鉴 tab 走 collection 路由")
	bar = root.find_child("HomeTabBar", true, false) as HomeTabBar
	var me := bar.find_child("Tab_me", true, false) as Button
	me.pressed.emit()
	assert_eq(GameRouter.current_route, "profile", "点我的 tab 走 profile 路由")


func test_stall_page_route_builds_reads_save_and_back_to_main() -> void:
	assert_not_null(APP_SHELL)
	_seed_meta({"coins": 42, "stall_owned": [], "stall_equipped": ""})
	var packed := load(STALL_SCENE) as PackedScene
	assert_not_null(packed)
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	assert_eq(GameRouter.current_route, "stall", "直接跑场景也补记路由")
	assert_true(page is BaseScene)
	var balance := page.find_child("StallBalanceValue", true, false) as Label
	assert_not_null(balance)
	if balance != null:
		assert_eq(balance.text, "42", "页面读真实存档 meta.coins")
	var house := page.find_child("Tab_house", true, false) as Button
	assert_not_null(house)
	house.pressed.emit()
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_MAIN, "历史为空点首页回 main 外壳，不崩")
