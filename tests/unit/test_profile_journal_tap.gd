extends GutTest

## 我的页手记卡可点 → 图鉴「手记」标签（队列 `profile-journal-tap`，与 `home-stat-tap` /
## `home-topbar-tap` / `profile-title-tap` 同一套点击风格）：
## `view/profile_screen_cards.gd:build_journal_card` 的 `ProfileCard_journal` → `mouse_filter=STOP` +
## `gui_input` 走 `ProfileScreenChrome.on_card_tap`（复用 `TitleScreenBar.is_tap_release` 单一判定：
## 左键 / 触摸松开才触发，右键·按下·中键·非指针无效，host null 安全 no-op）→
## `ProfileScreen._on_journal_pressed` → `GameRouter.switch_tab(ROUTE_COLLECTION, {"tab": "journal"})`；
## `view/collection.gd:_on_route_enter(args)` 读 `tab` 参数（未知 / 缺省保持 units）；
## 卡内子节点保持 IGNORE；卡样式 / 坐标 / 节点名 / 文案逐字不变。

const PROFILE_SCENE := "res://view/profile.tscn"
const COLLECTION_SCENE := "res://view/collection.tscn"
const CHROME_SRC := "res://view/profile_screen_chrome.gd"
const CARDS_SRC := "res://view/profile_screen_cards.gd"
const SCREEN_SRC := "res://view/profile_screen.gd"
const COLLECTION_SRC := "res://view/collection.gd"

var _rec: Dictionary = {}
var _screen: ProfileScreen


func before_each() -> void:
	_rec = {}
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	DailyChallenge.override_today("")
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	DailyChallenge.override_today("")
	GameRouter.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _hooks() -> Dictionary:
	return {"meta": {}, "on_back": func() -> void: pass}


func _build(meta: Dictionary = {}) -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var merged := _hooks()
	merged["meta"] = meta
	_screen = ProfileScreen.new()
	var root := _screen.build(host, merged)
	root.visible = true
	_settle(root)
	return root


func _settle(root: Node) -> void:
	for node in root.find_children("CardRiseAnimator", "", true, false):
		var anim := node as UiMotionAnimator
		if anim != null:
			anim.set_process(false)
			anim._process(10.0)
	for node in root.find_children("ValueRoller", "", true, false):
		var roller := node as HomeValueRoller
		if roller != null:
			roller.set_process(false)
			roller._process(10.0)


func _journal_card(root: Node) -> Control:
	return root.find_child("ProfileCard_journal", true, false) as Control


func _mouse(button: int, pressed: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = Vector2(8, 8)
	return ev


func _touch(pressed: bool) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.pressed = pressed
	ev.position = Vector2(8, 8)
	return ev


func test_journal_card_stop_children_ignore_and_baseline() -> void:
	var root := _build({"runs_cleared": 2})
	var card := _journal_card(root)
	assert_not_null(card, "ProfileCard_journal 存在")
	if card == null:
		return
	assert_eq(card.get_class(), "Panel", "手记卡仍是 Panel")
	assert_eq(card.mouse_filter, Control.MOUSE_FILTER_STOP, "手记卡可点（STOP）")
	var child_names := [
		"ProfileSection_journal",
		"ProfileSectionNote_journal",
		"ProfileSectionIconBg_journal",
		"ProfileSectionIcon_journal",
		"ProfileJournalValue",
		"ProfileJournalProgress",
		"ProfileJournalFill",
		"ProfileJournalHint",
	]
	for child_name in child_names:
		var child := root.find_child(str(child_name), true, false) as Control
		assert_not_null(child, "子节点 %s" % str(child_name))
		if child != null:
			assert_eq(child.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s 不吞事件" % str(child_name))
	## 卡样式 / 坐标逐字不变：纸底（无描边）+ (28, 900) 664×204（ux-profile-v2 基线）。
	var sb := (card as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb, "手记卡纸底")
	if sb != null:
		assert_eq(sb.border_width_left + sb.border_width_right, 0, "手记卡无描边")
		assert_eq(sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "手记卡纸底不变")
	assert_eq(card.position, Vector2(28.0, 900.0), "手记卡坐标不变")
	assert_eq(card.size, Vector2(664.0, 204.0), "手记卡 664×204 不变")
	var value := root.find_child("ProfileJournalValue", true, false) as Label
	assert_not_null(value, "ProfileJournalValue 仍在")
	if value != null:
		assert_eq(
			value.text,
			str(ProfileScreen.collect_values({"runs_cleared": 2}).get("journal", "")),
			"分数文案走 profile.journal_fraction 不变"
		)


func test_release_on_journal_card_fires_switch_tab_collection_with_journal_tab() -> void:
	var root := _build({})
	var card := _journal_card(root)
	assert_not_null(card, "profile_journal_card")
	if card == null:
		return
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_COLLECTION, "左键松开 → collection")
	assert_eq(
		GameRouter.route_args_for(GameRouter.ROUTE_COLLECTION).get("tab", ""),
		"journal",
		"带 args tab=journal"
	)
	assert_true(GameRouter.history.is_empty(), "switch_tab 同级 tab 不压历史栈")
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	card.gui_input.emit(_touch(false))
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_COLLECTION, "触摸松开 → collection")
	assert_eq(
		GameRouter.route_args_for(GameRouter.ROUTE_COLLECTION).get("tab", ""),
		"journal",
		"触摸同样带 tab=journal"
	)


func test_press_right_click_and_other_events_do_not_trigger() -> void:
	var root := _build({})
	var card := _journal_card(root)
	assert_not_null(card, "profile_journal_card")
	if card == null:
		return
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, true))
	card.gui_input.emit(_mouse(MOUSE_BUTTON_RIGHT, false))
	card.gui_input.emit(_mouse(MOUSE_BUTTON_MIDDLE, false))
	card.gui_input.emit(_touch(true))
	card.gui_input.emit(InputEventKey.new())
	assert_eq(GameRouter.current_route, "", "按下 / 右键 / 中键 / 触摸按下 / 非指针不切路由")
	assert_true(GameRouter.pending_args.is_empty(), "非触发事件不写 args")


func test_on_card_tap_direct_null_host_and_custom_method() -> void:
	var fake := FakeTapHost.new()
	ProfileScreenChrome.on_card_tap(_mouse(MOUSE_BUTTON_LEFT, false), null, "_on_card")
	ProfileScreenChrome.on_card_tap(_mouse(MOUSE_BUTTON_LEFT, true), fake, "_on_card")
	assert_eq(fake.calls, 0, "host null 安全 no-op / 按下不触发")
	ProfileScreenChrome.on_card_tap(_mouse(MOUSE_BUTTON_LEFT, false), fake, "_on_card")
	assert_eq(fake.calls, 1, "左键松开按 method 名调 host.call")
	ProfileScreenChrome.on_card_tap(_touch(false), fake, "_on_other")
	assert_eq(fake.calls, 1, "method 名决定回调（不误调 _on_card）")
	assert_eq(fake.other, 1, "按 method 名调 _on_other")
	ProfileScreenChrome.on_card_tap(_mouse(MOUSE_BUTTON_LEFT, false), fake, "_missing")
	assert_eq(fake.calls, 1, "未实现的 method 名安全 no-op")
	assert_eq(fake.other, 1, "未知 method 不触发其它回调")
	ProfileScreenChrome.on_card_tap(_touch(false), fake, "_on_card")
	assert_eq(fake.calls, 2, "触摸松开同样触发")


func test_real_collection_route_with_journal_tab_and_unknown_fallback() -> void:
	GameRouter.switch_tab(GameRouter.ROUTE_COLLECTION, {"tab": "journal"})
	var packed := load(COLLECTION_SCENE) as PackedScene
	assert_not_null(packed, "collection.tscn")
	if packed == null:
		return
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	var screen: CollectionScreen = page.get("_screen")
	assert_not_null(screen, "CollectionScreen 已建")
	if screen != null:
		assert_eq(screen.current_tab(), "journal", "args tab=journal 落到手记标签")
	var btn := page.find_child("BtnTab_journal", true, false) as Control
	assert_not_null(btn, "BtnTab_journal")
	if btn != null:
		assert_true(bool(btn.get_meta("tab_active", false)), "BtnTab_journal tab_active")
	var units_btn := page.find_child("BtnTab_units", true, false) as Control
	if units_btn != null:
		assert_false(bool(units_btn.get_meta("tab_active", true)), "BtnTab_units 未选中")
	## locale 切换重建仍保留当前 tab。
	GameEvents.emit(LocalePrefs.EVENT_LOCALE_CHANGED, {})
	await get_tree().process_frame
	var screen2: CollectionScreen = page.get("_screen")
	assert_not_null(screen2, "locale 重建后 CollectionScreen 仍在")
	if screen2 != null:
		assert_eq(screen2.current_tab(), "journal", "locale 重建保留当前 tab")
	page.queue_free()
	await get_tree().process_frame
	## 未知 tab 保持 units。
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	GameRouter.switch_tab(GameRouter.ROUTE_COLLECTION, {"tab": "bogus"})
	var page2: Control = packed.instantiate()
	add_child_autofree(page2)
	await get_tree().process_frame
	var screen3: CollectionScreen = page2.get("_screen")
	assert_not_null(screen3, "第二页 CollectionScreen")
	if screen3 != null:
		assert_eq(screen3.current_tab(), "units", "未知 tab 回落 units")
	page2.queue_free()
	await get_tree().process_frame
	## 无参数保持 units。
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	GameRouter.switch_tab(GameRouter.ROUTE_COLLECTION)
	var page3: Control = packed.instantiate()
	add_child_autofree(page3)
	await get_tree().process_frame
	var screen4: CollectionScreen = page3.get("_screen")
	if screen4 != null:
		assert_eq(screen4.current_tab(), "units", "无参数保持 units")


func test_real_profile_route_page_journal_card_enters_collection() -> void:
	var packed := load(PROFILE_SCENE) as PackedScene
	assert_not_null(packed, "profile.tscn")
	if packed == null:
		return
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	_settle(page)
	var card := page.find_child("ProfileCard_journal", true, false) as Control
	assert_not_null(card, "真实路由页的手记卡")
	if card == null:
		return
	assert_eq(card.mouse_filter, Control.MOUSE_FILTER_STOP, "真实页面手记卡可点")
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_COLLECTION, "真实 profile 页点手记卡进 collection")
	assert_eq(
		GameRouter.route_args_for(GameRouter.ROUTE_COLLECTION).get("tab", ""),
		"journal",
		"带 args tab=journal"
	)
	assert_true(GameRouter.history.is_empty(), "同级 tab 不压历史栈")


func test_source_contract_and_line_budget() -> void:
	var chrome_src := FileAccess.get_file_as_string(CHROME_SRC)
	var cards_src := FileAccess.get_file_as_string(CARDS_SRC)
	var screen_src := FileAccess.get_file_as_string(SCREEN_SRC)
	var collection_src := FileAccess.get_file_as_string(COLLECTION_SRC)
	assert_ne(chrome_src, "", "读 profile_screen_chrome.gd")
	assert_ne(cards_src, "", "读 profile_screen_cards.gd")
	assert_ne(screen_src, "", "读 profile_screen.gd")
	assert_ne(collection_src, "", "读 collection.gd")
	assert_true(chrome_src.find("static func on_card_tap(") >= 0, "chrome 有 on_card_tap")
	assert_true(
		chrome_src.find("TitleScreenBar.is_tap_release") >= 0, "复用 TitleScreenBar.is_tap_release"
	)
	assert_true(chrome_src.find("host.call(method)") >= 0, "调 host.call(method)（动态方法名）")
	assert_true(cards_src.find("MOUSE_FILTER_STOP") >= 0, "cards 手记卡 STOP")
	assert_true(cards_src.find("ProfileScreenChrome.on_card_tap") >= 0, "cards 走统一 on_card_tap")
	assert_true(cards_src.find("_on_journal_pressed") >= 0, "cards 绑定 host._on_journal_pressed")
	assert_true(screen_src.find("func _on_journal_pressed") >= 0, "宿主提供 _on_journal_pressed")
	assert_true(
		screen_src.find('switch_tab(GameRouter.ROUTE_COLLECTION, {"tab": "journal"})') >= 0,
		"_on_journal_pressed 切 collection + tab=journal"
	)
	assert_true(collection_src.find('args.get("tab"') >= 0, "collection 路由读 tab 参数")
	var lines := chrome_src.split("\n")
	while lines.size() > 0 and lines[lines.size() - 1] == "":
		lines.remove_at(lines.size() - 1)
	assert_lte(lines.size(), 470, "profile_screen_chrome.gd ≤470 行锁（实际 %d）" % lines.size())
	var cards_lines := cards_src.split("\n")
	while cards_lines.size() > 0 and cards_lines[cards_lines.size() - 1] == "":
		cards_lines.remove_at(cards_lines.size() - 1)
	assert_lte(
		cards_lines.size(), 280, "profile_screen_cards.gd ≤280 行锁（实际 %d）" % cards_lines.size()
	)
	var screen_lines := screen_src.split("\n")
	while screen_lines.size() > 0 and screen_lines[screen_lines.size() - 1] == "":
		screen_lines.remove_at(screen_lines.size() - 1)
	assert_lte(screen_lines.size(), 260, "profile_screen.gd ≤260 行锁（实际 %d）" % screen_lines.size())
	var chrome_body := chrome_src.replace("ProfileScreenChrome", "")
	assert_true(chrome_body.find("ProfileScreen") < 0, "chrome 不写宿主类名字面量")


class FakeTapHost:
	extends RefCounted
	var calls: int = 0
	var other: int = 0

	func _on_card() -> void:
		calls += 1

	func _on_other() -> void:
		other += 1
