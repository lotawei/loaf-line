extends GutTest

## 首页顶栏两枚纸胶囊可点跳转（队列 `home-topbar-tap`，与 `home-stat-tap` 同一套点击风格）：
## `view/title_screen_bar.gd:build_top_bar` 的 `HomeCoinPill` → `on_stall`、`HomeProfilePill` → `on_profile`；
## 左键 / 触摸松开才触发，右键 / 按下 / 中键 / 非指针事件不触发；子节点保持 IGNORE 不吞事件；
## 胶囊样式 / 坐标 / 尺寸 / 节点名逐字不变（三件 64 高布局不动）。

const APP_SHELL := preload("res://view/app_shell.tscn")
const BAR_SRC := "res://view/title_screen_bar.gd"

var _rec: Dictionary = {}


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
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()


func _hooks() -> Dictionary:
	return {
		"on_start": func() -> void: _rec["start"] = int(_rec.get("start", 0)) + 1,
		"on_profile": func() -> void: _rec["profile"] = int(_rec.get("profile", 0)) + 1,
		"on_stall": func() -> void: _rec["stall"] = int(_rec.get("stall", 0)) + 1,
		"on_collection": func() -> void: _rec["collection"] = int(_rec.get("collection", 0)) + 1,
	}


func _title(hooks: Dictionary = {}) -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var root := TitleScreen.new().build(host, _hooks() if hooks.is_empty() else hooks, {})
	root.visible = true
	return root


func _pill(root: Node, name: String) -> Control:
	return root.find_child(name, true, false) as Control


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


func test_pills_stop_mouse_and_children_ignore() -> void:
	var title := _title()
	for name in ["HomeCoinPill", "HomeProfilePill"]:
		var pill := _pill(title, name)
		assert_not_null(pill, name)
		if pill == null:
			continue
		assert_eq(pill.get_class(), "Panel", "%s 仍是 Panel" % name)
		assert_eq(pill.mouse_filter, Control.MOUSE_FILTER_STOP, "%s 可点（STOP）" % name)
	for child_name in [
		"HomeTopBar",
		"HomeTopRight",
		"HomeAvatar",
		"HomeAvatarIcon",
		"HomeLevelLabel",
		"HomeCoinIcon",
		"HomeCoinsLabel",
	]:
		var child := title.find_child(child_name, true, false) as Control
		assert_not_null(child, "子节点 %s" % child_name)
		if child != null:
			assert_eq(child.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s 不吞事件" % child_name)


func test_release_on_each_pill_fires_mapped_hook() -> void:
	var title := _title()
	var mapping := {"HomeCoinPill": "stall", "HomeProfilePill": "profile"}
	for name in mapping:
		var pill := _pill(title, str(name))
		assert_not_null(pill, name)
		if pill == null:
			continue
		var key := str(mapping[name])
		pill.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
		assert_eq(int(_rec.get(key, 0)), 1, "%s 左键松开 → hooks.%s" % [name, key])
		_rec.erase(key)
		pill.gui_input.emit(_touch(false))
		assert_eq(int(_rec.get(key, 0)), 1, "%s 触摸松开 → hooks.%s" % [name, key])
		_rec.erase(key)
	assert_eq(int(_rec.get("profile", 0)), 0, "金币胶囊只触发 on_stall")
	assert_eq(int(_rec.get("stall", 0)), 0, "头像胶囊只触发 on_profile")
	assert_false(_rec.has("start"), "点胶囊不触发开始冒险")


func test_press_right_click_and_other_events_do_not_trigger() -> void:
	var title := _title()
	for name in ["HomeCoinPill", "HomeProfilePill"]:
		var pill := _pill(title, str(name))
		assert_not_null(pill, name)
		if pill == null:
			continue
		pill.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, true))
		pill.gui_input.emit(_mouse(MOUSE_BUTTON_RIGHT, false))
		pill.gui_input.emit(_mouse(MOUSE_BUTTON_MIDDLE, false))
		pill.gui_input.emit(_touch(true))
		pill.gui_input.emit(InputEventKey.new())
	assert_false(_rec.has("stall"), "金币胶囊按下/右键/中键/触摸按下/非指针不触发")
	assert_false(_rec.has("profile"), "头像胶囊按下/右键/中键/触摸按下/非指针不触发")


func test_missing_hooks_are_safe_noop() -> void:
	var title := _title({"on_start": func() -> void: pass})
	for name in ["HomeCoinPill", "HomeProfilePill"]:
		var pill := _pill(title, str(name))
		assert_not_null(pill, str(name))
		if pill != null:
			pill.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_false(_rec.has("stall"), "未注册 on_stall 不报错也不触发")
	assert_false(_rec.has("profile"), "未注册 on_profile 不报错也不触发")
	var bare := _title({})
	var coin := _pill(bare, "HomeCoinPill")
	if coin != null:
		coin.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_true(true, "裸 TitleScreen 点胶囊不崩")


func test_pill_styles_positions_and_names_unchanged() -> void:
	var title := _title()
	var top_bar := _pill(title, "HomeTopBar")
	assert_not_null(top_bar, "HomeTopBar")
	if top_bar != null:
		assert_eq(top_bar.get_global_rect().position, Vector2(28, 44), "顶栏 (28,44) 不变")
		assert_eq(top_bar.size, Vector2(664, 72), "顶栏 664×72 不变")
	for name in ["HomeCoinPill", "HomeProfilePill"]:
		var pill := _pill(title, name)
		assert_not_null(pill, name)
		if pill == null:
			continue
		var sb := (pill as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(sb, "%s 纸胶囊样式" % name)
		if sb != null:
			assert_eq(sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.90), "%s 纸底 PILL_ALPHA 不变" % name)
			assert_eq(sb.corner_radius_top_left, 32, "%s 圆角 32 不变" % name)
			assert_eq(sb.shadow_size, 12, "%s 柔影 12 不变" % name)
			assert_eq(sb.shadow_offset, Vector2(0, 4), "%s 柔影偏移不变" % name)
			assert_eq(sb.border_width_left + sb.border_width_right, 0, "%s 无描边" % name)
		assert_eq(pill.size.y, 64.0, "%s 64 高不变" % name)
	var settings := _pill(title, "BtnSettings")
	assert_not_null(settings, "BtnSettings")
	if settings != null:
		assert_eq(settings.size, Vector2(64, 64), "设置圆钮 64×64 不变")


func test_app_shell_pills_enter_stall_and_profile() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	var hooks: Dictionary = shell._title_screen._hooks
	assert_eq(hooks.get("on_stall"), shell._on_open_stall, "title hooks 仍接 on_stall")
	assert_eq(hooks.get("on_profile"), shell._on_open_profile, "title hooks 仍接 on_profile")
	var coin := shell._title.find_child("HomeCoinPill", true, false) as Control
	assert_not_null(coin, "AppShell 标题页金币胶囊")
	if coin == null:
		return
	coin.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	await get_tree().process_frame
	assert_eq(GameRouter.current_route, "stall", "点金币胶囊切到 stall 路由")
	GameRouter.reset_for_tests()
	var profile_pill := shell._title.find_child("HomeProfilePill", true, false) as Control
	assert_not_null(profile_pill, "AppShell 标题页头像胶囊")
	if profile_pill == null:
		return
	profile_pill.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	await get_tree().process_frame
	assert_eq(GameRouter.current_route, "profile", "点头像胶囊切到 profile 路由")


func test_source_contract_and_line_budget() -> void:
	var src := FileAccess.get_file_as_string(BAR_SRC)
	assert_ne(src, "", "读 title_screen_bar.gd")
	assert_eq(src.count("MOUSE_FILTER_STOP"), 2, "只有两枚胶囊 STOP")
	assert_true(src.find("on_pill_gui_input") >= 0, "有 on_pill_gui_input 处理")
	assert_true(src.find("is_tap_release") >= 0, "有 is_tap_release 判定")
	assert_true(src.find('"on_stall"') >= 0, "金币胶囊 → on_stall")
	assert_true(src.find('"on_profile"') >= 0, "头像胶囊 → on_profile")
	assert_true(src.find("hooks_callback") >= 0, "走 host.hooks_callback")
	assert_lte(src.split("\n").size(), 360, "title_screen_bar.gd 行数 ≤360 锁")
