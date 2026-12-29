extends GutTest

## 英文界面残留硬编码中文收口（队列 `i18n-residual-view-copy`）：
## 羁绊条（SynergyBar 标题/详情/进度/横幅）、货架卡价格与已售、前后排标记、
## 倒地/装死气泡、图鉴手记锁定进度（UnlockTable）、StoryOverlay 跳过/继续/出发/提示、
## RunBattleAwards 称号棋名（units.name 覆写）、事件 battle_notice 与开战提示模板。
## zh_CN 逐字不变；en_US 走盘上表，`missing_keys()` 空；I18nCoverage 412 条全覆盖。

const EN_CONTENT_PATH := "res://data/i18n/en_US/content.json"
const CJK_RE := "[\\x{4e00}-\\x{9fff}]"


func before_each() -> void:
	GameAssets.clear_cache()
	I18n.reset()
	StoryCopy.reset()
	RunNames.clear_cache()
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
	I18n.reset()
	StoryCopy.reset()
	RunNames.clear_cache()
	GameAssets.clear_cache()
	SaveStore.set_shared(MemorySaveStore.new())


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _run(catalog: UnitCatalog) -> RunLoop:
	var run := RunLoop.new(catalog)
	run.start_run(3)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	return run


func _place(run: RunLoop, unit_id: String, slot: int) -> void:
	assert_true(bool(run.debug("add_bench", {"unit_id": unit_id, "star": 1})))
	assert_true(run.place_from_bench(run.bench_count() - 1, slot))


func test_zh_cn_residual_copy_verbatim() -> void:
	assert_eq(I18n.locale(), "zh_CN")
	assert_eq(I18n.t("synergy.title"), "我方羁绊")
	assert_eq(I18n.t("synergy.all_title"), "全部羁绊")
	assert_eq(I18n.t("synergy.all_title_count", {"count": 3}), "全部羁绊 · 共 3 条")
	assert_eq(I18n.t("synergy.hint_empty"), "上阵棋子凑同羁绊 2 只生效")
	assert_eq(I18n.t("synergy.more_tooltip"), "展开全部羁绊")
	assert_eq(I18n.t("synergy.near_tag"), "差1")
	assert_eq(I18n.t("synergy.tier_title", {"count": 2, "name": "老油条"}), "2 只 · 老油条")
	assert_eq(I18n.t("synergy.tier_active"), "已生效")
	assert_eq(I18n.t("synergy.tier_inactive"), "未激活")
	assert_eq(
		I18n.t("synergy.progress_active_next", {"count": 2, "active": 2, "next": 4, "gap": 2}),
		"当前队伍 2 只 · 已激活 2 档 · 下一档 4 只（还差 2 只）"
	)
	assert_eq(
		I18n.t("synergy.progress_near", {"count": 1, "need": 2, "tier": 2}),
		"当前队伍 1/2 · 差 1 只激活 2 档"
	)
	assert_eq(I18n.t("shop.price", {"price": 3}), "3 金")
	assert_eq(I18n.t("shop.sold"), "已售")
	assert_eq(I18n.t("battle.hp_bar.fainted"), "倒下")
	assert_eq(I18n.t("battle.hp_bar.play_dead"), "装死")
	assert_eq(I18n.t("story_overlay.skip"), "跳过")
	assert_eq(I18n.t("story_overlay.cta_next"), "继续")
	assert_eq(I18n.t("story_overlay.cta_last"), "出发")
	assert_eq(I18n.t("story_overlay.hint_next"), "点击任意处或按空格继续 · 右上角可跳过")
	assert_eq(I18n.t("story_overlay.hint_last"), "点击「出发」开始这一趟")
	assert_eq(I18n.t("battle.event_notice", {"name": "阵雨", "notice": "x"}), "事件生效：阵雨 · x")
	var first := {"metric": "runs_cleared", "count": 1}
	assert_eq(UnlockTable.progress_text(first, {}), "还差 1 次通关")
	assert_eq(UnlockTable.progress_text(first, {"runs_cleared": 1}), "")
	assert_eq(
		UnlockTable.progress_text({"metric": "runs_lost", "count": 3}, {"runs_lost": 1}), "还差 2 次失败"
	)
	assert_eq(
		UnlockTable.progress_text({"metric": "daily_cleared", "count": 1}, {}), "还差 1 次每日挑战通关"
	)
	assert_eq(I18n.missing_keys(), [], "zh_CN 新增 key 全部有中文")


func test_en_us_tables_aligned_and_no_cjk_on_new_keys() -> void:
	var zh := GameAssets.json("res://data/i18n/zh_CN.json").get("strings", {}) as Dictionary
	var en := GameAssets.json("res://data/i18n/en_US.json").get("strings", {}) as Dictionary
	assert_eq(
		en.size(),
		493,
		(
			"界面文案表 310 + 32 + 38 - title.daily 去重 + 首页 13 + 图鉴重设计 9"
			+ " + 带队人阶段折叠 2 + 气泡轮换 2 + 我的页 14 + 摊位 16 + 结算本局代价 1 + 关卡规则 5"
			+ " + 每日分享 11 + 图鉴收集 2 + 战斗双方羁绊 2 + 图鉴新遇见 3 + 设置动效 1 + 图鉴搜索 4 + 选关已通关 1"
			+ " + 图鉴羁绊携带者 1 + 图鉴全分段搜索 2 + 技能面板升星提示 2 + 图鉴 3★ 标记 1 + 摊位佩戴提示 1"
			+ " + 结算本局金币 2 + 摊位气泡轮换 2 + 结算已解锁新关卡 1 + 结算下一关入口 1"
			+ " + 图鉴饰品新遇见 3"
		)
	)
	var zh_keys: Array = zh.keys()
	zh_keys.sort()
	var en_keys: Array = en.keys()
	en_keys.sort()
	assert_eq(en_keys, zh_keys, "key 集合一致")
	var cjk := RegEx.new()
	assert_eq(cjk.compile(CJK_RE), OK)
	for raw_key in en_keys:
		var key := str(raw_key)
		var text := str(en[raw_key])
		assert_true(text.strip_edges() != "", "英文值非空：%s" % key)
		assert_null(cjk.search(text), "英文值不残留中文：%s" % key)
	assert_true(I18n.set_locale("en_US"))
	var parts := [
		"synergy.",
		"shop.price",
		"shop.sold",
		"battle.hp_bar.",
		"story_overlay.",
		"unlock.progress",
		"battle.event_notice",
	]
	for raw_key in zh_keys:
		var key := str(raw_key)
		var hit := false
		for prefix in parts:
			if key.begins_with(str(prefix)):
				hit = true
				break
		if hit:
			assert_true(I18n.t(key, {}) != key, "英文表有该 key：%s" % key)
	assert_eq(I18n.missing_keys(), [], "切英文后无 missing key")


func test_en_us_synergy_bar_renders_english_and_zh_unchanged() -> void:
	var catalog := _catalog()
	var run := _run(catalog)
	var host := Control.new()
	add_child_autofree(host)
	var bar := SynergyBar.new()
	bar.setup(host, catalog)
	bar.refresh(run, RunLoop.Phase.SHOP)
	await get_tree().process_frame
	var title := bar.find_child("Title", true, false) as Label
	assert_eq(title.text, "我方羁绊", "zh_CN 标题逐字不变")
	bar.queue_free()
	host.queue_free()
	assert_true(I18n.set_locale("en_US"))
	var host_en := Control.new()
	add_child_autofree(host_en)
	var bar_en := SynergyBar.new()
	bar_en.setup(host_en, catalog)
	bar_en.refresh(run, RunLoop.Phase.SHOP)
	await get_tree().process_frame
	var title_en := bar_en.find_child("Title", true, false) as Label
	assert_eq(title_en.text, "Our Bonds", "英文标题")
	var hint := bar_en.find_child("Hint", true, false) as Label
	assert_not_null(hint)
	if hint != null:
		assert_eq(hint.text, "Deploy 2 units with the same bond to activate it")
	_place(run, "owl_tilt", Board.Slot.FRONT_LEFT)
	_place(run, "fox_envy", Board.Slot.FRONT_RIGHT)
	bar_en.refresh(run, RunLoop.Phase.SHOP)
	await get_tree().process_frame
	var near := bar_en.find_child("NearTag", true, false) as Label
	assert_not_null(near, "差 1 的羁绊带小标")
	if near != null:
		assert_eq(near.text, "1 short")
	bar_en.open_detail("laoyoutiao")
	await get_tree().process_frame
	var status := bar_en._detail_card.find_child("DetailStatus", true, false) as Label
	assert_not_null(status)
	if status != null:
		assert_true(status.text.begins_with("Team 2 units · Tier 2 active"), status.text)
	var active_tag := bar_en._detail_card.find_child("TierDesc_2", true, false)
	assert_not_null(active_tag)
	var close_btn := bar_en._detail_card.find_child("DetailClose", true, false) as Button
	assert_not_null(close_btn)
	if close_btn != null:
		assert_eq(close_btn.text, "Close")
	var units_l := bar_en._detail_card.find_child("DetailUnits", true, false) as Label
	assert_not_null(units_l)
	if units_l != null:
		assert_true(units_l.text.begins_with("Units: "), units_l.text)
		assert_true(units_l.text.find(", ") >= 0, "英文分隔符为逗号：%s" % units_l.text)
	assert_eq(I18n.missing_keys(), [])
	bar_en.close_detail()


func test_en_us_unit_card_price_sold_and_row_hint() -> void:
	var catalog := _catalog()
	assert_eq(RunDemoGestures.preferred_row_hint(catalog, "corgi_wiggle"), "后")
	assert_eq(RunDemoGestures.preferred_row_hint(catalog, "otter_towel"), "前")
	assert_eq(RunDemoGestures.preferred_row_hint(catalog, "alpaca_scarf"), "后中")
	assert_true(I18n.set_locale("en_US"))
	assert_eq(RunDemoGestures.preferred_row_hint(catalog, "corgi_wiggle"), "Back")
	assert_eq(RunDemoGestures.preferred_row_hint(catalog, "otter_towel"), "Front")
	assert_eq(RunDemoGestures.preferred_row_hint(catalog, "alpaca_scarf"), "Back Mid")
	var offer := {
		"unit_id": "otter_towel", "item_id": "", "name": "Otter Towel", "star": 1, "price": 2
	}
	var btn := UnitCard.shop_offer_button(offer, null, "Back Mid")
	add_child_autofree(btn)
	var price_l := btn.find_child("Price", true, false) as Label
	assert_not_null(price_l)
	if price_l != null:
		assert_eq(price_l.text, "2G")
	var pref_l := btn.find_child("Pref", true, false) as Label
	assert_not_null(pref_l)
	if pref_l != null:
		assert_eq(pref_l.text, "Back Mid")
	UnitCard.mark_sold(btn)
	var sold := btn.find_child("SoldTag", true, false) as Label
	assert_not_null(sold)
	if sold != null:
		assert_eq(sold.text, "Sold")
	assert_eq(I18n.missing_keys(), [])


func test_en_us_story_overlay_buttons_and_hints() -> void:
	assert_true(I18n.set_locale("en_US"))
	var overlay := StoryOverlay.new()
	overlay.free_on_finish = false
	add_child_autofree(overlay)
	assert_true(overlay.open({"speaker": "Park Ranger", "lines": ["Line one", "Line two"]}))
	await get_tree().process_frame
	var cta := overlay.find_child("StoryOverlayCta", true, false) as Button
	var skip_btn := overlay.find_child("StoryOverlaySkip", true, false) as Button
	var hint := overlay.find_child("StoryOverlayHint", true, false) as Label
	assert_not_null(cta)
	assert_not_null(skip_btn)
	assert_not_null(hint)
	assert_eq(cta.text, "Next")
	assert_eq(skip_btn.text, "Skip")
	assert_eq(hint.text, "Tap anywhere or press Space to continue · Skip at top right")
	overlay.advance()
	await get_tree().process_frame
	assert_eq(cta.text, "Set Off", "默认最后一句按钮走 story_overlay.cta_last")
	assert_eq(hint.text, "Tap Set Off to start this run")
	assert_eq(I18n.missing_keys(), [])
	overlay.skip()


func test_en_us_unlock_progress_in_journal() -> void:
	var meta := {"runs_cleared": 0, "runs_lost": 1, "runs_started": 2, "daily_cleared": 0}
	var by_id: Dictionary = {}
	for raw in UnlockTable.entries():
		by_id[str((raw as Dictionary).get("id", ""))] = raw
	assert_true(I18n.set_locale("en_US"))
	assert_eq(UnlockTable.progress_text(by_id["first_clear"], meta), "Clears to go: 1")
	assert_eq(UnlockTable.progress_text(by_id["lost_3"], meta), "Losses to go: 2")
	assert_eq(UnlockTable.progress_text(by_id["daily_first"], meta), "Daily clears to go: 1")
	assert_eq(
		I18n.t(
			"collection.locked", {"progress": UnlockTable.progress_text(by_id["first_clear"], meta)}
		),
		"Locked · Clears to go: 1"
	)
	assert_eq(I18n.missing_keys(), [])
	assert_true(I18n.set_locale("zh_CN"))
	assert_eq(UnlockTable.progress_text(by_id["first_clear"], meta), "还差 1 次通关")


func test_en_us_battle_awards_uses_english_unit_name() -> void:
	assert_true(I18n.set_locale("en_US"))
	var panel := VBoxContainer.new()
	add_child_autofree(panel)
	RunBattleAwards.build(panel)
	var report := {
		"combatants":
		[
			{
				"uid": 1,
				"unit_id": "otter_towel",
				"name": "水獭毛巾",
				"star": 2,
				"slot": 0,
				"damage_dealt": 42,
				"damage_taken": 0,
				"shield_absorbed": 0,
				"healed": 0,
				"shielded": 0,
				"skips": 0,
				"misses": 0,
				"actions": 1,
				"skills_cast": 0,
				"kills": 0,
				"died_beat": -1,
			}
		],
	}
	RunBattleAwards.refresh(panel, report)
	var name_label := panel.find_child("AwardName", true, false) as Label
	assert_not_null(name_label)
	if name_label != null:
		assert_eq(name_label.text, "Otter Towel ★2", "称号棋名走 units.name 覆写")
	assert_eq(I18n.missing_keys(), [])


func test_en_us_event_battle_notice_and_coverage_412() -> void:
	var content: Dictionary = GameAssets.json(EN_CONTENT_PATH).get("content", {})
	var events: Dictionary = content.get("events", {})
	for event_id in ["catnip_tea", "nap_bell", "shower"]:
		var fields: Dictionary = events.get(event_id, {})
		assert_true(fields.has("battle_notice"), "%s 有英文 battle_notice" % event_id)
		var en_notice := str(fields.get("battle_notice", ""))
		assert_true(en_notice != "", "%s battle_notice 非空" % event_id)
		var cjk := RegEx.new()
		cjk.compile(CJK_RE)
		assert_null(cjk.search(en_notice), "%s battle_notice 无中文" % event_id)
	var catalog := _catalog()
	assert_true(I18n.set_locale("en_US"))
	var run := _run(catalog)
	assert_true(run.debug("force_shop_event", {"id": "shower"}))
	assert_true(run.accept_shop_event())
	_place(run, "otter_towel", Board.Slot.FRONT_LEFT)
	_place(run, "corgi_wiggle", Board.Slot.FRONT_RIGHT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	assert_eq(
		str(run.snapshot().get("battle_notice", "")),
		"Event active: Rain Shower · Everyone starts Wet; Fluffy fur drops get heavier",
		"en_US 开战提示模板 + 事件名 + battle_notice 全英文"
	)
	assert_eq(I18n.missing_keys(), [])
	var expected := I18nCoverage.expected_fields()
	assert_eq(expected.size(), 412, "Coverage 403 + battle_notice 3")
	var summary := I18nCoverage.summary_for_current()
	assert_eq(int(summary.get("covered", 0)), 412, "en_US 全覆盖")
	assert_eq(int(summary.get("expected", 0)), 412)
	assert_eq(I18nCoverage.missing_for_current(), [])
	var event_fields := 0
	for raw in expected:
		if str((raw as Dictionary).get("kind", "")) == "events":
			event_fields += 1
	assert_eq(event_fields, 23, "events 20 + 3 条 battle_notice")
