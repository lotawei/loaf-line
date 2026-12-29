extends GutTest

## 图鉴 3★ 达成收集标记（队列 `codex-star3-mark`）：
## ① meta.star3_units 持久化（默认 []、老存档回落 []、load/save 去重排序、不动 run 槽）；
## ② CodexCollection.star3_ids/is_star3/star3_count 只计 pool_24；
## ③ 来源钩子：RunSaveBridge 把 run 场上 / 备战席里 star>=3 的棋子写入 meta.star3_units（2★ 不记）；
## ④ 图鉴详情卡 chips 加 CodexDetailStar3 橙金胶囊（无描边、未达成不建节点、不压暗立绘）；
## ⑤ zh/en 文案对齐 + 720×1560 布局干净；
## ⑥ 源码契约：GameSave public 方法仍 ≤40（不新增 public 方法）、视图经 hooks.star3_units 注入。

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


func test_meta_star3_units_default_old_save_and_normalization() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(
		GameSave.DEFAULT_META.get("star3_units", null), [], "DEFAULT_META 含 star3_units 默认 []"
	)
	assert_eq(save.load_meta().get("star3_units", null), [], "空存档 → []")
	## 老存档（没有 star3_units 字段）：回落 []，其它字段不受影响
	store.save("meta", {"runs_cleared": 2, "coins": 7, "seen_units": ["corgi_wiggle"]})
	assert_eq(GameSaveCollection.star3_units(save), [], "老存档缺字段 → []")
	assert_eq(int(save.load_meta().get("coins", -1)), 7, "老存档其它字段不受影响")
	## 脏值：去空白 / 去重 / 排序 / 非数组回落 []
	store.save("meta", {"star3_units": ["hamster_cheek", " corgi_wiggle ", "hamster_cheek", "", 7]})
	assert_eq(
		GameSaveCollection.star3_units(save),
		["7", "corgi_wiggle", "hamster_cheek"],
		"load_meta 去重排序规范化"
	)
	store.save("meta", {"star3_units": "bad"})
	assert_eq(GameSaveCollection.star3_units(save), [], "非数组 → []")
	## record_star3_units：只并入新增、返回新增、无新增不写盘
	store.save("meta", {"star3_units": ["corgi_wiggle", "hamster_cheek"]})
	var added: Array = GameSaveCollection.record_star3_units(
		save, ["hamster_cheek", "corgi_wiggle", "otter_towel"]
	)
	assert_eq(added, ["otter_towel"], "只返回新增 id")
	assert_eq(
		GameSaveCollection.star3_units(save),
		["corgi_wiggle", "hamster_cheek", "otter_towel"],
		"并集排序落盘"
	)
	assert_eq(GameSaveCollection.record_star3_units(save, ["corgi_wiggle"]), [], "无新增 → []")
	## 不碰主线 run 槽
	save.save_run({"seed": 1})
	GameSaveCollection.record_star3_units(save, ["otter_towel", "hamster_cheek"])
	assert_eq(save.load_run(), {"seed": 1}, "record_star3_units 不动 run 槽")


func test_codex_collection_star3_only_counts_pool_24() -> void:
	var pool := _pool()
	assert_eq(CodexCollection.star3_count({}), 0, "空 meta 0/24")
	var mixed: Array = ["corgi_wiggle", "not_a_unit", "", 7, "corgi_wiggle", "reserve_x"]
	assert_eq(CodexCollection.star3_ids({"star3_units": mixed}), ["corgi_wiggle"], "只留池内 id 去重排序")
	var partly := {"star3_units": [str(pool[0]), str(pool[23]), "not_a_unit"]}
	assert_eq(CodexCollection.star3_count(partly), 2, "非池内不计入")
	assert_true(CodexCollection.is_star3(partly, str(pool[0])), "池内 id 达成")
	assert_false(CodexCollection.is_star3(partly, "not_a_unit"), "非池内不计")
	assert_false(CodexCollection.is_star3(partly, str(pool[1])), "未达成 false")
	assert_eq(CodexCollection.star3_ids({"star3_units": "bad"}), [], "坏字段 → []")


func test_run_save_bridge_records_star3_from_field_and_bench() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = "bath_lifeguard"
	add_child_autofree(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	var save := GameSave.new()
	assert_eq(GameSaveCollection.star3_units(save), [], "开局没有 3★ 棋子 → 空")
	## 备战席：3★ 记入，2★ / 1★ 不记
	assert_true(run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3, "skip_merge": true}))
	assert_true(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 2, "skip_merge": true}))
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(GameSaveCollection.star3_units(save), ["hamster_cheek"], "备战席 3★ 入册、2★ 不记")
	assert_true(save.seen_units().has("corgi_wiggle"), "seen_units 照常记 2★ 棋子（原行为不变）")
	## 场上：把另一只 3★ 放上场后入册（避开带队人初始棋 otter_towel）
	assert_true(run.debug("add_bench", {"unit_id": "snake_extra", "star": 3, "skip_merge": true}))
	var idx := -1
	for i in run.bench_count():
		var bp := run.bench_piece(i)
		if str(bp.get("unit_id", "")) == "snake_extra" and int(bp.get("star", 1)) >= 3:
			idx = i
	assert_true(idx >= 0, "找到 snake_extra 3★ 备战席位")
	assert_true(run.place_from_bench(idx, Board.Slot.FRONT_LEFT), "上阵")
	demo._refresh_phase()
	await get_tree().process_frame
	assert_true(GameSaveCollection.star3_units(save).has("snake_extra"), "场上 3★ 入册")
	for raw in GameSaveCollection.star3_units(save):
		assert_true(_pool().has(str(raw)), "star3_units 只含 pool_24：%s" % str(raw))


func test_detail_card_shows_star3_chip_only_when_reached() -> void:
	var pool := _pool()
	var reached := str(pool[0])
	var page := _build({"seen_units": pool.duplicate(), "star3_units": [reached]})
	await get_tree().process_frame
	assert_eq(_screen_ref._units_view.current_unit_id(), reached, "轮播从第一只开始")
	var chip := page.find_child("CodexDetailStar3", true, false) as PanelContainer
	assert_not_null(chip, "达成 3★ 的棋子详情卡有星标胶囊")
	if chip != null:
		var label := chip.find_child("Star3Label", true, false) as Label
		assert_eq(label.text, "曾升到 3★", "中文文案")
		var sb := chip.get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(sb)
		if sb != null:
			assert_eq(sb.border_width_left + sb.border_width_top, 0, "胶囊无描边")
			assert_true(sb.bg_color.a >= 0.8, "橙金底不透明")
		assert_true(chip.get_meta("star3_badge", false), "star3_badge meta 标记")
		var card := page.find_child("CodexDetailCard", true, false) as Control
		assert_true(card.get_global_rect().encloses(chip.get_global_rect()), "胶囊在详情卡内")
	## 未达成 3★ 的棋子详情卡不建节点
	_screen_ref._units_view.select_index(1)
	assert_null(page.find_child("CodexDetailStar3", true, false), "未达成 3★ 不建节点")
	## 立绘照常（不因 3★ 达成分支隐藏/压暗）
	var sprite := page.find_child("CarouselCenterSprite", true, false) as TextureRect
	assert_not_null(sprite.texture, "立绘照常显示")
	assert_almost_eq(sprite.modulate.a, 1.0, 0.001, "立绘不压暗")
	## 只给 3★ 标记、未给 seen_units 的棋子（未遇见 + 已 3★ 同时存在）也能显示
	page.queue_free()
	page = _build({"star3_units": [reached]})
	await get_tree().process_frame
	assert_not_null(page.find_child("CodexDetailStar3", true, false), "只达成 3★ 也显示")
	assert_not_null(page.find_child("CodexDetailUnseen", true, false), "未遇见角标同时保留")


func test_en_us_copy_and_720x1560_layout_clean() -> void:
	var pool := _pool()
	assert_true(I18n.set_locale("en_US"))
	var page := _build({"seen_units": pool.duplicate(), "star3_units": [str(pool[0])]})
	await get_tree().process_frame
	var chip := page.find_child("CodexDetailStar3", true, false) as PanelContainer
	assert_not_null(chip, "en_US 也有 3★ 胶囊")
	if chip != null:
		var label := chip.find_child("Star3Label", true, false) as Label
		assert_eq(label.text, "Reached 3★", "英文文案")
		assert_false(_has_cjk(label.text), "无中文残留")
		var card := page.find_child("CodexDetailCard", true, false) as Control
		assert_true(card.get_global_rect().encloses(chip.get_global_rect()), "en_US 胶囊在卡内不越界")
		var chips := chip.get_parent() as Control
		assert_true(chips.get_combined_minimum_size().x <= chips.size.x + 1.0, "chips 行不溢出")


func test_source_contract_and_public_method_budget() -> void:
	var save_src := FileAccess.get_file_as_string("res://platform/game_save.gd")
	var meta_src := FileAccess.get_file_as_string("res://platform/game_save_meta.gd")
	var coll_src := FileAccess.get_file_as_string("res://platform/game_save_collection.gd")
	var codex_src := FileAccess.get_file_as_string("res://sim/codex_collection.gd")
	var bridge_src := FileAccess.get_file_as_string("res://view/run_save_bridge.gd")
	var view_src := FileAccess.get_file_as_string("res://view/codex_units_view.gd")
	var parts_src := FileAccess.get_file_as_string("res://view/codex_units_parts.gd")
	assert_ne(save_src, "", "读 game_save.gd")
	## GameSave public 方法仍 ≤40（不新增 public 方法，3★ 块走 GameSaveCollection 直调 host.load_meta/save_meta）
	var public_count := 0
	for line in save_src.split("\n"):
		if line.begins_with("func ") and not line.begins_with("func _"):
			public_count += 1
	assert_lte(public_count, 40, "GameSave public 方法 ≤40（实际 %d）" % public_count)
	assert_true(save_src.find("record_star3_units") < 0, "不新增 GameSave public 方法")
	assert_true(meta_src.find('"star3_units"') >= 0, "GameSaveMeta 默认/规范化含 star3_units")
	assert_true(
		coll_src.find("static func record_star3_units(") >= 0,
		"GameSaveCollection.record_star3_units"
	)
	assert_true(coll_src.find("static func star3_units(") >= 0, "GameSaveCollection.star3_units")
	for fn in ["static func star3_ids(", "static func is_star3(", "static func star3_count("]:
		assert_true(codex_src.find(fn) >= 0, "CodexCollection 含 %s" % fn)
	assert_true(bridge_src.find("record_star3_units") >= 0, "RunSaveBridge 写入 star3_units")
	var list_src := FileAccess.get_file_as_string("res://view/collection_list.gd")
	assert_true(
		list_src.find('"star3_units": CodexCollection.star3_ids(host._meta)') >= 0,
		"图鉴 hooks 传 star3_units（列表重建块在 collection_list.gd）"
	)
	assert_true(view_src.find("func is_star3(") >= 0, "CodexUnitsView.is_star3")
	assert_true(view_src.find("CodexDetailStar3") >= 0, "详情卡建 CodexDetailStar3")
	assert_true(
		parts_src.find("static func make_star3_chip(") >= 0, "CodexUnitsParts.make_star3_chip"
	)
