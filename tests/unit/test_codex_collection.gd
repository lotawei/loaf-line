extends GutTest

## 图鉴收集目标（队列 `codex-collection-goal`）：
## ① GameSave.meta.seen_units 持久化（默认 []、老存档回落 []、load/save 去重排序、不改 run 槽）；
## ② CodexCollection：seen_units ∩ pool_24（仅池内计入）；
## ③ 来源钩子：RunSaveBridge 把本局货架 / 场上 / 备战席 / 战斗（敌阵）棋子写进 meta.seen_units（主线与每日挑战共用）；
## ④ 图鉴 Header 真实「已收集 N/24」+ 满收集文案；未遇见小角标（不隐藏立绘、不压暗、不描边）；
## ⑤ zh/en 文案对齐 + 720×1560 不溢出。

const RUN_DEMO := preload("res://view/run_demo.tscn")

var _screen_ref: CollectionScreen


func before_each() -> void:
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StoryCopy.reset()


func after_each() -> void:
	I18n.reset()
	GameRouter.reset_for_tests()
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _pool() -> Array:
	return CodexCollection.pool_ids()


func _build(meta: Dictionary = {}) -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	_screen_ref = CollectionScreen.new()
	var root := _screen_ref.build(host, {"meta": meta, "on_back": func() -> void: pass})
	root.visible = true
	return root


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func _frames() -> void:
	for _i in 3:
		await get_tree().process_frame


func _run_until_playable(run: RunLoop) -> void:
	## 跳过事件 + 放一只上场（有棋才能开战），返回开战后的 run。
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
		run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
		run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup(), "上阵阶段")
	assert_true(run.begin_battle(), "开战")


func test_meta_seen_units_default_old_save_and_normalization() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(save.seen_units(), [], "空存档 → []")
	assert_eq(GameSave.DEFAULT_META.get("seen_units", null), [], "DEFAULT_META 含 seen_units 默认 []")
	## 老存档（没有 seen_units 字段）：回落 []，不崩
	store.save("meta", {"runs_cleared": 2, "coins": 7})
	assert_eq(save.seen_units(), [], "老存档缺字段 → []")
	assert_eq(int(save.load_meta().get("coins", -1)), 7, "老存档其它字段不受影响")
	## 脏 seen_units：去空白 / 去重 / 排序 / 非数组回落 []
	store.save("meta", {"seen_units": ["corgi_wiggle", " hamster_cheek ", "corgi_wiggle", "", 7]})
	assert_eq(save.seen_units(), ["7", "corgi_wiggle", "hamster_cheek"], "load_meta 去重排序规范化")
	store.save("meta", {"seen_units": "bad"})
	assert_eq(save.seen_units(), [], "非数组 → []")
	## save_meta 落盘同规则
	save.save_meta({"seen_units": ["corgi_wiggle", "corgi_wiggle", " ", "hamster_cheek"]})
	assert_eq(
		(store.load("meta") as Dictionary).get("seen_units", []),
		["corgi_wiggle", "hamster_cheek"],
		"落盘去重排序"
	)
	## record_seen_units：只并入新增、返回新增；无新增不写盘
	var added: Array = save.record_seen_units(["hamster_cheek", "corgi_wiggle", "otter_towel"])
	assert_eq(added, ["otter_towel"], "只返回新增 id")
	assert_eq(save.seen_units(), ["corgi_wiggle", "hamster_cheek", "otter_towel"], "并集排序落盘")
	assert_eq(save.record_seen_units(["corgi_wiggle"]), [], "无新增 → []")
	assert_eq(GameSaveCollection.seen_units(save), save.seen_units(), "helper 直调同源")
	## 不碰主线 run 槽
	save.save_run({"seed": 1})
	save.record_seen_units(["otter_towel", "corgi_wiggle"])
	assert_eq(save.load_run(), {"seed": 1}, "record_seen_units 不动 run 槽")


func test_codex_collection_only_counts_pool_24() -> void:
	var pool := _pool()
	assert_eq(pool.size(), 24, "pool_24 共 24 只")
	assert_eq(CodexCollection.total(), 24)
	assert_eq(CodexCollection.collected_count({}), 0, "空 meta 0/24")
	assert_eq(CodexCollection.is_full({}), false)
	var mixed: Array = ["corgi_wiggle", "not_a_unit", "", 7, "corgi_wiggle", "reserve_x"]
	var seen := CodexCollection.filter_pool(mixed)
	assert_eq(seen, ["corgi_wiggle"], "只留池内 id，去重排序")
	var partly := {"seen_units": ["corgi_wiggle", str(pool[23]), "not_a_unit"]}
	assert_eq(CodexCollection.collected_count(partly), 2, "非池内不计入")
	assert_true(CodexCollection.is_seen(partly, "corgi_wiggle"))
	assert_false(CodexCollection.is_seen(partly, "not_a_unit"))
	assert_false(CodexCollection.is_full(partly))
	var full := {"seen_units": pool.duplicate()}
	assert_eq(CodexCollection.collected_count(full), 24, "全收集 24/24")
	assert_true(CodexCollection.is_full(full), "满收集")
	assert_eq(CodexCollection.collected_count({"seen_units": "bad"}), 0, "坏字段 0/24")


func test_run_save_bridge_records_seen_from_shop_field_bench_and_battle() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = "bath_lifeguard"
	add_child_autofree(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	var save := GameSave.new()
	var seen: Array = save.seen_units()
	assert_true(seen.size() > 0, "开局刷新相位就把货架/备战席写入 seen_units")
	for raw_offer in run.shop_offers():
		if typeof(raw_offer) == TYPE_DICTIONARY:
			var uid := str((raw_offer as Dictionary).get("unit_id", ""))
			if uid != "":
				assert_true(seen.has(uid), "货架棋子 %s 应记入已遇见" % uid)
	for index in run.bench_count():
		var buid := str(run.bench_piece(index).get("unit_id", ""))
		if buid != "":
			assert_true(seen.has(buid), "备战席棋子 %s 应记入已遇见" % buid)
	## 战斗：开战后敌阵也计入（仅 pool_24）
	_run_until_playable(run)
	demo._refresh_phase()
	await _frames()
	seen = save.seen_units()
	assert_eq(run.battle() != null, true, "处于战斗")
	for slot in Board.SLOT_COUNT:
		var euid := str(run.enemy_field_piece(slot).get("unit_id", ""))
		if euid != "":
			assert_true(seen.has(euid), "战斗敌阵棋子 %s 应记入已遇见" % euid)
	for slot in Board.SLOT_COUNT:
		var fuid := run.field_unit_id(slot)
		if fuid != "":
			assert_true(seen.has(fuid), "场上棋子 %s 应记入已遇见" % fuid)
	for raw in seen:
		assert_true(_pool().has(str(raw)), "seen_units 只含 pool_24：%s" % str(raw))
	## 主线 run 断点槽照常落盘（seen 记录不干扰 run 槽）
	assert_false(GameSave.new().load_run().is_empty(), "主线断点仍落盘")


func test_header_real_count_and_full_collection_copy() -> void:
	var pool := _pool()
	var page := _build()
	var sub := page.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(sub.text, "24 位伙伴 · 已收集 0 · 3★ 0", "旧存档 / 空 meta → 0/24")
	page.queue_free()
	## 部分收集（含池外 id 不计）
	page = _build({"seen_units": [str(pool[0]), str(pool[1]), "not_a_unit"]})
	sub = page.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(sub.text, "24 位伙伴 · 已收集 2 · 3★ 0", "真实 seen_units ∩ pool_24")
	var c := page.find_child("CarouselCenterUnseen", true, false)
	assert_null(c, "当前（已遇见）棋子不显示未遇见角标")
	page.queue_free()
	## 全收集：满收集文案
	page = _build({"seen_units": pool.duplicate()})
	sub = page.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(sub.text, "24 位伙伴 · 全部收集 · 3★ 0", "满收集文案")
	page.queue_free()


func test_unseen_badge_marks_but_keeps_sprites_and_reachability() -> void:
	var pool := _pool()
	var seen_id := str(pool[0])
	var unseen_id := str(pool[1])
	var page := _build({"seen_units": [seen_id]})
	await get_tree().process_frame
	var center_id := _screen_ref._units_view.current_unit_id()
	assert_eq(center_id, seen_id, "轮播从第一只开始")
	assert_null(page.find_child("CarouselCenterUnseen", true, false), "已遇见中卡无角标")
	## 切到未遇见棋子：轮播中卡 + 详情卡出角标，但立绘照常显示（不隐藏、不压暗）
	_screen_ref._units_view.select_index(1)
	var center := page.find_child("CarouselCenter", true, false) as Panel
	var badge := center.find_child("CarouselCenterUnseen", true, false) as PanelContainer
	assert_not_null(badge, "未遇见中卡应有角标")
	if badge != null:
		assert_eq((badge.find_child("UnseenLabel", true, false) as Label).text, "未遇见")
		var sb := badge.get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(sb)
		if sb != null:
			assert_eq(sb.border_width_left + sb.border_width_top, 0, "角标无描边")
			assert_true(sb.bg_color.a >= 0.9, "纸底不透明、不靠压暗表达")
		var prect := center.get_global_rect()
		var brect := badge.get_global_rect()
		assert_true(prect.encloses(brect), "中卡角标在卡内不越界")
	var sprite := center.find_child("CarouselCenterSprite", true, false) as TextureRect
	assert_not_null(sprite.texture, "未遇见棋子立绘照常显示（不隐藏）")
	assert_almost_eq(sprite.modulate.a, 1.0, 0.001, "立绘不压暗")
	var detail_badge := page.find_child("CodexDetailUnseen", true, false)
	assert_not_null(detail_badge, "详情卡显示未遇见 chip")
	## 侧卡：未遇见侧卡有角标，已遇见无
	var prev := page.find_child("CarouselSidePrev", true, false) as Button
	var next := page.find_child("CarouselSideNext", true, false) as Button
	assert_not_null(next.find_child("CarouselSideNextUnseen", true, false), "未遇见侧卡有角标")
	assert_null(prev.find_child("CarouselSidePrevUnseen", true, false), "已遇见侧卡无角标")
	## 图鉴墙：首屏 4 卡里未遇见的有角标、已遇见的没有；立绘都在
	for i in CodexUnitsView.WALL_SLICE:
		var uid := str(pool[i])
		var wall := page.find_child("WallCard_%s" % uid, true, false) as Button
		assert_not_null(wall)
		if wall == null:
			continue
		var wbadge := wall.find_child("WallUnseen_%s" % uid, true, false)
		var wsprite := wall.find_child("WallSprite_%s" % uid, true, false) as TextureRect
		assert_not_null(wsprite.texture, "墙卡立绘照常显示 %s" % uid)
		if uid == seen_id:
			assert_null(wbadge, "已遇见墙卡无角标")
		else:
			assert_not_null(wbadge, "未遇见墙卡有角标 %s" % uid)
	## 24 只全员可达（首尾循环，未遇见也不锁）
	var view: CodexUnitsView = _screen_ref._units_view
	var start_id := view.current_unit_id()
	var visited: Dictionary = {}
	for _i in 24:
		visited[view.current_unit_id()] = true
		view.select_index(view.current_index() + 1)
	assert_eq(visited.size(), 24, "24 只全员可达")
	assert_eq(view.current_unit_id(), start_id, "首尾循环回起点")
	## 全收集：中卡/侧卡/详情/墙卡都没有角标
	page.queue_free()
	page = _build({"seen_units": pool.duplicate()})
	await get_tree().process_frame
	assert_null(page.find_child("CarouselCenterUnseen", true, false))
	assert_null(page.find_child("CarouselSideNextUnseen", true, false))
	assert_null(page.find_child("CodexDetailUnseen", true, false))
	assert_null(page.find_child("WallUnseen_%s" % str(pool[1]), true, false))


func test_en_us_copy_aligned_and_720x1560_layout_clean() -> void:
	var pool := _pool()
	assert_true(I18n.set_locale("en_US"))
	var page := _build({"seen_units": [str(pool[0])]})
	await get_tree().process_frame
	var sub := page.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(sub.text, "24 companions · Collected 1 · 3★ 0", "英文副标无中文残留")
	assert_false(_has_cjk(sub.text))
	var badge := page.find_child("CarouselSideNextUnseen", true, false) as PanelContainer
	assert_not_null(badge)
	if badge != null:
		var label := badge.find_child("UnseenLabel", true, false) as Label
		assert_eq(label.text, "Not met", "英文角标")
		assert_false(_has_cjk(label.text))
		var side := page.find_child("CarouselSideNext", true, false) as Button
		var brect := Rect2(badge.position, badge.size)
		assert_true(Rect2(0, 0, side.size.x, side.size.y).encloses(brect), "英文角标在侧卡内不溢出")
		var font := label.get_theme_font("font")
		var w := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		assert_lte(w, badge.size.x, "英文角标文本宽 ≤ 角标宽")
	## 720×1560：关键节点都在屏内
	var center := page.find_child("CarouselCenter", true, false) as Panel
	assert_true(Rect2(0, 0, 720, 1560).encloses(center.get_global_rect()), "中卡在 720×1560 内")
	var sub_rect := sub.get_global_rect()
	assert_true(Rect2(0, 0, 720, 1560).encloses(sub_rect), "副标在屏内")
	var font_sub := sub.get_theme_font("font")
	assert_lte(
		font_sub.get_string_size(sub.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x,
		sub.size.x,
		"英文副标不越自身宽度"
	)
	## 满收集英文文案
	page.queue_free()
	page = _build({"seen_units": pool.duplicate()})
	await get_tree().process_frame
	sub = page.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(sub.text, "24 companions · Collection complete · 3★ 0", "英文满收集文案")
	assert_false(_has_cjk(sub.text))
