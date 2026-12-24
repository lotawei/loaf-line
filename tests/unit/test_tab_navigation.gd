extends GutTest

## tab 导航回归：底部 HomeTabBar 四个同级 tab（首页/图鉴/摊位/我的）与图鉴内部分段 tab
## 反复切换后的「点击目标 ↔ 实际页面/内容」必须一致，且不靠历史栈 back() 碰运气。


func before_each() -> void:
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	GameAssets.clear_cache()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StoryCopy.reset()


func after_each() -> void:
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	GameAssets.clear_cache()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	StoryCopy.reset()


func _host() -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	return host


func test_switch_tab_sets_route_without_touching_history() -> void:
	var events: Array = []
	var handle := GameEvents.subscribe(
		&"route_changed", func(payload: Dictionary) -> void: events.append(payload.duplicate(true))
	)
	GameRouter.to_scene(GameRouter.ROUTE_COLLECTION)  # 首次导航：历史仍空
	GameRouter.to_scene(GameRouter.ROUTE_PROFILE)  # 子页式导航：压入 collection
	assert_eq(GameRouter.history, ["collection"] as Array[String])
	for route in [
		GameRouter.ROUTE_STALL,
		GameRouter.ROUTE_COLLECTION,
		GameRouter.ROUTE_MAIN,
		GameRouter.ROUTE_PROFILE,
	]:
		assert_eq(GameRouter.switch_tab(route), OK)
		assert_eq(GameRouter.current_route, route)
		assert_eq(GameRouter.history, ["collection"] as Array[String], "同级 tab 不压历史栈")
	assert_eq(events[events.size() - 1]["via"], "switch_tab")
	GameEvents.unsubscribe(handle)


func test_home_tab_lands_on_main_after_many_tab_hops() -> void:
	## 复现原 bug：图鉴 → 我的 → 摊位 来回跳后，点「首页」曾 back() 到上一个 tab。
	var host := _host()
	var screen := ProfileScreen.new()
	var root := screen.build(host, {"meta": {}, "on_back": func() -> void: pass})
	root.visible = true
	var bar := root.find_child("HomeTabBar", true, false) as HomeTabBar
	assert_not_null(bar)
	if bar == null:
		return
	for i in 6:
		(bar.find_child("Tab_collection", true, false) as Button).pressed.emit()
		assert_eq(GameRouter.current_route, "collection")
		GameRouter.to_scene(GameRouter.ROUTE_PROFILE)  # 模拟切到我的页后的路由状态
		(bar.find_child("Tab_store", true, false) as Button).pressed.emit()
		assert_eq(GameRouter.current_route, "stall")
		GameRouter.to_scene(GameRouter.ROUTE_PROFILE)
	(bar.find_child("Tab_house", true, false) as Button).pressed.emit()
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_MAIN, "点首页 tab 必须直达 main")
	(bar.find_child("Tab_house", true, false) as Button).pressed.emit()
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_MAIN, "重复点首页 tab 仍留在 main")


func test_home_tab_on_collection_and_stall_routes_main() -> void:
	for screen_kind in ["collection", "stall"]:
		GameRouter.reset_for_tests()
		GameRouter.scene_switch_enabled = false
		var host := _host()
		var root: Control
		if screen_kind == "collection":
			root = CollectionScreen.new().build(host, {"meta": {}, "on_back": func() -> void: pass})
		else:
			root = StallScreen.new().build(host, {"meta": {}, "on_back": func() -> void: pass})
		root.visible = true
		GameRouter.to_scene(GameRouter.ROUTE_COLLECTION)
		GameRouter.to_scene(GameRouter.ROUTE_STALL)
		var bar := root.find_child("HomeTabBar", true, false) as HomeTabBar
		assert_not_null(bar, screen_kind)
		if bar != null:
			(bar.find_child("Tab_house", true, false) as Button).pressed.emit()
		assert_eq(GameRouter.current_route, GameRouter.ROUTE_MAIN, "%s 首页 tab 回 main" % screen_kind)


func test_collection_inner_tabs_stay_in_sync_after_repeated_switches() -> void:
	var host := _host()
	var screen := CollectionScreen.new()
	var root := screen.build(host, {"meta": {}, "on_back": func() -> void: pass})
	root.visible = true
	var sequence := [
		"items",
		"habits",
		"journal",
		"units",
		"items",
		"units",
		"journal",
		"items",
		"habits",
		"units",
		"journal",
		"habits",
		"units",
		"items",
	]
	for tab in sequence:
		var btn := root.find_child("BtnTab_%s" % tab, true, false) as Button
		assert_not_null(btn, tab)
		btn.pressed.emit()
		assert_eq(screen.current_tab(), tab, "current_tab")
		match tab:
			"units":
				assert_not_null(root.find_child("CodexUnitsPage", true, false), "units 内容")
				assert_null(root.find_child("ItemCard_bandage", true, false), "units 不应残留饰品")
			"items":
				assert_not_null(root.find_child("ItemCard_bandage", true, false), "items 内容")
				assert_null(root.find_child("CodexUnitsPage", true, false), "items 不应残留轮播")
			"habits":
				assert_not_null(root.find_child("HabitCard_nap", true, false), "habits 内容")
				assert_null(root.find_child("ItemCard_bandage", true, false), "habits 不应残留饰品")
			"journal":
				assert_not_null(
					root.find_child("JournalCard_first_clear", true, false), "journal 内容"
				)
				assert_null(root.find_child("HabitCard_nap", true, false), "journal 不应残留羁绊")
		for tab_id in CollectionScreen.TABS:
			var b := root.find_child("BtnTab_%s" % tab_id, true, false) as Button
			assert_eq(
				bool(b.get_meta("tab_active", false)),
				tab_id == tab,
				"高亮 %s 与当前 tab %s 对应" % [tab_id, tab]
			)
