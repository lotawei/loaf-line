extends GutTest

## view/synergy_popovers.gd（从 view/synergy_bar.gd 原样迁出的详情 / 全览 popover 生命周期与尺寸同步）
## 直测 + SynergyBar 薄委托 / 常量别名 / 源码契约。行为 / 节点名 / 位置尺寸逐字不变。

const BAR_SRC := "res://view/synergy_bar.gd"
const HELPER_SRC := "res://view/synergy_popovers.gd"


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _host(phase: int = RunLoop.Phase.SHOP) -> SynergyBar:
	var parent := Control.new()
	parent.size = Vector2(720.0, 1560.0)
	add_child_autofree(parent)
	var bar := SynergyBar.new()
	bar.setup(parent, _catalog())
	bar._phase = phase
	var active := _entry("laoyoutiao", "老油条", true)
	var near := _entry("nap", "午睡", false)
	var entries: Array = [active, near]
	bar._analysis = {
		"entries": entries,
		"all": entries,
		"by_habit": {"laoyoutiao": active, "nap": near},
	}
	bar._rebuild_bar()
	return bar


func _entry(habit_id: String, name_text: String, active: bool) -> Dictionary:
	return {
		"id": habit_id,
		"name": name_text,
		"blurb": "测试用",
		"state": SynergyModel.STATE_ACTIVE if active else SynergyModel.STATE_NEAR,
		"count": 2 if active else 1,
		"first_need": 2,
		"active_tier": 2 if active else 0,
		"next_tier": 4 if active else 0,
		"tiers":
		[
			{"count": 2, "name": "小憩", "desc": "两只好打盹", "active": active},
			{"count": 4, "name": "酣睡", "desc": "四只睡得香", "active": false},
		],
		"units": ["呼噜棉棉", "猫头鹰歪头"],
	}


func test_open_detail_valid_invalid_and_entry() -> void:
	var bar := _host()
	bar.open_detail("laoyoutiao")
	assert_true(bar.is_detail_open(), "有效 id 打开详情卡")
	assert_eq(bar._detail_id, "laoyoutiao")
	assert_eq(str(bar.detail_entry().get("id", "")), "laoyoutiao")
	assert_true(bar._detail_mask.visible, "遮罩随详情卡显示")
	assert_true(bar._detail_card.visible)
	assert_eq(bar._detail_card.custom_minimum_size.x, SynergyBar.DETAIL_WIDTH)
	assert_true(bar._detail_body.get_child_count() > 0, "详情内容已重建")
	assert_not_null(bar._detail_body.find_child("DetailTitle", true, false), "详情标题节点")
	# 无效 id 不改变当前状态
	bar.open_detail("nope")
	assert_eq(bar._detail_id, "laoyoutiao", "无效 id 不动当前详情")
	assert_true(bar.is_detail_open())
	assert_true(bar.detail_entry().is_empty() == false)


func test_close_detail_and_mask_with_all_open() -> void:
	var bar := _host()
	bar.open_detail("nap")
	bar.close_detail()
	assert_false(bar.is_detail_open(), "close_detail 隐藏详情卡")
	assert_eq(bar._detail_id, "")
	assert_true(bar.detail_entry().is_empty(), "关掉后 detail_entry 为空")
	assert_false(bar._detail_card.visible)
	assert_false(bar._detail_mask.visible, "全览未开时遮罩一并隐藏")
	# 全览开着时 close_detail 不关遮罩
	bar.open_all()
	bar._detail_id = "nap"
	bar._detail_card.visible = true
	bar.close_detail()
	assert_false(bar._detail_card.visible)
	assert_true(bar._detail_mask.visible, "全览开着时遮罩保留")
	bar.close_all()
	assert_false(bar._detail_mask.visible, "close_all 在 detail 已关时隐藏遮罩")
	assert_false(bar.is_all_open())


func test_open_all_and_close_all_toggle_chip_ids() -> void:
	var bar := _host()
	assert_false(bar.is_all_open())
	bar.open_all()
	assert_true(bar.is_all_open(), "open_all 打开全览卡")
	assert_true(bar._detail_mask.visible)
	assert_true(bar._all_card.visible)
	assert_eq(bar.all_chip_ids(), ["laoyoutiao", "nap"], "全览卡列出全部羁绊")
	# open_detail 会先关全览
	bar.open_detail("nap")
	assert_false(bar.is_all_open(), "开详情前关掉全览")
	assert_true(bar.is_detail_open())
	# open_all 会先关详情（遮罩仍显示）
	bar.open_all()
	assert_true(bar.is_all_open())
	assert_false(bar.is_detail_open())
	assert_eq(bar._detail_id, "")
	assert_true(bar._detail_mask.visible)
	bar.close_popovers()
	assert_false(bar.is_all_open())
	assert_false(bar.is_detail_open())
	assert_false(bar._detail_mask.visible)
	# 空 entries 不展开
	bar._analysis = {"entries": [], "all": [], "by_habit": {}}
	bar._rebuild_bar()
	bar.open_all()
	assert_false(bar.is_all_open(), "空 entries 不展开全览")
	bar._all_flow = null
	assert_true(bar.all_chip_ids().is_empty(), "无全览卡内容时返回空数组")


func test_mask_input_closes_popovers_on_press_only() -> void:
	var bar := _host()
	bar.open_detail("laoyoutiao")
	var ev_up := InputEventMouseButton.new()
	ev_up.button_index = MOUSE_BUTTON_LEFT
	ev_up.pressed = false
	bar._on_detail_mask_input(ev_up)
	assert_true(bar.is_detail_open(), "鼠标抬起不关")
	var ev_right := InputEventMouseButton.new()
	ev_right.button_index = MOUSE_BUTTON_RIGHT
	ev_right.pressed = true
	bar._on_detail_mask_input(ev_right)
	assert_true(bar.is_detail_open(), "右键按下不关")
	var ev_down := InputEventMouseButton.new()
	ev_down.button_index = MOUSE_BUTTON_LEFT
	ev_down.pressed = true
	bar._on_detail_mask_input(ev_down)
	assert_false(bar.is_detail_open(), "左键按下关掉详情")
	assert_false(bar._detail_mask.visible)
	# 屏幕触摸按下也关
	bar.open_all()
	var touch := InputEventScreenTouch.new()
	touch.pressed = false
	bar._on_detail_mask_input(touch)
	assert_true(bar.is_all_open(), "触摸抬起不关")
	touch.pressed = true
	bar._on_detail_mask_input(touch)
	assert_false(bar.is_all_open(), "触摸按下关掉全览")


func test_sync_detail_and_all_size_place_below_bar() -> void:
	var shop := _host(RunLoop.Phase.SHOP)
	shop.open_detail("laoyoutiao")
	await get_tree().process_frame
	await get_tree().process_frame
	shop._process(0.0)
	assert_true(shop._detail_card.size.x >= SynergyBar.DETAIL_WIDTH)
	assert_true(shop._detail_card.size.y > 0.0, "详情卡高度按内容自适应")
	var rect: Rect2 = SynergyBar.SHOP_RECT
	assert_almost_eq(
		shop._detail_card.position.y,
		rect.position.y + rect.size.y + SynergyBar.DETAIL_TOP_GAP,
		0.01,
		"详情卡落在 SHOP 顶条下沿 + DETAIL_TOP_GAP"
	)
	assert_almost_eq(
		shop._detail_card.position.x, (720.0 - shop._detail_card.size.x) * 0.5, 0.01, "详情卡水平居中"
	)
	shop.open_all()
	await get_tree().process_frame
	await get_tree().process_frame
	shop._process(0.0)
	assert_eq(shop._all_card.size.x, SynergyBar.ALL_CARD_WIDTH, "全览卡定宽 672")
	assert_true(shop._all_card.size.y > 0.0)
	assert_almost_eq(
		shop._all_card.position.y,
		rect.position.y + rect.size.y + SynergyBar.DETAIL_TOP_GAP,
		0.01,
		"全览卡落在 SHOP 顶条下沿"
	)
	assert_almost_eq(shop._all_card.position.x, (720.0 - SynergyBar.ALL_CARD_WIDTH) * 0.5, 0.01)
	# LINEUP 相位用 LINEUP_RECT 落位
	var lineup := _host(RunLoop.Phase.LINEUP)
	lineup.open_detail("nap")
	await get_tree().process_frame
	await get_tree().process_frame
	lineup._process(0.0)
	var lrect: Rect2 = SynergyBar.LINEUP_RECT
	assert_almost_eq(
		lineup._detail_card.position.y,
		lrect.position.y + lrect.size.y + SynergyBar.DETAIL_TOP_GAP,
		0.01,
		"详情卡落在 LINEUP 顶条下沿"
	)
	# 未打开时 sync 早退不崩
	lineup.close_detail()
	lineup._sync_detail_size()
	lineup._sync_all_size()
	assert_false(lineup.is_detail_open())


func test_thin_delegates_alias_and_source_contract() -> void:
	var bar := _host()
	# 薄委托与 helper 同源
	SynergyPopovers.open_detail(bar, "nap")
	assert_true(bar.is_detail_open())
	assert_eq(bar.is_detail_open(), SynergyPopovers.is_detail_open(bar))
	assert_eq(bar.detail_entry(), SynergyPopovers.detail_entry(bar))
	SynergyPopovers.close_detail(bar)
	assert_eq(bar.is_detail_open(), SynergyPopovers.is_detail_open(bar))
	SynergyPopovers.open_all(bar)
	assert_eq(bar.is_all_open(), SynergyPopovers.is_all_open(bar))
	assert_eq(bar.all_chip_ids(), SynergyPopovers.all_chip_ids(bar))
	SynergyPopovers.close_all(bar)
	assert_eq(bar.is_all_open(), SynergyPopovers.is_all_open(bar))
	SynergyPopovers.open_detail(bar, "nap")
	SynergyPopovers.close_popovers(bar)
	assert_false(bar.is_detail_open())

	var bar_src := FileAccess.get_file_as_string(BAR_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_ne(bar_src, "", "读到 synergy_bar.gd")
	assert_ne(helper_src, "", "读到 synergy_popovers.gd")
	assert_ne(helper_src.find("class_name SynergyPopovers"), -1)
	assert_eq(SynergyBar.DETAIL_TOP_GAP, SynergyPopovers.DETAIL_TOP_GAP)
	assert_eq(SynergyBar.DETAIL_TOP_GAP, 6.0)
	for needle in [
		"SynergyPopovers.open_detail(self, habit_id)",
		"SynergyPopovers.close_detail(self)",
		"SynergyPopovers.open_all(self)",
		"SynergyPopovers.close_all(self)",
		"SynergyPopovers.close_popovers(self)",
		"SynergyPopovers.is_all_open(self)",
		"SynergyPopovers.all_chip_ids(self)",
		"SynergyPopovers.is_detail_open(self)",
		"SynergyPopovers.detail_entry(self)",
		"SynergyPopovers._on_detail_mask_input(self, event)",
		"SynergyPopovers._sync_detail_size(self)",
		"SynergyPopovers._sync_all_size(self)",
	]:
		assert_ne(bar_src.find(needle), -1, "SynergyBar 保留薄委托：%s" % needle)
	assert_ne(
		bar_src.find("const DETAIL_TOP_GAP := SynergyPopovers.DETAIL_TOP_GAP"),
		-1,
		"DETAIL_TOP_GAP 真值迁 helper、宿主留常量别名"
	)
	var bar_lines := bar_src.split("\n").size()
	var helper_lines := helper_src.split("\n").size()
	assert_true(bar_lines <= 320, "synergy_bar.gd 降到 ≤320 行（实际 %d）" % bar_lines)
	assert_true(helper_lines <= 150, "synergy_popovers.gd ≤150 行（实际 %d）" % helper_lines)
	var re := RegEx.new()
	re.compile("(:\\s*SynergyBar\\b|->\\s*SynergyBar\\b|\\bSynergyBar\\.)")
	assert_null(re.search(helper_src), "helper 不反向引用 SynergyBar（避免 class_name 循环）")
	re.compile("(?m)^func ")
	assert_null(re.search(helper_src), "helper 全 static（没有非 static func）")
	var static_count := 0
	for line in helper_src.split("\n"):
		if str(line).begins_with("static func "):
			static_count += 1
	assert_true(static_count >= 12, "helper 承接 12 个 static 入口（实际 %d）" % static_count)
	# 原实现里不该再留 popover 生命周期体
	for gone in [
		"by_habit.has(habit_id)",
		"custom_minimum_size.x = DETAIL_WIDTH",
		"get_combined_minimum_size().y",
		"(720.0 - ALL_CARD_WIDTH)",
		"(720.0 - want.x)",
		"is_queued_for_deletion()",
		"accept_event()",
	]:
		assert_eq(bar_src.find(gone), -1, "popover 实现已全部迁出：%s" % gone)
