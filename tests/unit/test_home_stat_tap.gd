extends GutTest

## 首页三张统计卡可点跳转（队列 `home-stat-tap`）：
## `view/title_screen_main.gd:build_stats` 的 `HomeStatCard_<id>` 左键 / 触摸松开才触发
## → `on_card_gui_input` → `host.hooks_callback(key)()`；键映射 wins→on_profile、
## codex→on_collection、deepest→on_stage_select（`view/app_shell_pages.gd` title hooks 补接线）。
## 右键 / 按下不触发；子节点保持 MOUSE_FILTER_IGNORE 不吞事件；卡片样式 / 坐标 / 节点名逐字不变。

const APP_SHELL := preload("res://view/app_shell.tscn")
const MAIN_SRC := "res://view/title_screen_main.gd"
const PAGES_SRC := "res://view/app_shell_pages.gd"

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
		"on_collection": func() -> void: _rec["collection"] = int(_rec.get("collection", 0)) + 1,
		"on_stage_select":
		func() -> void: _rec["stage_select"] = int(_rec.get("stage_select", 0)) + 1,
	}


func _title(hooks: Dictionary = {}) -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var root := TitleScreen.new().build(host, _hooks() if hooks.is_empty() else hooks, {})
	root.visible = true
	return root


func _card(root: Node, id: String) -> Control:
	return root.find_child("HomeStatCard_%s" % id, true, false) as Control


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


func test_stat_cards_stop_mouse_and_children_ignore() -> void:
	var title := _title()
	for id in ["wins", "codex", "deepest"]:
		var card := _card(title, id)
		assert_not_null(card, "统计卡 %s" % id)
		if card == null:
			continue
		assert_eq(card.get_class(), "Panel", "%s 仍是 Panel" % id)
		assert_eq(card.mouse_filter, Control.MOUSE_FILTER_STOP, "%s 可点（STOP）" % id)
		for child_name in [
			"HomeStatTop_%s" % id,
			"HomeStatCaption_%s" % id,
			"HomeStatIconBg_%s" % id,
			"HomeStatIcon_%s" % id,
			"HomeStatValue_%s" % id,
		]:
			var child := title.find_child(child_name, true, false) as Control
			assert_not_null(child, "子节点 %s" % child_name)
			if child != null:
				assert_eq(child.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s 不吞事件" % child_name)


func test_release_on_each_card_fires_mapped_hook() -> void:
	var title := _title()
	var mapping := {
		"wins": "profile",
		"codex": "collection",
		"deepest": "stage_select",
	}
	for id in mapping:
		var card := _card(title, str(id))
		assert_not_null(card, "统计卡 %s" % id)
		if card == null:
			continue
		var key := str(mapping[id])
		card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
		assert_eq(int(_rec.get(key, 0)), 1, "%s 左键松开 → hooks.%s" % [id, key])
		_rec.erase(key)
		card.gui_input.emit(_touch(false))
		assert_eq(int(_rec.get(key, 0)), 1, "%s 触摸松开 → hooks.%s" % [id, key])
		_rec.erase(key)
	assert_eq(int(_rec.get("profile", 0)), 0, "wins 卡只触发 on_profile")
	assert_false(_rec.has("start"), "点统计卡不触发开始冒险")


func test_press_right_click_and_other_events_do_not_trigger() -> void:
	var title := _title()
	var card := _card(title, "wins")
	assert_not_null(card, "统计卡 wins")
	if card == null:
		return
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, true))
	assert_false(_rec.has("profile"), "左键按下不触发（松手才算点击）")
	card.gui_input.emit(_mouse(MOUSE_BUTTON_RIGHT, false))
	assert_false(_rec.has("profile"), "右键松开不触发")
	card.gui_input.emit(_mouse(MOUSE_BUTTON_MIDDLE, false))
	assert_false(_rec.has("profile"), "中键松开不触发")
	card.gui_input.emit(_touch(true))
	assert_false(_rec.has("profile"), "触摸按下不触发")
	card.gui_input.emit(InputEventKey.new())
	assert_false(_rec.has("profile"), "非指针事件不触发")


func test_missing_hooks_are_safe_noop() -> void:
	var title := _title({"on_start": func() -> void: pass})
	var card := _card(title, "deepest")
	assert_not_null(card, "统计卡 deepest")
	if card == null:
		return
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_false(_rec.has("stage_select"), "未注册 hook 不报错也不触发")
	## 空 hook 字典（直接单测 TitleScreen 不传全 hooks）同样安全。
	var bare := _title({})
	var codex_card := _card(bare, "codex")
	if codex_card != null:
		codex_card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_true(true, "裸 TitleScreen 点统计卡不崩")


func test_card_styles_and_names_unchanged() -> void:
	var title := _title()
	var card := _card(title, "wins")
	assert_not_null(card, "统计卡 wins")
	if card == null:
		return
	var sb := (card as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb)
	if sb != null:
		assert_eq(sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.92), "纸底不变")
		assert_eq(sb.corner_radius_top_left, 26, "圆角 26 不变")
		assert_eq(sb.shadow_size, 14, "柔影 14 不变")
		assert_eq(sb.shadow_offset, Vector2(0, 6))
		assert_eq(sb.border_width_left + sb.border_width_right, 0, "无描边")
	var rect: Rect2 = card.get_global_rect()
	assert_eq(rect.position.y, 1274.0, "统计条 y=1274 不变")
	assert_eq(rect.size.y, 100.0, "卡高 100 不变")


func test_app_shell_wires_on_stage_select_hook() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	var hooks: Dictionary = shell._title_screen._hooks
	assert_eq(
		hooks.get("on_stage_select"), shell._show_stage_select, "title hooks 接 on_stage_select"
	)
	assert_eq(hooks.get("on_profile"), shell._on_open_profile, "wins 仍走 on_profile")
	assert_eq(hooks.get("on_collection"), shell._on_open_collection, "codex 仍走 on_collection")
	var card := _card(shell._title, "deepest")
	assert_not_null(card, "AppShell 标题页 deepest 统计卡")
	if card == null:
		return
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	await get_tree().process_frame
	assert_false(shell._title.visible, "点最深统计卡后标题页隐藏")
	assert_true(shell._stage_select.visible, "点最深统计卡进入选关页")
	assert_true(shell.is_on_stage_select(), "is_on_stage_select 成立")


func test_source_contract_mapping_and_wiring() -> void:
	var main_src := FileAccess.get_file_as_string(MAIN_SRC)
	var pages_src := FileAccess.get_file_as_string(PAGES_SRC)
	assert_ne(main_src, "", "读 title_screen_main.gd")
	assert_ne(pages_src, "", "读 app_shell_pages.gd")
	assert_eq(main_src.count("MOUSE_FILTER_STOP"), 1, "统计卡只有一处 STOP")
	assert_true(main_src.find("on_card_gui_input") >= 0, "有 on_card_gui_input 处理")
	assert_true(main_src.find("is_tap_release") >= 0, "有 is_tap_release 判定")
	assert_true(main_src.find("hooks_callback") >= 0, "走 host.hooks_callback")
	assert_true(main_src.find('"on_profile"') >= 0, "wins → on_profile")
	assert_true(main_src.find('"on_collection"') >= 0, "codex → on_collection")
	assert_true(main_src.find('"on_stage_select"') >= 0, "deepest → on_stage_select")
	assert_true(
		pages_src.find('"on_stage_select": host._show_stage_select') >= 0,
		"app_shell_pages title hooks 增 on_stage_select"
	)
