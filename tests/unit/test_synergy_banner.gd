extends GutTest

## view/synergy_banner.gd（从 view/synergy_bar.gd 原样迁出的首次凑成横幅：公告 / 队列 / 摆位 / 倒计时淡出）
## 直测 + SynergyBar 薄委托 / 常量别名 / 源码契约。行为 / 文案 / 节点名 / 淡出逐字不变。

const BAR_SRC := "res://view/synergy_bar.gd"
const BANNER_SRC := "res://view/synergy_banner.gd"


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _host() -> SynergyBar:
	var parent := Control.new()
	add_child_autofree(parent)
	var bar := SynergyBar.new()
	bar.setup(parent, _catalog())
	bar._phase = RunLoop.Phase.SHOP
	return bar


func _entry(
	habit_id: String, name_text: String, active_tier: int, desc: String = "测试用档位说明"
) -> Dictionary:
	var active := active_tier >= 2
	return {
		"id": habit_id,
		"name": name_text,
		"blurb": "测试用",
		"state": SynergyModel.STATE_ACTIVE if active else SynergyModel.STATE_NEAR,
		"count": 2 if active else 1,
		"first_need": 2,
		"active_tier": active_tier,
		"next_tier": 4 if active else 0,
		"tiers": [{"count": 2, "name": "小憩", "desc": desc, "active": active}],
		"units": [name_text],
	}


func _analysis(entries: Array) -> Dictionary:
	var by_habit := {}
	for e in entries:
		by_habit[str((e as Dictionary).get("id", ""))] = e
	return {"entries": entries, "all": entries, "by_habit": by_habit}


func test_announce_first_completion_once_with_banner_copy() -> void:
	var bar := _host()
	var near := _entry("nap", "午睡", 0)
	bar._analysis = _analysis([near])
	bar._announce_new()
	assert_false(bar.is_banner_active(), "只有 1 只（未到首档）不弹横幅")
	assert_eq(bar.pending_banner_count(), 0)
	assert_eq(int(bar._prev_active.get("nap", -1)), 0)

	var active := _entry("laoyoutiao", "老油条", 2, "老油条两只就耍滑")
	bar._analysis = _analysis([active])
	bar._announce_new()
	assert_true(bar.is_banner_active(), "首次凑成 2 档立刻播横幅")
	assert_eq(bar.pending_banner_count(), 0, "队列里那条已被取出播放")
	assert_true(bool(bar._announced.get("laoyoutiao", false)), "记下已提示")
	assert_eq(int(bar._prev_active.get("laoyoutiao", -1)), 2)
	var text := bar.banner_text()
	assert_eq(text, I18n.t("synergy.banner", {"name": "老油条", "count": 2, "desc": "老油条两只就耍滑"}))
	assert_true(text.find("老油条 2 生效") >= 0, "横幅带名字与档位：%s" % text)
	assert_true(text.find("老油条两只就耍滑") >= 0, "横幅带 data desc")
	assert_almost_eq(bar._banner_left, SynergyBar.BANNER_HOLD_SEC, 0.001)
	var wrap: CenterContainer = bar._banner_wrap
	assert_true(wrap.visible)
	assert_eq(bar._banner_id, "laoyoutiao")

	# 同状态重复冲刷新不重复排队 / 不重弹
	bar._announce_new()
	assert_eq(bar.pending_banner_count(), 0)
	assert_almost_eq(bar._banner_left, SynergyBar.BANNER_HOLD_SEC, 0.001, "重复刷新不重置倒计时")
	assert_eq(bar.banner_text(), text)

	bar.reset_announcements()
	assert_true(bar._announced.is_empty())
	assert_true(bar._prev_active.is_empty())


func test_queue_plays_in_order_then_fades_out_to_hidden() -> void:
	var bar := _host()
	var first := _entry("nap", "午睡", 2, "午睡两只")
	var second := _entry("laoyoutiao", "老油条", 2, "老油条两只")
	bar._analysis = _analysis([first, second])
	bar._announce_new()
	# 第一条立刻播，第二条排队
	assert_true(bar.is_banner_active())
	assert_eq(bar.pending_banner_count(), 1)
	assert_true(bar.banner_text().find("午睡 2 生效") >= 0)
	assert_eq(bar._banner_id, "nap")
	var row: HBoxContainer = bar._banner_row
	var dot_count := 0
	for child in row.get_children():
		if child != bar._banner_label:
			dot_count += 1
	assert_eq(dot_count, 1, "左侧随羁绊换色小圆标只有一个")
	assert_eq(row.get_child(row.get_child_count() - 1), bar._banner_label, "小圆标在文字左侧")

	# 倒计时到期自动播下一条
	SynergyBanner.tick(bar, SynergyBar.BANNER_HOLD_SEC + 0.01)
	assert_true(bar.is_banner_active())
	assert_eq(bar.pending_banner_count(), 0)
	assert_eq(bar._banner_id, "laoyoutiao")
	assert_true(bar.banner_text().find("老油条 2 生效") >= 0)
	assert_almost_eq(bar._banner_left, SynergyBar.BANNER_HOLD_SEC, 0.001, "下一条从满倒计时开始")
	dot_count = 0
	for child in row.get_children():
		if child != bar._banner_label:
			dot_count += 1
	assert_eq(dot_count, 1, "换羁绊时旧圆标清掉重建")

	# 淡出：末段 BANNER_FADE_SEC 内按剩余时间线性降 alpha
	bar._banner_left = SynergyBar.BANNER_FADE_SEC
	SynergyBanner.tick(bar, SynergyBar.BANNER_FADE_SEC * 0.25)
	assert_almost_eq((bar._banner_wrap as CenterContainer).modulate.a, 0.75, 0.001)

	# 归零且队列空 → 隐藏、清 id、modulate 归位
	SynergyBanner.tick(bar, SynergyBar.BANNER_FADE_SEC)
	assert_false(bar.is_banner_active())
	assert_eq(bar.pending_banner_count(), 0)
	assert_eq(bar._banner_id, "")
	assert_false((bar._banner_wrap as CenterContainer).visible)
	assert_eq((bar._banner_wrap as CenterContainer).modulate, Color(1.0, 1.0, 1.0, 1.0))
	assert_eq(bar.banner_text(), "")

	# 横幅摆位：SHOP 落在顶条下沿 +6，宽 696 高 64
	assert_eq(
		bar._banner_wrap.position,
		Vector2(12.0, SynergyBar.SHOP_RECT.position.y + SynergyBar.SHOP_RECT.size.y + 6.0)
	)
	assert_eq(bar._banner_wrap.size, Vector2(696.0, SynergyBar.BANNER_HEIGHT))
	assert_eq(SynergyBar.BANNER_HOLD_SEC, SynergyBanner.BANNER_HOLD_SEC)
	assert_eq(SynergyBar.BANNER_FADE_SEC, SynergyBanner.BANNER_FADE_SEC)
	assert_eq(SynergyBar.BANNER_HEIGHT, SynergyBanner.BANNER_HEIGHT)


func test_phase_layout_clears_away_and_replaces_in_battle() -> void:
	var bar := _host()
	var first := _entry("nap", "午睡", 2)
	var second := _entry("laoyoutiao", "老油条", 2)
	bar._analysis = _analysis([first, second])
	bar._announce_new()
	assert_true(bar.is_banner_active())
	assert_eq(bar.pending_banner_count(), 1)

	# 非 SHOP/LINEUP/BATTLE：隐藏并清队列
	bar._phase = RunLoop.Phase.SETTLE
	bar._apply_phase_layout(RunLoop.Phase.SETTLE)
	assert_false((bar._banner_wrap as CenterContainer).visible)
	assert_false(bar.is_banner_active())
	assert_eq(bar.pending_banner_count(), 0)
	assert_almost_eq(bar._banner_left, 0.0, 0.0001)
	assert_eq(bar._banner_id, "")
	assert_false(bar._bar_panel.visible)

	# BATTLE 且有倒计时：重新显示并摆到「双方羁绊」条下沿 +6（条占 98~138）
	bar._phase = RunLoop.Phase.BATTLE
	bar._banner_left = SynergyBar.BANNER_HOLD_SEC
	bar._banner_id = "nap"
	bar._apply_phase_layout(RunLoop.Phase.BATTLE)
	assert_true((bar._banner_wrap as CenterContainer).visible)
	var battle_top: float = (
		RunDemoLayout.BATTLE_SYNERGY_RECT.position.y
		+ RunDemoLayout.BATTLE_SYNERGY_RECT.size.y
		+ 6.0
	)
	assert_eq(bar._banner_wrap.position, Vector2(12.0, battle_top))
	assert_eq(bar._banner_wrap.size, Vector2(696.0, SynergyBar.BANNER_HEIGHT))
	assert_false(bar._bar_panel.visible, "BATTLE 不显示顶条")

	# LINEUP：顶条显示、横幅落在 LINEUP_RECT 下沿 +6
	bar._phase = RunLoop.Phase.LINEUP
	bar._apply_phase_layout(RunLoop.Phase.LINEUP)
	assert_true(bar._bar_panel.visible)
	var rect: Rect2 = SynergyBar.LINEUP_RECT
	assert_eq(bar._banner_wrap.position, Vector2(12.0, rect.position.y + rect.size.y + 6.0))
	assert_eq(bar._bar_panel.position, rect.position)
	assert_eq(bar._bar_panel.size, rect.size)

	# BATTLE 但倒计时已结束：不重摆也不显示
	bar._phase = RunLoop.Phase.BATTLE
	bar._banner_left = 0.0
	(bar._banner_wrap as CenterContainer).visible = false
	bar._apply_phase_layout(RunLoop.Phase.BATTLE)
	assert_false((bar._banner_wrap as CenterContainer).visible)


func test_process_delegate_ticks_banner_and_keeps_detail_sync() -> void:
	var bar := _host()
	var active := _entry("laoyoutiao", "老油条", 2)
	bar._analysis = _analysis([active])
	bar._announce_new()
	assert_true(bar.is_banner_active())

	# 宿主 _process 走 SynergyBanner.tick：倒计时继续推进
	bar._process(0.5)
	assert_almost_eq(bar._banner_left, SynergyBar.BANNER_HOLD_SEC - 0.5, 0.001)
	bar._process(SynergyBar.BANNER_HOLD_SEC + 1.0)
	assert_false(bar.is_banner_active(), "倒计时归零后自动收掉")

	# 详情卡同步不受影响：开详情后 _process 仍校准卡片尺寸与落位
	bar.open_detail("laoyoutiao")
	assert_true(bar.is_detail_open())
	await get_tree().process_frame
	await get_tree().process_frame
	bar._process(0.0)
	assert_true((bar._detail_card as PanelContainer).visible)
	assert_true((bar._detail_card as PanelContainer).size.x >= SynergyBar.DETAIL_WIDTH)
	assert_true((bar._detail_card as PanelContainer).size.y > 0.0, "详情卡高度按内容自适应")
	var rect: Rect2 = bar._bar_rect()
	assert_almost_eq(
		(bar._detail_card as PanelContainer).position.y,
		rect.position.y + rect.size.y + SynergyBar.DETAIL_TOP_GAP,
		0.01
	)
	assert_almost_eq(
		(bar._detail_card as PanelContainer).position.x,
		(720.0 - (bar._detail_card as PanelContainer).size.x) * 0.5,
		0.01
	)
	# 无横幅时 _process 不崩、不误开横幅
	bar._process(0.1)
	assert_false(bar.is_banner_active())
	assert_eq(bar.pending_banner_count(), 0)


func test_thin_delegates_alias_and_source_contract() -> void:
	var bar := _host()
	var entry := _entry("laoyoutiao", "老油条", 2, "老油条两只")
	bar._analysis = _analysis([entry])
	assert_eq(SynergyBar.BANNER_HOLD_SEC, 3.0)
	assert_eq(SynergyBar.BANNER_FADE_SEC, 0.45)
	assert_eq(SynergyBar.BANNER_HEIGHT, 64.0)

	# 薄委托同源：_enqueue_banner / is_banner_active / banner_text / pending_banner_count
	bar._enqueue_banner(entry)
	assert_true(SynergyBanner.is_active(bar))
	assert_eq(bar.is_banner_active(), SynergyBanner.is_active(bar))
	assert_eq(bar.banner_text(), SynergyBanner.banner_text(bar))
	assert_eq(bar.pending_banner_count(), SynergyBanner.pending_count(bar))
	assert_almost_eq(bar._banner_left, SynergyBanner.BANNER_HOLD_SEC, 0.001)
	# _place_banner 薄委托
	bar._phase = RunLoop.Phase.LINEUP
	bar._place_banner()
	var rect: Rect2 = SynergyBar.LINEUP_RECT
	assert_eq(bar._banner_wrap.position, Vector2(12.0, rect.position.y + rect.size.y + 6.0))
	# _show_next_banner 薄委托（空队列收掉）
	bar._banner_queue.clear()
	bar._show_next_banner()
	assert_false(bar.is_banner_active())
	assert_eq(bar._banner_id, "")
	# _announce_new 薄委托 + reset_announcements 薄委托
	bar._prev_active.clear()
	bar._announced.clear()
	bar._analysis = _analysis([entry])
	bar._announce_new()
	assert_true(bool(bar._announced.get("laoyoutiao", false)))
	assert_true(bar.is_banner_active())
	bar.reset_announcements()
	assert_true(bar._announced.is_empty())
	assert_true(bar._prev_active.is_empty())

	var bar_src := FileAccess.get_file_as_string(BAR_SRC)
	var helper_src := FileAccess.get_file_as_string(BANNER_SRC)
	assert_ne(bar_src, "")
	assert_ne(helper_src, "")
	assert_ne(helper_src.find("class_name SynergyBanner"), -1)
	for needle in [
		"SynergyBanner.announce(self)",
		"SynergyBanner.enqueue(self, entry)",
		"SynergyBanner.show_next(self)",
		"SynergyBanner.place(self)",
		"SynergyBanner.tick(self, delta)",
		"SynergyBanner.is_active(self)",
		"SynergyBanner.banner_text(self)",
		"SynergyBanner.pending_count(self)",
		"SynergyBanner.reset_announcements(self)",
	]:
		assert_ne(bar_src.find(needle), -1, "SynergyBar 保留薄委托：%s" % needle)
	var view_src := FileAccess.get_file_as_string("res://view/synergy_bar_view.gd")
	assert_ne(view_src, "", "读到 synergy_bar_view.gd")
	assert_ne(
		view_src.find("SynergyBanner.apply_phase_layout(host, phase, show_bar)"),
		-1,
		"相位布局迁到 SynergyBarView 后仍调 SynergyBanner.apply_phase_layout"
	)
	assert_ne(
		bar_src.find("SynergyBarView.apply_phase_layout(self, phase)"), -1, "SynergyBar 相位布局薄委托"
	)
	for alias in [
		"const BANNER_HOLD_SEC := SynergyBanner.BANNER_HOLD_SEC",
		"const BANNER_FADE_SEC := SynergyBanner.BANNER_FADE_SEC",
		"const BANNER_HEIGHT := SynergyBanner.BANNER_HEIGHT",
	]:
		assert_ne(bar_src.find(alias), -1, "常量别名：%s" % alias)
	var bar_lines := bar_src.split("\n").size()
	var helper_lines := helper_src.split("\n").size()
	assert_true(bar_lines <= 380, "synergy_bar.gd 降到 ≤380 行（实际 %d）" % bar_lines)
	assert_true(helper_lines <= 170, "synergy_banner.gd ≤170 行（实际 %d）" % helper_lines)
	var re := RegEx.new()
	re.compile("(:\\s*SynergyBar\\b|->\\s*SynergyBar\\b|\\bSynergyBar\\.)")
	assert_null(re.search(helper_src), "helper 不反向引用 SynergyBar（避免 class_name 循环）")
	re.compile("(?m)^func ")
	assert_null(re.search(helper_src), "helper 全 static（没有非 static func）")
	var static_count := 0
	for line in helper_src.split("\n"):
		if str(line).begins_with("static func "):
			static_count += 1
	assert_true(static_count >= 10, "helper 承接 10 个 static 入口（实际 %d）" % static_count)
	# 原实现里不该再留横幅队列/淡出体
	for gone in [
		"synergy.banner",
		"HabitBadge",
		"pop_front",
		"_banner_queue.append",
		"_banner_left -= delta",
		"_banner_wrap.position ="
	]:
		assert_eq(bar_src.find(gone), -1, "横幅实现已全部迁出：%s" % gone)
