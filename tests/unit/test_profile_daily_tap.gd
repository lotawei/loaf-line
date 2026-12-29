extends GutTest

## 我的页每日挑战卡可点 → 首页今日挑战入口（队列 `profile-daily-tap`，与 `profile-journal-tap` /
## `profile-title-tap` / `home-stat-tap` 同一套点击风格）：
## `view/profile_screen_cards.gd:build_daily_card` 的 `ProfileCard_daily` → `mouse_filter=STOP` +
## `gui_input` 走 `ProfileScreenChrome.on_card_tap`（复用 `TitleScreenBar.is_tap_release` 单一判定：
## 左键 / 触摸松开才触发，右键·按下·中键·非指针无效，host null 安全 no-op）→
## `ProfileScreen._on_daily_pressed`：优先 `_hooks.on_daily`，否则
## `GameRouter.switch_tab(ROUTE_MAIN, {"action": "daily"})`；
## `view/app_shell.gd:_ready` 在 `_show_title()` 后调 `AppShellRunWiring.apply_route_action(self, route_args)`
## （`action == "daily"` → `on_open_daily_challenge(host)` 进带队人每日挑战流程，其它 no-op）；
## 卡内子节点保持 IGNORE；卡样式 / 坐标 / 节点名 / 文案逐字不变。

const PROFILE_SCENE := "res://view/profile.tscn"
const APP_SHELL := preload("res://view/app_shell.tscn")
const CHROME_SRC := "res://view/profile_screen_chrome.gd"
const CARDS_SRC := "res://view/profile_screen_cards.gd"
const SCREEN_SRC := "res://view/profile_screen.gd"
const WIRING_SRC := "res://view/app_shell_run_wiring.gd"
const SHELL_SRC := "res://view/app_shell.gd"

var _screen: ProfileScreen
var _daily_hook_calls: int = 0


func before_each() -> void:
	_daily_hook_calls = 0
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


func _build(meta: Dictionary = {}, hooks: Dictionary = {}) -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var merged := {"meta": meta, "on_back": func() -> void: pass}
	for key in hooks:
		merged[key] = hooks[key]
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


func _daily_card(root: Node) -> Control:
	return root.find_child("ProfileCard_daily", true, false) as Control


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


func test_daily_card_stop_children_ignore_and_baseline() -> void:
	var root := _build({"daily_best": {}})
	var card := _daily_card(root)
	assert_not_null(card, "ProfileCard_daily 存在")
	if card == null:
		return
	assert_eq(card.get_class(), "Panel", "每日挑战卡仍是 Panel")
	assert_eq(card.mouse_filter, Control.MOUSE_FILTER_STOP, "每日挑战卡可点（STOP）")
	var child_names := [
		"ProfileSection_daily",
		"ProfileSectionNote_daily",
		"ProfileSectionIconBg_daily",
		"ProfileSectionIcon_daily",
		"ProfileDailyStreakStrip",
		"ProfileDailyStreakIcon",
		"ProfileDailyStreakLabel",
	]
	for child_name in child_names:
		var child := root.find_child(str(child_name), true, false) as Control
		assert_not_null(child, "子节点 %s" % str(child_name))
		if child != null:
			assert_eq(child.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s 不吞事件" % str(child_name))
	## 卡样式 / 坐标逐字不变：纸底（无描边）+ (28, 580) 664×300（ux-profile-v2 基线）。
	var sb := (card as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb, "每日挑战卡纸底")
	if sb != null:
		assert_eq(sb.border_width_left + sb.border_width_right, 0, "每日挑战卡无描边")
		assert_eq(sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "每日挑战卡纸底不变")
	assert_eq(card.position, Vector2(28.0, 580.0), "每日挑战卡坐标不变")
	assert_eq(card.size, Vector2(664.0, 300.0), "每日挑战卡 664×300 不变")
	var strip := root.find_child("ProfileDailyStreakStrip", true, false) as Control
	assert_not_null(strip, "连签条仍在")
	if strip != null:
		assert_eq(strip.mouse_filter, Control.MOUSE_FILTER_IGNORE, "连签条不吞事件")


func test_release_on_daily_card_switches_main_with_action_daily() -> void:
	var root := _build({})
	var card := _daily_card(root)
	assert_not_null(card, "profile_daily_card")
	if card == null:
		return
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_MAIN, "左键松开 → main")
	assert_eq(
		GameRouter.route_args_for(GameRouter.ROUTE_MAIN).get("action", ""),
		"daily",
		"带 args action=daily"
	)
	assert_true(GameRouter.history.is_empty(), "switch_tab 同级 tab 不压历史栈")
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	card.gui_input.emit(_touch(false))
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_MAIN, "触摸松开 → main")
	assert_eq(
		GameRouter.route_args_for(GameRouter.ROUTE_MAIN).get("action", ""),
		"daily",
		"触摸同样带 action=daily"
	)


func test_daily_hook_takes_priority_over_route_switch() -> void:
	var root := _build(
		{},
		{
			"on_daily": func() -> void: _daily_hook_calls += 1,
		}
	)
	var card := _daily_card(root)
	assert_not_null(card, "profile_daily_card")
	if card == null:
		return
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(_daily_hook_calls, 1, "有 hooks.on_daily 时优先走 hook")
	assert_eq(GameRouter.current_route, "", "有 hook 时不切路由")
	assert_true(GameRouter.pending_args.is_empty(), "有 hook 时不写 args")
	card.gui_input.emit(_touch(false))
	assert_eq(_daily_hook_calls, 2, "触摸松开同样触发 hook")


func test_press_right_click_and_other_events_do_not_trigger() -> void:
	var root := _build({})
	var card := _daily_card(root)
	assert_not_null(card, "profile_daily_card")
	if card == null:
		return
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, true))
	card.gui_input.emit(_mouse(MOUSE_BUTTON_RIGHT, false))
	card.gui_input.emit(_mouse(MOUSE_BUTTON_MIDDLE, false))
	card.gui_input.emit(_touch(true))
	card.gui_input.emit(InputEventKey.new())
	assert_eq(GameRouter.current_route, "", "按下 / 右键 / 中键 / 触摸按下 / 非指针不切路由")
	assert_true(GameRouter.pending_args.is_empty(), "非触发事件不写 args")
	assert_eq(_daily_hook_calls, 0, "非触发事件不调 hook")


func test_apply_route_action_daily_and_noop() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	assert_true(shell.is_on_title(), "外壳初始在标题页")
	AppShellRunWiring.apply_route_action(shell, {})
	assert_true(shell.is_on_title(), "空 args 不动标题页")
	assert_false(shell._daily_mode, "空 args 不开每日模式")
	AppShellRunWiring.apply_route_action(shell, {"action": "bogus"})
	assert_true(shell.is_on_title(), "未知 action 安全 no-op")
	assert_false(shell._daily_mode, "未知 action 不开每日模式")
	AppShellRunWiring.apply_route_action(shell, {"action": "daily"})
	assert_true(shell.is_on_leader(), "action=daily 直接进带队人页")
	assert_true(shell._daily_mode, "进每日挑战模式（选完带队人直接按当日 seed 开局）")
	assert_false(shell._title.visible, "标题页隐藏")
	shell.queue_free()
	await get_tree().process_frame


func test_real_app_shell_route_args_daily_opens_leader_flow() -> void:
	GameRouter.switch_tab(GameRouter.ROUTE_MAIN, {"action": "daily"})
	assert_true(GameRouter.history.is_empty(), "switch_tab 不压历史栈")
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "带 action=daily 进入 main 直接落到带队人页")
	assert_true(shell._daily_mode, "每日挑战模式已开")
	shell.queue_free()
	await get_tree().process_frame
	## 无 action 参数：保持标题页。
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	var shell2: Node = APP_SHELL.instantiate()
	add_child_autofree(shell2)
	await get_tree().process_frame
	assert_true(shell2.is_on_title(), "无参数进入 main 仍是标题页")
	assert_false(shell2._daily_mode, "无参数不开每日模式")
	shell2.queue_free()
	await get_tree().process_frame


func test_real_profile_route_page_daily_card_enters_main_action() -> void:
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	GameRouter.switch_tab(GameRouter.ROUTE_PROFILE)
	var packed := load(PROFILE_SCENE) as PackedScene
	assert_not_null(packed, "profile.tscn")
	if packed == null:
		return
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	_settle(page)
	var card := page.find_child("ProfileCard_daily", true, false) as Control
	assert_not_null(card, "真实路由页的每日挑战卡")
	if card == null:
		return
	assert_eq(card.mouse_filter, Control.MOUSE_FILTER_STOP, "真实页面每日挑战卡可点")
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_MAIN, "真实 profile 页点每日卡进 main")
	assert_eq(
		GameRouter.route_args_for(GameRouter.ROUTE_MAIN).get("action", ""),
		"daily",
		"带 args action=daily"
	)
	assert_true(GameRouter.history.is_empty(), "同级 tab 不压历史栈")


func test_source_contract_and_line_budget() -> void:
	var chrome_src := FileAccess.get_file_as_string(CHROME_SRC)
	var cards_src := FileAccess.get_file_as_string(CARDS_SRC)
	var screen_src := FileAccess.get_file_as_string(SCREEN_SRC)
	var wiring_src := FileAccess.get_file_as_string(WIRING_SRC)
	var shell_src := FileAccess.get_file_as_string(SHELL_SRC)
	assert_ne(chrome_src, "", "读 profile_screen_chrome.gd")
	assert_ne(cards_src, "", "读 profile_screen_cards.gd")
	assert_ne(screen_src, "", "读 profile_screen.gd")
	assert_ne(wiring_src, "", "读 app_shell_run_wiring.gd")
	assert_ne(shell_src, "", "读 app_shell.gd")
	assert_true(chrome_src.find("static func on_card_tap(") >= 0, "chrome 有 on_card_tap")
	assert_true(
		chrome_src.find("TitleScreenBar.is_tap_release") >= 0, "复用 TitleScreenBar.is_tap_release"
	)
	assert_true(cards_src.find("ProfileScreenChrome.on_card_tap") >= 0, "cards 走统一 on_card_tap")
	assert_true(cards_src.find("_on_daily_pressed") >= 0, "cards 绑定 host._on_daily_pressed")
	assert_eq(cards_src.count("MOUSE_FILTER_STOP"), 3, "战绩卡 + 手记卡 + 每日挑战卡三处 STOP")
	assert_true(screen_src.find("func _on_daily_pressed") >= 0, "宿主提供 _on_daily_pressed")
	assert_true(
		screen_src.find('_hooks.get("on_daily"') >= 0, "_on_daily_pressed 优先 hooks.on_daily"
	)
	assert_true(
		screen_src.find('switch_tab(GameRouter.ROUTE_MAIN, {"action": "daily"})') >= 0,
		"无 hook 时切 main + action=daily"
	)
	assert_true(
		wiring_src.find("static func apply_route_action(") >= 0, "wiring 有 apply_route_action"
	)
	assert_true(wiring_src.find('args.get("action", "")') >= 0, "apply_route_action 读 args.action")
	assert_true(
		wiring_src.find("on_open_daily_challenge(host)") >= 0,
		"action=daily 走 on_open_daily_challenge"
	)
	assert_true(
		shell_src.find("AppShellRunWiring.apply_route_action(self, route_args)") >= 0,
		"app_shell._ready 在 _show_title 后调 apply_route_action"
	)
	var show_title_at := shell_src.find("_show_title()")
	var apply_at := shell_src.find("AppShellRunWiring.apply_route_action(self, route_args)")
	assert_true(
		show_title_at >= 0 and apply_at > show_title_at, "apply_route_action 在 _show_title 之后"
	)
	var chrome_lines := chrome_src.split("\n")
	while chrome_lines.size() > 0 and chrome_lines[chrome_lines.size() - 1] == "":
		chrome_lines.remove_at(chrome_lines.size() - 1)
	assert_lte(
		chrome_lines.size(), 470, "profile_screen_chrome.gd ≤470 行锁（实际 %d）" % chrome_lines.size()
	)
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
	var shell_lines := shell_src.split("\n")
	while shell_lines.size() > 0 and shell_lines[shell_lines.size() - 1] == "":
		shell_lines.remove_at(shell_lines.size() - 1)
	assert_lte(shell_lines.size(), 520, "app_shell.gd ≤520 行锁（实际 %d）" % shell_lines.size())
	var chrome_body := chrome_src.replace("ProfileScreenChrome", "")
	assert_true(chrome_body.find("ProfileScreen") < 0, "chrome 不写宿主类名字面量")
