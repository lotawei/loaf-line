extends GutTest

## view/stall_screen_build.gd（StallScreenBuild：Header/摊主/气泡/货架/CTA/toast/tab 栏构建块）直测 +
## StallScreen 薄委托 / 常量别名 / 源码契约。从 view/stall_screen.gd 原样迁出：节点名/文案/配色/尺寸/信号逐字不变。

const BUILD_SCRIPT := preload("res://view/stall_screen_build.gd")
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


func _has_method(script: Script, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


func _build(meta: Dictionary = {}, host_size: Vector2 = Vector2.ZERO) -> Control:
	GameSave.new().save_meta(meta.duplicate(true))
	var host := Control.new()
	if host_size != Vector2.ZERO:
		host.size = host_size
	add_child_autofree(host)
	_screen = StallScreen.new()
	var root := _screen.build(
		host, {"on_back": func() -> void: _rec["back"] = int(_rec.get("back", 0)) + 1}
	)
	root.visible = true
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


func test_build_header_keeper_bubble_shelf_cta_toast_and_store_tab() -> void:
	var root := _build({"coins": 1234, "stall_owned": [], "stall_equipped": ""})
	var title := root.find_child("StallTitle", true, false) as Label
	assert_not_null(title, "StallTitle 存在")
	if title != null:
		assert_eq(title.text, "杂货摊", "标题文案")
		assert_eq(title.get_theme_font_size("font_size"), 56, "56 粗标题")
	var subtitle := root.find_child("StallSubtitle", true, false) as Label
	assert_not_null(subtitle, "StallSubtitle 存在")
	if subtitle != null:
		assert_eq(subtitle.text, I18n.t("stall.subtitle"))
	var balance := root.find_child("StallBalanceValue", true, false) as Label
	assert_not_null(balance, "余额数值存在")
	if balance != null:
		assert_eq(balance.text, "1,234", "真实 meta.coins 千分位")
	assert_not_null(root.find_child("StallCoinIcon", true, false), "余额胶囊 coin 图标")
	var keeper := root.find_child("StallKeeper", true, false)
	assert_true(keeper is BossLady, "摊主复用 BossLady")
	var bubble := root.find_child("StallBubbleLabel", true, false) as Label
	assert_not_null(bubble, "气泡标签存在")
	if bubble != null:
		assert_eq(bubble.text, I18n.t("stall.bubble"))
	var plate := root.find_child("StallKeeperLabel", true, false) as Label
	assert_not_null(plate, "名牌存在")
	if plate != null:
		assert_eq(plate.text, I18n.t("stall.keeper"))
	assert_not_null(root.find_child("StallShelf", true, false), "货架存在")
	for offer_id in OFFER_IDS:
		assert_not_null(
			root.find_child("StallOffer_%s" % offer_id, true, false), "商品卡：%s" % offer_id
		)
	assert_not_null(root.find_child("StallCta", true, false), "StallCta 存在")
	assert_not_null(root.find_child("StallCtaGradient", true, false), "渐变 CTA 存在")
	assert_not_null(_cta(root), "BtnStallAction 存在")
	var toast := root.find_child("StallToast", true, false) as Label
	assert_not_null(toast, "StallToast 存在")
	if toast != null:
		assert_almost_eq(toast.modulate.a, 0.0, 0.001, "toast 初始透明")
	var timer := root.find_child("StallToastTimer", true, false) as Timer
	assert_not_null(timer, "Toast 计时器存在")
	if timer != null:
		assert_eq(timer.wait_time, StallScreenBuild.TOAST_HOLD_S, "计时器读 TOAST_HOLD_S")
	var bar := root.find_child("HomeTabBar", true, false) as HomeTabBar
	assert_not_null(bar, "底部 HomeTabBar")
	if bar != null:
		assert_eq(bar.active_tab_id(), "store", "store tab active")


func test_initial_meta_and_keeper_tap_wiring() -> void:
	var meta := {"coins": 7, "stall_owned": [], "stall_equipped": ""}
	var got: Dictionary = StallScreenBuild.initial_meta({"meta": meta})
	assert_eq(got, meta, "hooks.meta 透传")
	got["coins"] = 999
	assert_eq(int(meta["coins"]), 7, "返回深拷贝不改调用方字典")
	GameSave.new().save_meta({"coins": 55})
	var fallback: Dictionary = StallScreenBuild.initial_meta({})
	assert_eq(int(fallback.get("coins", 0)), 55, "无 hooks.meta 回落读存档")
	var root := _build({"coins": 0, "stall_owned": [], "stall_equipped": ""})
	assert_not_null(root.find_child("StallBubble", true, false), "气泡构建（带 PopAnimator）")
	assert_not_null(_screen._bubble_anim, "气泡动效已挂")
	if _screen._bubble_anim != null:
		_screen._bubble_anim._done = true
		_screen._on_keeper_tapped()
		assert_false(_screen._bubble_anim._done, "点摊主经薄委托重启气泡动效")
		_screen._bubble_anim._done = true
		StallScreenBuild.on_keeper_tapped(_screen)
		assert_false(_screen._bubble_anim._done, "helper 直调同样重启")


func test_cta_four_states_and_buy_equip_flow_still_work() -> void:
	var root := _build({"coins": 10, "stall_owned": [], "stall_equipped": ""})
	assert_eq(_cta(root).text, "购买 · 3 金", "默认选中第一件 → 购买 · 3 金")
	assert_false(_cta(root).disabled, "余额足可购买")
	_cta(root).pressed.emit()
	var meta := GameSave.new().load_meta()
	assert_eq(int(meta.get("coins", 0)), 7, "购买扣 3 金")
	assert_eq(meta.get("stall_owned", []), ["title_nap_master"], "写 owned")
	assert_eq(_badge_text(root, "title_nap_master"), "已拥有")
	assert_eq(_cta(root).text, "佩戴")
	_cta(root).pressed.emit()
	assert_eq(GameSave.new().stall_equipped(), "title_nap_master", "佩戴写入 equipped")
	assert_eq(_badge_text(root, "title_nap_master"), "佩戴中")
	assert_eq(_cta(root).text, "佩戴中")
	assert_true(_cta(root).disabled, "佩戴中禁用")
	var toast := root.find_child("StallToast", true, false) as Label
	assert_eq(toast.text, "已佩戴 · 午睡冠军", "toast 文案走 i18n")
	root = _build({"coins": 1, "stall_owned": [], "stall_equipped": ""})
	assert_eq(_cta(root).text, "还差 2 金", "余额不足 → 还差 N 金")
	assert_true(_cta(root).disabled, "还差禁用")


func test_layout_720x1560_zh_en_no_overflow() -> void:
	for locale in ["zh_CN", "en_US"]:
		assert_true(I18n.set_locale(locale))
		var root := _build(
			{
				"coins": 1234,
				"stall_owned": ["title_nap_master"],
				"stall_equipped": "title_nap_master",
			},
			Vector2(720, 1560)
		)
		for _i in 3:
			await get_tree().process_frame
		var view := Rect2(Vector2.ZERO, Vector2(720, 1560))
		for node_name in [
			"StallTitle",
			"StallSubtitle",
			"StallBalance",
			"StallKeeper",
			"StallBubble",
			"StallShelf",
			"StallCta",
			"HomeTabBar",
		]:
			var node := root.find_child(node_name, true, false) as Control
			assert_not_null(node, "%s %s 存在" % [locale, node_name])
			if node != null:
				assert_true(
					view.grow(1.0).encloses(node.get_global_rect()),
					"%s %s 不出 720×1560（%s）" % [locale, node_name, str(node.get_global_rect())]
				)
		var keeper := root.find_child("StallKeeper", true, false) as Control
		var shelf := root.find_child("StallShelf", true, false) as Control
		var cta := root.find_child("StallCta", true, false) as Control
		var bar := root.find_child("HomeTabBar", true, false) as Control
		if keeper != null and shelf != null and cta != null and bar != null:
			assert_lte(keeper.get_global_rect().end.y, shelf.get_global_rect().position.y)
			assert_lte(shelf.get_global_rect().end.y, cta.get_global_rect().position.y)
			assert_lte(cta.get_global_rect().end.y, bar.get_global_rect().position.y)
		for node in root.find_children("*", "Label", true, false):
			var label := node as Label
			if label == null or not label.is_visible_in_tree() or label.text == "":
				continue
			if locale == "en_US":
				assert_false(_has_cjk(label.text), "en_US 无中文残留：%s" % label.text)
			if not label.clip_text and label.autowrap_mode == TextServer.AUTOWRAP_OFF:
				if locale == "en_US":
					var font := label.get_theme_font("font")
					var fs := label.get_theme_font_size("font_size")
					if font != null:
						var tw := (
							font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
						)
						assert_lte(tw, label.size.x + 1.5, "en_US 文本宽不超矩形：%s" % label.name)
			elif label.autowrap_mode != TextServer.AUTOWRAP_OFF:
				assert_lte(
					label.get_combined_minimum_size().y,
					label.size.y + 1.5,
					"%s 换行标签高度够用：%s" % [locale, label.name]
				)


func test_tab_bar_routes_wiring() -> void:
	var root := _build({})
	var bar := root.find_child("HomeTabBar", true, false) as HomeTabBar
	assert_not_null(bar)
	if bar == null:
		return
	GameRouter.to_scene(GameRouter.ROUTE_COLLECTION)
	GameRouter.to_scene(GameRouter.ROUTE_STALL)
	(bar.find_child("Tab_house", true, false) as Button).pressed.emit()
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_MAIN, "house tab 直达 main")
	assert_eq(int(_rec.get("back", 0)), 0, "house tab 不再走旧 on_back hook")
	(bar.find_child("Tab_collection", true, false) as Button).pressed.emit()
	assert_eq(GameRouter.current_route, "collection", "collection tab 走路由")
	bar = root.find_child("HomeTabBar", true, false) as HomeTabBar
	(bar.find_child("Tab_me", true, false) as Button).pressed.emit()
	assert_eq(GameRouter.current_route, "profile", "me tab 走 profile 路由")


func test_thin_delegates_constant_aliases_and_source_contract() -> void:
	var screen := StallScreen.new()
	for name_kept in [
		"_initial_meta",
		"_build_header",
		"_build_keeper",
		"_on_keeper_tapped",
		"_build_bubble",
		"_build_shelf",
		"_build_cta",
		"_build_toast",
		"_build_tab_bar",
	]:
		assert_true(screen.has_method(name_kept), "StallScreen.%s 保留薄委托" % name_kept)
	for method_name in [
		"initial_meta",
		"build_header",
		"build_keeper",
		"on_keeper_tapped",
		"build_bubble",
		"build_shelf",
		"build_cta",
		"build_toast",
		"build_tab_bar",
	]:
		assert_true(
			_has_method(BUILD_SCRIPT, method_name), "StallScreenBuild.%s 迁出实现" % method_name
		)
	for pair in [
		["TITLE_POS", StallScreen.TITLE_POS, StallScreenBuild.TITLE_POS],
		["HEADER_SIZE", StallScreen.HEADER_SIZE, StallScreenBuild.HEADER_SIZE],
		["TITLE_SIZE", StallScreen.TITLE_SIZE, StallScreenBuild.TITLE_SIZE],
		["SUBTITLE_SIZE", StallScreen.SUBTITLE_SIZE, StallScreenBuild.SUBTITLE_SIZE],
		["BALANCE_POS", StallScreen.BALANCE_POS, StallScreenBuild.BALANCE_POS],
		["BALANCE_SIZE", StallScreen.BALANCE_SIZE, StallScreenBuild.BALANCE_SIZE],
		["KEEPER_POS", StallScreen.KEEPER_POS, StallScreenBuild.KEEPER_POS],
		["KEEPER_SIZE", StallScreen.KEEPER_SIZE, StallScreenBuild.KEEPER_SIZE],
		["KEEPER_PLATE_POS", StallScreen.KEEPER_PLATE_POS, StallScreenBuild.KEEPER_PLATE_POS],
		["KEEPER_PLATE_SIZE", StallScreen.KEEPER_PLATE_SIZE, StallScreenBuild.KEEPER_PLATE_SIZE],
		["BUBBLE_POS", StallScreen.BUBBLE_POS, StallScreenBuild.BUBBLE_POS],
		["BUBBLE_SIZE", StallScreen.BUBBLE_SIZE, StallScreenBuild.BUBBLE_SIZE],
		["SHELF_POS", StallScreen.SHELF_POS, StallScreenBuild.SHELF_POS],
		["TOAST_POS", StallScreen.TOAST_POS, StallScreenBuild.TOAST_POS],
		["TOAST_SIZE", StallScreen.TOAST_SIZE, StallScreenBuild.TOAST_SIZE],
		["TOAST_HOLD_S", StallScreen.TOAST_HOLD_S, StallScreenBuild.TOAST_HOLD_S],
		["TOAST_FADE_S", StallScreen.TOAST_FADE_S, StallScreenBuild.TOAST_FADE_S],
	]:
		assert_eq(pair[1], pair[2], "%s 常量别名同源" % pair[0])
	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/stall_screen.gd")
	)
	assert_ne(src, "", "读到 view/stall_screen.gd 源码")
	var lines := src.split("\n").size()
	assert_true(lines <= 400, "stall_screen.gd 应 ≤400 行（现 %d）" % lines)
	for gone in [
		"var header := Control.new()",
		"var boss := BossLady.new()",
		"var bubble := Panel.new()",
		"var tab_bar := HomeTabBar.new()",
		"StallTitle",
		"StallKeeperLabel",
		"StallBubbleLabel",
		"StallCoinIcon",
		"StallToastTimer",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 stall_screen.gd：%s" % gone)
	for delegate in [
		"StallScreenBuild.initial_meta(hooks)",
		"StallScreenBuild.build_header(self)",
		"StallScreenBuild.build_keeper(self)",
		"StallScreenBuild.on_keeper_tapped(self)",
		"StallScreenBuild.build_bubble(self)",
		"StallScreenBuild.build_shelf(self)",
		"StallScreenBuild.build_cta(self)",
		"StallScreenBuild.build_toast(self)",
		"StallScreenBuild.build_tab_bar(self)",
	]:
		assert_true(src.contains(delegate), "stall_screen.gd 薄委托：%s" % delegate)
	var helper_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/stall_screen_build.gd")
	)
	assert_ne(helper_src, "", "读到 view/stall_screen_build.gd 源码")
	assert_false(helper_src.contains("StallScreen\n"), "helper 不反向引用/继承 StallScreen")
	assert_false(helper_src.contains(": StallScreen"), "helper 不写 host: StallScreen 类型")
	assert_false(helper_src.contains("StallScreen.new"), "helper 不实例化 StallScreen")
	assert_true(
		helper_src.contains("StallScreenParts.build_cta(host)"), "build_cta 经 StallScreenParts 复用"
	)
