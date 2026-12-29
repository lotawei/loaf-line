extends GutTest

## 我的页战绩卡可点 → 选关页（队列 `profile-battle-tap`，与 `profile-daily-tap` /
## `profile-journal-tap` / `profile-title-tap` / `home-stat-tap` 同一套点击风格）：
## `view/profile_screen_cards.gd:build_battle_card` 的 `ProfileCard_battle` → `mouse_filter=STOP` +
## `gui_input` 走 `ProfileScreenChrome.on_card_tap`（复用 `TitleScreenBar.is_tap_release` 单一判定：
## 左键 / 触摸松开才触发，按下·右键·中键·非指针无效，host null 安全 no-op）→
## `ProfileScreen._on_battle_pressed`：优先 `_hooks.on_stage_select`（与首页「最深回合」统计卡
## 同目的地），否则 `GameRouter.to_scene(ROUTE_STAGE_SELECT)`（层级页压历史栈，back 回我的页）；
## 卡内子节点保持 IGNORE；卡样式 / 坐标 (28,168) 664×392 / 节点名 / 文案逐字不变。

const PROFILE_SCENE := "res://view/profile.tscn"
const CHROME_SRC := "res://view/profile_screen_chrome.gd"
const CARDS_SRC := "res://view/profile_screen_cards.gd"
const SCREEN_SRC := "res://view/profile_screen.gd"

var _screen: ProfileScreen
var _stage_hook_calls: int = 0


func before_each() -> void:
	_stage_hook_calls = 0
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


func _battle_card(root: Node) -> Control:
	return root.find_child("ProfileCard_battle", true, false) as Control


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


func test_battle_card_stop_children_ignore_and_baseline() -> void:
	var root := _build({})
	var card := _battle_card(root)
	assert_not_null(card, "ProfileCard_battle 存在")
	if card == null:
		return
	assert_eq(card.get_class(), "Panel", "战绩卡仍是 Panel")
	assert_eq(card.mouse_filter, Control.MOUSE_FILTER_STOP, "战绩卡可点（STOP）")
	var child_names := [
		"ProfileSection_battle",
		"ProfileSectionNote_battle",
		"ProfileSectionIconBg_battle",
		"ProfileSectionIcon_battle",
	]
	for key in ["runs_cleared", "runs_lost", "runs_started", "best_round"]:
		child_names.append("ProfileTile_%s" % key)
		child_names.append("ProfileStatLabel_%s" % key)
		child_names.append("ProfileStat_%s" % key)
	for child_name in child_names:
		var child := root.find_child(str(child_name), true, false) as Control
		assert_not_null(child, "子节点 %s" % str(child_name))
		if child != null:
			assert_eq(child.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s 不吞事件" % str(child_name))
	## 卡样式 / 坐标逐字不变：纸底（无描边）+ (28, 168) 664×392（ux-refresh v2 基线）。
	var sb := (card as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb, "战绩卡纸底")
	if sb != null:
		assert_eq(sb.border_width_left + sb.border_width_right, 0, "战绩卡无描边")
		assert_eq(sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "战绩卡纸底不变")
	assert_eq(card.position, Vector2(28.0, 168.0), "战绩卡坐标不变")
	assert_eq(card.size, Vector2(664.0, 392.0), "战绩卡 664×392 不变")


func test_release_on_battle_card_opens_stage_select_and_pushes_history() -> void:
	var root := _build({})
	var card := _battle_card(root)
	assert_not_null(card, "ProfileCard_battle")
	if card == null:
		return
	GameRouter.switch_tab(GameRouter.ROUTE_PROFILE)
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_PROFILE, "先在我的页")
	assert_true(GameRouter.history.is_empty(), "switch_tab 进我的页不压栈")
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_STAGE_SELECT, "左键松开 → 选关页")
	assert_eq(GameRouter.history, ["profile"] as Array[String], "层级页压入我的页")
	## back() 回我的页（入口闭环：我的页 → 选关页 → back 回我的页）。
	GameRouter.back()
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_PROFILE, "back 回我的页")
	card.gui_input.emit(_touch(false))
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_STAGE_SELECT, "触摸松开 → 选关页")
	assert_eq(GameRouter.history, ["profile"] as Array[String], "触摸同样压栈")


func test_stage_select_hook_takes_priority_over_route_switch() -> void:
	var root := _build(
		{},
		{
			"on_stage_select": func() -> void: _stage_hook_calls += 1,
		}
	)
	var card := _battle_card(root)
	assert_not_null(card, "ProfileCard_battle")
	if card == null:
		return
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(_stage_hook_calls, 1, "有 hooks.on_stage_select 时优先走 hook")
	assert_eq(GameRouter.current_route, "", "有 hook 时不切路由")
	assert_true(GameRouter.history.is_empty(), "有 hook 时不压栈")
	card.gui_input.emit(_touch(false))
	assert_eq(_stage_hook_calls, 2, "触摸松开同样触发 hook")
	## 非 Callable hook 安全回落路由。
	var root2 := _build({}, {"on_stage_select": "bogus"})
	var card2 := _battle_card(root2)
	if card2 != null:
		card2.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
		assert_eq(GameRouter.current_route, GameRouter.ROUTE_STAGE_SELECT, "坏 hook 回落 to_scene")


func test_press_right_click_and_other_events_do_not_trigger() -> void:
	var root := _build({})
	var card := _battle_card(root)
	assert_not_null(card, "ProfileCard_battle")
	if card == null:
		return
	GameRouter.switch_tab(GameRouter.ROUTE_PROFILE)
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, true))
	card.gui_input.emit(_mouse(MOUSE_BUTTON_RIGHT, false))
	card.gui_input.emit(_mouse(MOUSE_BUTTON_MIDDLE, false))
	card.gui_input.emit(_touch(true))
	card.gui_input.emit(InputEventKey.new())
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_PROFILE, "按下 / 右键 / 中键 / 触摸按下 / 非指针不切路由")
	assert_true(GameRouter.history.is_empty(), "非触发事件不压栈")
	assert_eq(_stage_hook_calls, 0, "非触发事件不调 hook")


func test_real_profile_route_page_battle_card_enters_stage_select() -> void:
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
	var card := page.find_child("ProfileCard_battle", true, false) as Control
	assert_not_null(card, "真实路由页的战绩卡")
	if card == null:
		return
	assert_eq(card.mouse_filter, Control.MOUSE_FILTER_STOP, "真实页面战绩卡可点")
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_STAGE_SELECT, "真实 profile 页点战绩卡进选关页")
	assert_eq(GameRouter.history, ["profile"] as Array[String], "压入我的页，back 可回")


func test_source_contract_and_line_budget() -> void:
	var chrome_src := FileAccess.get_file_as_string(CHROME_SRC)
	var cards_src := FileAccess.get_file_as_string(CARDS_SRC)
	var screen_src := FileAccess.get_file_as_string(SCREEN_SRC)
	assert_ne(chrome_src, "", "读 profile_screen_chrome.gd")
	assert_ne(cards_src, "", "读 profile_screen_cards.gd")
	assert_ne(screen_src, "", "读 profile_screen.gd")
	assert_true(chrome_src.find("static func on_card_tap(") >= 0, "chrome 有 on_card_tap")
	assert_true(
		chrome_src.find("TitleScreenBar.is_tap_release") >= 0, "复用 TitleScreenBar.is_tap_release"
	)
	assert_true(cards_src.find("ProfileScreenChrome.on_card_tap") >= 0, "cards 走统一 on_card_tap")
	assert_true(cards_src.find("_on_battle_pressed") >= 0, "cards 绑定 host._on_battle_pressed")
	assert_eq(cards_src.count("MOUSE_FILTER_STOP"), 3, "战绩卡 + 手记卡 + 每日挑战卡三处 STOP")
	assert_true(screen_src.find("func _on_battle_pressed") >= 0, "宿主提供 _on_battle_pressed")
	assert_true(
		screen_src.find('_hooks.get("on_stage_select"') >= 0,
		"_on_battle_pressed 优先 hooks.on_stage_select"
	)
	assert_true(
		screen_src.find("GameRouter.to_scene(GameRouter.ROUTE_STAGE_SELECT)") >= 0,
		"无 hook 时 to_scene 选关页（层级页压栈）"
	)
	assert_true(screen_src.find("_on_stage_select_hook") < 0, "不新增独立 hook 名")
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
		cards_lines.size(), 290, "profile_screen_cards.gd ≤290 行锁（实际 %d）" % cards_lines.size()
	)
	var screen_lines := screen_src.split("\n")
	while screen_lines.size() > 0 and screen_lines[screen_lines.size() - 1] == "":
		screen_lines.remove_at(screen_lines.size() - 1)
	assert_lte(screen_lines.size(), 260, "profile_screen.gd ≤260 行锁（实际 %d）" % screen_lines.size())
