extends GutTest

## view/stall_screen_actions.gd（StallScreenActions：refresh / 余额 / 选中 / 购买·佩戴 / CTA 刷新 / toast 动作块）
## 直测 + StallScreen 薄委托 / 源码契约。从 view/stall_screen.gd 原样迁出：文案 / 配色 / 信号 / 计时逐字不变。

const ACTIONS_SCRIPT := preload("res://view/stall_screen_actions.gd")
const OFFERS_PATH := "res://data/stall/offers.json"
const OFFER_IDS := ["title_nap_master", "title_floor_regular", "title_shop_legend"]

var _screen: StallScreen


func before_each() -> void:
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


func _build(meta: Dictionary = {}) -> Control:
	GameSave.new().save_meta(meta.duplicate(true))
	var host := Control.new()
	add_child_autofree(host)
	_screen = StallScreen.new()
	var root := _screen.build(host, {})
	root.visible = true
	return root


func _cta(root: Node) -> Button:
	return root.find_child("BtnStallAction", true, false) as Button


func _badge_text(root: Node, offer_id: String) -> String:
	var label := root.find_child("StallOfferBadgeLabel_%s" % offer_id, true, false) as Label
	assert_not_null(label, "角标存在：%s" % offer_id)
	return label.text if label != null else ""


func _offer(offer_id: String = "title_nap_master") -> Dictionary:
	var offers := StallOffers.offers()
	for raw in offers:
		if str((raw as Dictionary).get("id", "")) == offer_id:
			return raw as Dictionary
	return {}


func _snapshot(root: Control) -> Dictionary:
	return {
		"balance": (root.find_child("StallBalanceValue", true, false) as Label).text,
		"cta": _cta(root).text,
		"disabled": _cta(root).disabled,
		"badge_nap": _badge_text(root, "title_nap_master"),
		"toast": (root.find_child("StallToast", true, false) as Label).text,
	}


func test_thin_delegates_and_source_contract() -> void:
	var screen := StallScreen.new()
	for name_kept in [
		"refresh",
		"_refresh_balance",
		"_validate_selection",
		"_refresh_cta",
		"_cta_text",
		"_style_cta_enabled",
		"_style_cta_disabled",
		"_on_offer_pressed",
		"_on_cta_pressed",
		"_apply_selected_action",
		"_after_action",
		"_show_toast",
		"_on_toast_timeout",
	]:
		assert_true(screen.has_method(name_kept), "StallScreen.%s 保留薄委托" % name_kept)
	for method_name in [
		"refresh",
		"_refresh_balance",
		"_refresh_cta",
		"_cta_text",
		"_style_cta_enabled",
		"_style_cta_disabled",
		"_on_offer_pressed",
		"_on_cta_pressed",
		"_apply_selected_action",
		"_after_action",
		"_show_toast",
		"_on_toast_timeout",
	]:
		assert_true(
			_has_method(ACTIONS_SCRIPT, method_name), "StallScreenActions.%s 迁出实现" % method_name
		)
	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/stall_screen.gd")
	)
	assert_ne(src, "", "读到 view/stall_screen.gd 源码")
	for gone in [
		"var offers := StallOffers.offers()",
		"stall_buy(",
		"stall_equip(",
		"load_meta()",
		"create_tween()",
		"stall.cta_buy",
		"COL_PAPER_MID",
		"COL_ACCENT_LT",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 stall_screen.gd：%s" % gone)
	for delegate in [
		"StallScreenActions.refresh(self)",
		"StallScreenActions._refresh_balance(self)",
		"StallScreenActions._refresh_cta(self, offers)",
		"StallScreenActions._cta_text(self, state, offer)",
		"StallScreenActions._style_cta_enabled(self)",
		"StallScreenActions._style_cta_disabled(self)",
		"StallScreenActions._on_offer_pressed(self, offer_id)",
		"StallScreenActions._on_cta_pressed(self)",
		"StallScreenActions._apply_selected_action(self, offer)",
		"StallScreenActions._after_action(self, save, toast_text)",
		"StallScreenActions._show_toast(self, text)",
		"StallScreenActions._on_toast_timeout(self)",
	]:
		assert_true(src.contains(delegate), "stall_screen.gd 薄委托：%s" % delegate)
	var action_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/stall_screen_actions.gd")
	)
	assert_ne(action_src, "", "读到 view/stall_screen_actions.gd 源码")
	assert_ne(action_src.find("class_name StallScreenActions"), -1)
	var re := RegEx.new()
	re.compile("(:\\s*StallScreen\\b|->\\s*StallScreen\\b|\\bStallScreen\\.)")
	assert_null(re.search(action_src), "helper 不反向引用 StallScreen（避免 class_name 循环）")
	re.compile("(?m)^func ")
	assert_null(re.search(action_src), "helper 全 static（没有非 static func）")
	var host_lines := src.split("\n").size() - 1
	var helper_lines := action_src.split("\n").size() - 1
	assert_true(host_lines <= 290, "stall_screen.gd 降到 ≤290 行（实际 %d）" % host_lines)
	assert_true(helper_lines <= 150, "stall_screen_actions.gd ≤150 行（实际 %d）" % helper_lines)


func test_refresh_syncs_balance_cards_cta_and_selection_fallback() -> void:
	var root := _build({"coins": 10, "stall_owned": [], "stall_equipped": ""})
	_screen._meta = {"coins": 1234, "stall_owned": [], "stall_equipped": ""}
	StallScreenActions.refresh(_screen)
	var balance := root.find_child("StallBalanceValue", true, false) as Label
	assert_eq(balance.text, "1,234", "helper refresh 刷新余额千分位")
	assert_eq(_screen.selected_offer_id(), "title_nap_master", "选中仍有效保持不变")
	## 选中 id 失效时回落到第一件
	_screen._selected_id = "missing_offer"
	StallScreenActions.refresh(_screen)
	assert_eq(_screen.selected_offer_id(), "title_nap_master", "失效选中回落第一件")
	## 选中第二件刷新后保留
	StallScreenActions._on_offer_pressed(_screen, "title_floor_regular")
	assert_eq(_screen.selected_offer_id(), "title_floor_regular")
	_screen._meta = {"coins": 0, "stall_owned": [], "stall_equipped": ""}
	StallScreenActions.refresh(_screen)
	assert_eq(_screen.selected_offer_id(), "title_floor_regular", "有效选中刷新后保留")
	assert_eq(_cta(root).text, "还差 5 金", "CTA 按新余额刷新为还差 5 金")
	assert_true(_cta(root).disabled, "还差禁用")
	## 空商品表：选中清空、CTA 隐藏
	GameAssets._json_cache[OFFERS_PATH] = {}
	StallScreenActions.refresh(_screen)
	assert_eq(_screen.selected_offer_id(), "", "空表选中清空")
	assert_false(_screen._cta_container.visible, "空表隐藏 CTA")
	GameAssets.clear_cache()


func test_offer_pressed_selects_without_buying_and_noops() -> void:
	var root := _build({"coins": 10, "stall_owned": [], "stall_equipped": ""})
	StallScreenActions._on_offer_pressed(_screen, "title_floor_regular")
	assert_eq(_screen.selected_offer_id(), "title_floor_regular", "helper 选中第二件")
	assert_eq(_cta(root).text, "购买 · 5 金", "CTA 变 5 金")
	var meta := GameSave.new().load_meta()
	assert_eq(int(meta.get("coins", 0)), 10, "只选中不扣款")
	assert_eq(meta.get("stall_owned", []), [], "只选中不写 owned")
	## 再点同一件是 no-op（不重建节点也不改选中）
	var card_node := root.find_child("StallOffer_title_floor_regular", true, false)
	assert_not_null(card_node)
	StallScreenActions._on_offer_pressed(_screen, "title_floor_regular")
	assert_eq(_screen.selected_offer_id(), "title_floor_regular")
	assert_eq(root.find_child("StallOffer_title_floor_regular", true, false), card_node, "同件重选不重建卡")
	## 空选中 / 未知 id 的 CTA 按下 no-op
	var toast := root.find_child("StallToast", true, false) as Label
	assert_eq(toast.text, "", "初始 toast 空")
	_screen._selected_id = ""
	StallScreenActions._on_cta_pressed(_screen)
	assert_eq(toast.text, "", "空选中 CTA 无动作")
	_screen._selected_id = "unknown_offer"
	StallScreenActions._on_cta_pressed(_screen)
	assert_eq(toast.text, "", "未知 id CTA 无动作")
	assert_eq(int(GameSave.new().load_meta().get("coins", 0)), 10, "无动作不扣款")


func test_buy_and_equip_flow_host_button_and_helper_direct_parity() -> void:
	var meta := {"coins": 10, "stall_owned": [], "stall_equipped": ""}
	var root_a := _build(meta.duplicate(true))
	_cta(root_a).pressed.emit()
	var snap_a := _snapshot(root_a)
	var store_meta_a := GameSave.new().load_meta()
	## 重置存档，用 helper 直调走一遍
	SaveStore.set_shared(MemorySaveStore.new())
	var root_b := _build(meta.duplicate(true))
	var offer := _offer("title_nap_master")
	StallScreenActions._apply_selected_action(_screen, offer)
	assert_eq(_snapshot(root_b), snap_a, "helper 直调与宿主按钮路径同源")
	assert_eq(GameSave.new().load_meta(), store_meta_a, "存档写结果一致")
	assert_eq(snap_a["balance"], "7", "购买扣 3 金余额即时刷新")
	assert_eq(snap_a["cta"], "佩戴", "CTA 变佩戴")
	assert_eq(snap_a["badge_nap"], "已拥有", "角标变已拥有")
	assert_eq(snap_a["toast"], "购买成功 · 午睡冠军", "购买成功 toast")
	var toast := root_b.find_child("StallToast", true, false) as Label
	assert_almost_eq(toast.modulate.a, 1.0, 0.001, "toast 淡入可见")
	## 再走一次佩戴
	StallScreenActions._apply_selected_action(_screen, offer)
	assert_eq(GameSave.new().stall_equipped(), "title_nap_master", "佩戴写入 equipped")
	assert_eq(_cta(root_b).text, "佩戴中", "CTA 变佩戴中")
	assert_true(_cta(root_b).disabled, "佩戴中禁用")
	assert_eq(_badge_text(root_b, "title_nap_master"), "佩戴中", "角标变佩戴中")
	assert_eq(toast.text, "已佩戴 · 午睡冠军", "佩戴成功 toast")
	## 页面 meta 滞后（显示买得起）但存档余额不足 → stall_buy 失败 → toast 金币不足、不扣款
	SaveStore.set_shared(MemorySaveStore.new())
	var root_c := _build({"coins": 1, "stall_owned": [], "stall_equipped": ""})
	_screen._meta = {"coins": 10, "stall_owned": [], "stall_equipped": ""}
	StallScreenActions._apply_selected_action(_screen, offer)
	assert_eq(int(GameSave.new().load_meta().get("coins", 0)), 1, "买不起不扣款")
	assert_eq(GameSave.new().load_meta().get("stall_owned", []), [], "买不起不写 owned")
	assert_eq(
		(root_c.find_child("StallToast", true, false) as Label).text,
		I18n.t("stall.insufficient"),
		"余额不足 toast"
	)


func test_cta_four_states_text_and_enabled_disabled_styles() -> void:
	var root := _build({"coins": 10, "stall_owned": [], "stall_equipped": ""})
	var offer := _offer("title_nap_master")
	assert_eq(StallScreenActions._cta_text(_screen, "buy", offer), "购买 · 3 金")
	assert_eq(StallScreenActions._cta_text(_screen, "equip", offer), "佩戴")
	assert_eq(StallScreenActions._cta_text(_screen, "equipped", offer), "佩戴中")
	assert_eq(StallScreenActions._cta_text(_screen, "other", offer), "")
	var gradient := root.find_child("StallCtaGradient", true, false) as UiGradientRect
	assert_not_null(gradient, "渐变 CTA 存在")
	assert_eq(gradient.top_color, UiArt.COL_ACCENT_LT, "可用态顶部亮橙")
	assert_eq(gradient.bottom_color, UiArt.COL_ACCENT, "可用态底部橙")
	assert_eq(gradient.shadow_size, 22, "可用态投影 22")
	assert_eq(_cta(root).get_theme_color("font_color"), UiArt.COL_PAPER_HI, "可用态纸白字")
	assert_eq(
		_cta(root).get_theme_color("font_pressed_color"),
		Color(UiArt.COL_PAPER_HI, 0.86),
		"按下字色 0.86 纸白"
	)
	## 还差 N 金 → 禁用样式
	root = _build({"coins": 1, "stall_owned": [], "stall_equipped": ""})
	assert_eq(_cta(root).text, "还差 2 金", "余额不足文案")
	assert_true(_cta(root).disabled, "余额不足禁用")
	gradient = root.find_child("StallCtaGradient", true, false) as UiGradientRect
	assert_eq(gradient.top_color, UiArt.COL_PAPER_MID, "禁用态顶部纸中调")
	assert_eq(gradient.bottom_color, UiArt.COL_PAPER_DEEP, "禁用态底部深纸")
	assert_eq(gradient.shadow_size, 16, "禁用态投影 16")
	assert_eq(_cta(root).get_theme_color("font_color"), Color(UiArt.COL_WOOD_DK, 0.78), "禁用态木深色字")
	## 已拥有未佩戴 → 佩戴（可用）；已佩戴 → 佩戴中（禁用）
	root = _build({"coins": 0, "stall_owned": ["title_nap_master"], "stall_equipped": ""})
	assert_eq(_cta(root).text, "佩戴")
	assert_false(_cta(root).disabled, "佩戴可用")
	assert_eq(
		(root.find_child("StallCtaGradient", true, false) as UiGradientRect).top_color,
		UiArt.COL_ACCENT_LT,
		"佩戴态用可用样式"
	)
	root = _build(
		{"coins": 0, "stall_owned": ["title_nap_master"], "stall_equipped": "title_nap_master"}
	)
	assert_eq(_cta(root).text, "佩戴中")
	assert_true(_cta(root).disabled, "佩戴中禁用")
	assert_eq(
		(root.find_child("StallCtaGradient", true, false) as UiGradientRect).top_color,
		UiArt.COL_PAPER_MID,
		"佩戴中态用禁用样式"
	)


func test_toast_show_timeout_fade_and_null_safe() -> void:
	var root := _build({"coins": 10, "stall_owned": [], "stall_equipped": ""})
	var toast := root.find_child("StallToast", true, false) as Label
	var timer := root.find_child("StallToastTimer", true, false) as Timer
	assert_not_null(toast)
	assert_not_null(timer)
	StallScreenActions._show_toast(_screen, "测试提示")
	assert_eq(toast.text, "测试提示", "toast 文案落值")
	assert_almost_eq(toast.modulate.a, 1.0, 0.001, "toast 重置不透明")
	assert_false(timer.is_stopped(), "toast 计时器启动（HOLD_S）")
	StallScreenActions._on_toast_timeout(_screen)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_lt(toast.modulate.a, 1.0, "超时后开始淡出")
	## null 安全：未建树的裸宿主调用不崩
	var bare := StallScreen.new()
	StallScreenActions._on_toast_timeout(bare)
	StallScreenActions._refresh_balance(bare)
	StallScreenActions._refresh_cta(bare, [])
	assert_true(true, "裸宿主 refresh helper 不崩")
