extends GutTest

## 我的页三张称号牌可点 → 摊位页（队列 `profile-title-tap`，与 `home-stat-tap` / `home-topbar-tap` 同一套点击风格）：
## `view/profile_screen_parts.gd:build_title_tile` 的 `ProfileTitleTile_<id>` → `mouse_filter=STOP` +
## `gui_input` 左键 / 触摸松开才触发（复用 `TitleScreenBar.is_tap_release` 单一判定）→
## host `ProfileScreen._on_title_tile_pressed`：优先 `_hooks.on_stall`，否则 `GameRouter.switch_tab(ROUTE_STALL)`；
## 右键 / 按下 / 中键 / 非指针事件不触发；子节点保持 IGNORE 不吞事件；三态样式 / 坐标 / 节点名逐字不变。

const PROFILE_SCENE := "res://view/profile.tscn"
const PARTS_SRC := "res://view/profile_screen_parts.gd"
const SCREEN_SRC := "res://view/profile_screen.gd"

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


func _hooks(with_stall: bool = true) -> Dictionary:
	var hooks := {"meta": {}, "on_back": func() -> void: pass}
	if with_stall:
		hooks["on_stall"] = func() -> void: _rec["stall"] = int(_rec.get("stall", 0)) + 1
	return hooks


func _build(hooks: Dictionary = {}, meta: Dictionary = {}) -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var merged := hooks.duplicate()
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


func _tile(root: Node, offer_id: String) -> Control:
	return root.find_child("ProfileTitleTile_%s" % offer_id, true, false) as Control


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


func _worn_meta() -> Dictionary:
	return {
		"coins": 20,
		"stall_owned": ["title_nap_master", "title_floor_regular"],
		"stall_equipped": "title_nap_master",
	}


func test_tiles_stop_mouse_and_children_ignore() -> void:
	var root := _build(_hooks(), _worn_meta())
	var offers := StallOffers.offers()
	assert_eq(offers.size(), 3, "三张称号牌")
	for offer in offers:
		var oid := str((offer as Dictionary).get("id", ""))
		var tile := _tile(root, oid)
		assert_not_null(tile, "ProfileTitleTile_%s 存在" % oid)
		if tile == null:
			continue
		assert_eq(tile.get_class(), "Panel", "称号牌仍是 Panel")
		assert_eq(tile.mouse_filter, Control.MOUSE_FILTER_STOP, "%s 可点（STOP）" % oid)
		for prefix in ["ProfileTitleTileIcon_", "ProfileTitleTileState_", "ProfileTitleTileName_"]:
			var child := root.find_child("%s%s" % [prefix, oid], true, false) as Control
			assert_not_null(child, "子节点 %s%s" % [prefix, oid])
			if child != null:
				assert_eq(
					child.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s%s 不吞事件" % [prefix, oid]
				)


func test_release_on_each_tile_fires_on_stall_hook() -> void:
	var root := _build(_hooks(), _worn_meta())
	for offer in StallOffers.offers():
		var oid := str((offer as Dictionary).get("id", ""))
		var tile := _tile(root, oid)
		assert_not_null(tile, oid)
		if tile == null:
			continue
		_rec.erase("stall")
		tile.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
		assert_eq(int(_rec.get("stall", 0)), 1, "%s 左键松开 → hooks.on_stall" % oid)
		_rec.erase("stall")
		tile.gui_input.emit(_touch(false))
		assert_eq(int(_rec.get("stall", 0)), 1, "%s 触摸松开 → hooks.on_stall" % oid)
	assert_false(_rec.has("start"), "点称号牌不触发其它 hook")


func test_press_right_click_and_other_events_do_not_trigger() -> void:
	var root := _build(_hooks(), _worn_meta())
	for offer in StallOffers.offers():
		var oid := str((offer as Dictionary).get("id", ""))
		var tile := _tile(root, oid)
		assert_not_null(tile, oid)
		if tile == null:
			continue
		tile.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, true))
		tile.gui_input.emit(_mouse(MOUSE_BUTTON_RIGHT, false))
		tile.gui_input.emit(_mouse(MOUSE_BUTTON_MIDDLE, false))
		tile.gui_input.emit(_touch(true))
		tile.gui_input.emit(InputEventKey.new())
	assert_false(_rec.has("stall"), "按下 / 右键 / 中键 / 触摸按下 / 非指针不触发")
	assert_eq(GameRouter.current_route, "", "非触发事件也不切路由")


func test_missing_hook_falls_back_to_switch_tab_stall() -> void:
	var root := _build(_hooks(false), _worn_meta())
	var tile := _tile(root, "title_nap_master")
	assert_not_null(tile, "profile_title_tile")
	if tile == null:
		return
	tile.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_STALL, "缺 on_stall 回落 switch_tab(stall)")
	assert_true(GameRouter.history.is_empty(), "switch_tab 是同级 tab 不压历史栈")
	assert_false(_rec.has("stall"), "没调 hook")


func test_tile_three_states_styles_and_geometry_unchanged() -> void:
	var root := _build(_hooks(), _worn_meta())
	var expected := {
		"title_nap_master": "equipped",
		"title_floor_regular": "owned",
		"title_shop_legend": "locked",
	}
	var rects: Array = []
	for oid in expected:
		var tile := _tile(root, str(oid))
		assert_not_null(tile, str(oid))
		if tile == null:
			continue
		rects.append(tile.get_global_rect())
		var sb := (tile as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(sb, "%s 纸底" % oid)
		if sb != null:
			assert_eq(sb.border_width_left + sb.border_width_right, 0, "%s 无描边" % oid)
			if str(expected[oid]) == "equipped":
				assert_eq(sb.bg_color, Color("ffe3cc"), "已佩戴暖橙纸底不变")
			elif str(expected[oid]) == "owned":
				assert_eq(sb.bg_color, Color(UiArt.COL_PAPER_MID, 0.5), "已拥有纸中调不变")
			else:
				assert_eq(sb.bg_color, Color(UiArt.COL_PAPER_MID, 0.33), "未解锁淡纸不变")
		assert_eq(tile.size.y, 100.0, "%s 牌高 100 不变" % oid)
		var state_label := root.find_child("ProfileTitleTileState_%s" % oid, true, false) as Label
		assert_not_null(state_label, "%s 状态字" % oid)
		if state_label != null:
			var key := "profile.title_%s" % str(expected[oid])
			assert_eq(state_label.text, I18n.t(key), "%s 状态文案走 %s" % [oid, key])
	for i in range(1, rects.size()):
		var a: Rect2 = rects[i - 1]
		var b: Rect2 = rects[i]
		assert_gt(b.position.x, a.position.x, "三张牌横排不重叠")
		assert_eq(b.position.y, a.position.y, "三张牌同排等高")
	var titles := root.find_child("ProfileCard_titles", true, false) as Control
	var hint := root.find_child("ProfileTitlesHint", true, false) as Label
	assert_not_null(titles, "称号卡仍在")
	assert_not_null(hint, "ProfileTitlesHint 仍在")
	if hint != null:
		assert_eq(hint.text, I18n.t("profile.titles_hint"), "提示文案走 profile.titles_hint 不变")


func test_real_profile_route_page_tile_enters_stall() -> void:
	var save := GameSave.new()
	var meta: Dictionary = save.load_meta()
	meta["stall_owned"] = ["title_nap_master"]
	meta["stall_equipped"] = "title_nap_master"
	save.save_meta(meta)
	var packed := load(PROFILE_SCENE) as PackedScene
	assert_not_null(packed, "profile.tscn")
	if packed == null:
		return
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	_settle(page)
	var tile := page.find_child("ProfileTitleTile_title_nap_master", true, false) as Control
	assert_not_null(tile, "真实路由页的称号牌")
	if tile == null:
		return
	assert_eq(tile.mouse_filter, Control.MOUSE_FILTER_STOP, "真实页面称号牌可点")
	tile.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_STALL, "真实 profile 页点称号牌进 stall")


func test_source_contract_and_line_budget() -> void:
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	var screen_src := FileAccess.get_file_as_string(SCREEN_SRC)
	assert_ne(parts_src, "", "读 profile_screen_parts.gd")
	assert_ne(screen_src, "", "读 profile_screen.gd")
	assert_true(parts_src.find("on_title_tile_gui_input") >= 0, "parts 有 on_title_tile_gui_input")
	assert_true(
		parts_src.find("TitleScreenBar.is_tap_release") >= 0, "复用 TitleScreenBar.is_tap_release"
	)
	assert_true(
		parts_src.find("_on_title_tile_pressed") >= 0, "parts 调 host._on_title_tile_pressed"
	)
	assert_true(screen_src.find("func _on_title_tile_pressed") >= 0, "宿主提供 _on_title_tile_pressed")
	assert_true(screen_src.find("switch_tab(GameRouter.ROUTE_STALL)") >= 0, "回落到 switch_tab(stall)")
	var lines := parts_src.split("\n")
	while lines.size() > 0 and lines[lines.size() - 1] == "":
		lines.remove_at(lines.size() - 1)
	assert_lte(lines.size(), 470, "profile_screen_parts.gd ≤470 行锁（实际 %d）" % lines.size())
