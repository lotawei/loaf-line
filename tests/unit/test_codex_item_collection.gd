extends GutTest

## 图鉴饰品收集目标（队列 `codex-item-collection`，与棋子 `seen_units` 同款）：
## ① GameSave.meta.seen_items 持久化（默认 []、老存档回落 []、load/save 去重排序、不改 run 槽）；
## ② CodexCollection：item_pool_ids / item_total / item_collected_count / item_is_seen / item_is_full（只计 data/items 池）；
## ③ 来源钩子：RunSaveBridge 把货架 item 报 / 场上 / 备战席 item_id / 快照 run_items 写进 meta.seen_items；
## ④ 图鉴饰品卡未遇见角标 ItemUnseen_<id>（复用 make_unseen_chip，不隐藏图标不压暗不描边）+ 饰品分段计数真实；
## ⑤ en_US 无中文残留 + 卡内不越界。
## ⑥ 源码契约：不新增 GameSave public 方法（仍 ≤40）。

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


func test_meta_seen_items_default_old_save_and_normalization() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(GameSave.DEFAULT_META.get("seen_items", null), [], "DEFAULT_META 含 seen_items 默认 []")
	assert_eq(GameSaveCollection.seen_items(save), [], "空存档 → []")
	## 老存档（没有 seen_items 字段）：回落 []，其它字段不受影响
	store.save("meta", {"runs_cleared": 2, "coins": 7, "seen_units": ["corgi_wiggle"]})
	assert_eq(GameSaveCollection.seen_items(save), [], "老存档缺字段 → []")
	assert_eq(int(save.load_meta().get("coins", -1)), 7, "老存档其它字段不受影响")
	## 脏 seen_items：去空白 / 去重 / 排序 / 非数组回落 []
	store.save("meta", {"seen_items": ["warm_pad", " bow ", "warm_pad", "", 7]})
	assert_eq(GameSaveCollection.seen_items(save), ["7", "bow", "warm_pad"], "load_meta 去重排序规范化")
	store.save("meta", {"seen_items": "bad"})
	assert_eq(GameSaveCollection.seen_items(save), [], "非数组 → []")
	## record_seen_items：只并入新增、返回新增；无新增不写盘
	store.save("meta", {"seen_items": ["bow", "warm_pad"]})
	var added: Array = GameSaveCollection.record_seen_items(save, ["warm_pad", "bow", "yarn_ball"])
	assert_eq(added, ["yarn_ball"], "只返回新增 id")
	assert_eq(GameSaveCollection.seen_items(save), ["bow", "warm_pad", "yarn_ball"], "并集排序落盘")
	assert_eq(GameSaveCollection.record_seen_items(save, ["bow"]), [], "无新增 → []")
	## 不碰主线 run 槽
	save.save_run({"seed": 1})
	GameSaveCollection.record_seen_items(save, ["yarn_ball", "bow"])
	assert_eq(save.load_run(), {"seed": 1}, "record_seen_items 不动 run 槽")


func test_codex_collection_item_pool_and_counts() -> void:
	var items := ItemCatalog.new()
	items.load_all()
	var pool: Array = CodexCollection.item_pool_ids()
	assert_eq(pool.size(), 12, "data/items 共 12 件")
	assert_eq(pool, Array(items.all_ids()), "item_pool_ids 与 ItemCatalog.all_ids 同源（排序）")
	assert_eq(CodexCollection.item_total(), 12)
	assert_eq(CodexCollection.item_collected_count({}), 0, "空 meta 0/12")
	assert_eq(CodexCollection.item_is_full({}), false)
	var mixed: Array = ["bow", "not_an_item", "", 7, "bow", "corgi_wiggle"]
	assert_eq(CodexCollection.item_filter_pool(mixed), ["bow"], "只留池内 id，去重排序")
	var partly := {"seen_items": ["bow", str(pool[11]), "not_an_item"]}
	assert_eq(CodexCollection.item_collected_count(partly), 2, "池外 id 不计入")
	assert_true(CodexCollection.item_is_seen(partly, "bow"))
	assert_false(CodexCollection.item_is_seen(partly, "not_an_item"))
	assert_false(CodexCollection.item_is_full(partly))
	var full := {"seen_items": pool.duplicate()}
	assert_eq(CodexCollection.item_collected_count(full), 12, "全收集 12/12")
	assert_true(CodexCollection.item_is_full(full), "满收集")
	assert_eq(CodexCollection.item_collected_count({"seen_items": "bad"}), 0, "坏字段 0/12")


func test_run_save_bridge_records_seen_items_from_field_bench_and_run_items() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = "bath_lifeguard"
	add_child_autofree(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	## 场上棋子带饰品（暖垫）
	assert_true(run.debug("add_bench", {"unit_id": "hamster_cheek", "skip_merge": true}))
	var field_idx := -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "hamster_cheek":
			field_idx = i
			break
	assert_true(field_idx >= 0, "备战席有刚加的棋子")
	assert_true(run.place_from_bench(field_idx, Board.Slot.FRONT_LEFT))
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "warm_pad"}))
	## 备战席棋子带饰品（鱼干）
	assert_true(run.debug("add_bench", {"unit_id": "corgi_wiggle", "skip_merge": true}))
	var bench_idx := -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "corgi_wiggle":
			bench_idx = i
			break
	assert_true(bench_idx >= 0, "备战席有第二只棋子")
	assert_true(run.debug("equip_bench_item", {"index": bench_idx, "item_id": "dried_fish"}))
	## 本局获得过的饰品（快照 run_items）：买一件毛线球
	run._memory.receive_item("yarn_ball")
	## 池外 id 混进装备也不计入
	var any_idx := 0
	run.debug("equip_bench_item", {"index": any_idx, "item_id": "no_such_item"})
	demo._save_bridge.save_breakpoint()
	var save := GameSave.new()
	var seen: Array = GameSaveCollection.seen_items(save)
	for item_id in ["warm_pad", "dried_fish", "yarn_ball"]:
		assert_true(seen.has(item_id), "场上/备战席/run_items 的饰品 %s 应记入已遇见" % item_id)
	assert_false(seen.has("no_such_item"), "池外 id 不计入")
	for raw in seen:
		assert_true(
			CodexCollection.item_pool_ids().has(str(raw)),
			"seen_items 只含 data/items 池：%s" % str(raw)
		)
	assert_eq(seen, CodexCollection.item_filter_pool(seen), "落盘已去重排序")


func test_bridge_collects_shop_item_offers_and_snapshot_run_items() -> void:
	## 货架 item 报 + 快照 run_items 来源（用轻量假 run 对象直测收集 helper，确定性）
	var fake := FakeRun.new()
	fake.offers = [
		{"item_id": "old_box", "unit_id": ""}, {"unit_id": "corgi_wiggle"}, {"item_id": ""}
	]
	var bridge := RunSaveBridge.new()
	var ids: Array = bridge._collect_seen_items(fake, {"run_items": ["bow", "not_an_item", 7]})
	assert_true(ids.has("old_box"), "货架 item 报的 item_id 被收集")
	assert_true(ids.has("bow"), "快照 run_items 被收集")
	var filtered: Array = CodexCollection.item_filter_pool(ids)
	assert_eq(filtered, ["bow", "old_box"], "过滤后只留池内并排序")
	assert_true(fake.field_calls > 0, "扫了场上")
	assert_true(fake.bench_calls > 0, "扫了备战席")


func test_items_tab_count_uses_real_collected_count() -> void:
	var host := CollectionScreen.new()
	host._catalog = UnitCatalog.new()
	host._catalog.load_all()
	host._items = ItemCatalog.new()
	host._items.load_all()
	host._meta = {}
	assert_eq(CollectionTabs.tab_count(host, "items"), 0, "空 meta 饰品计数 0")
	assert_eq(CollectionTabs.tab_total(host, "items"), 12, "饰品总数 12")
	assert_eq(CollectionTabs.tab_text(host, "items"), "饰品 0/12", "空存档分段显示 0/12")
	host._meta = {"seen_items": ["bow", "not_an_item"]}
	assert_eq(CollectionTabs.tab_count(host, "items"), 1, "池外 id 不计入分段计数")
	assert_eq(CollectionTabs.tab_text(host, "items"), "饰品 1/12")
	host._meta = {"seen_items": CodexCollection.item_pool_ids()}
	assert_eq(CollectionTabs.tab_text(host, "items"), "饰品 12/12", "满收集 12/12")
	var page := _build({"seen_items": ["bow"]})
	var items_btn := page.find_child("BtnTab_items", true, false) as Button
	assert_not_null(items_btn)
	if items_btn != null:
		assert_eq(items_btn.text, "饰品 1/12", "分段按钮文案读真实已收集")


func test_item_card_unseen_badge_marks_but_keeps_icon() -> void:
	var ids: Array = CodexCollection.item_pool_ids()
	var seen_id := str(ids[0])
	var unseen_id := str(ids[1])
	var page := _build({"seen_items": [seen_id]})
	(page.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var seen_card := page.find_child("ItemCard_%s" % seen_id, true, false) as PanelContainer
	var unseen_card := page.find_child("ItemCard_%s" % unseen_id, true, false) as PanelContainer
	assert_not_null(seen_card, "已遇见饰品卡存在")
	assert_not_null(unseen_card, "未遇见饰品卡存在")
	if seen_card != null:
		assert_null(seen_card.find_child("ItemUnseen_%s" % seen_id, true, false), "已遇见饰品卡无未遇见角标")
	if unseen_card != null:
		var badge := (
			unseen_card.find_child("ItemUnseen_%s" % unseen_id, true, false) as PanelContainer
		)
		assert_not_null(badge, "未遇见饰品卡有角标")
		if badge != null:
			assert_true(
				bool(badge.get_meta("unseen_badge", false)),
				"复用 make_unseen_chip（unseen_badge meta）"
			)
			var label := badge.find_child("UnseenLabel", true, false) as Label
			assert_not_null(label)
			if label != null:
				assert_eq(label.text, "未遇见", "角标文案 collection.unseen")
			var sb := badge.get_theme_stylebox("panel") as StyleBoxFlat
			assert_not_null(sb)
			if sb != null:
				assert_eq(sb.border_width_left + sb.border_width_top, 0, "角标无描边")
				assert_true(sb.bg_color.a >= 0.9, "纸底不透明")
			assert_true(unseen_card.get_global_rect().encloses(badge.get_global_rect()), "角标在卡内不越界")
		var icon := unseen_card.find_child("ItemIcon_%s" % unseen_id, true, false) as TextureRect
		assert_not_null(icon, "未遇见图标照常显示（不隐藏）")
		if icon != null:
			assert_not_null(icon.texture)
			assert_almost_eq(icon.modulate.a, 1.0, 0.001, "图标不压暗")
	## 全收集：12 张卡都没有角标
	page.queue_free()
	page = _build({"seen_items": CodexCollection.item_pool_ids()})
	(page.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(page.find_child("ItemCard_%s" % unseen_id, true, false) != null, true)
	assert_null(page.find_child("ItemUnseen_%s" % unseen_id, true, false), "全收集无角标")


func test_en_us_copy_and_unseen_badge_in_card_no_cjk() -> void:
	assert_true(I18n.set_locale("en_US"))
	var ids: Array = CodexCollection.item_pool_ids()
	var page := _build({})
	var items_btn := page.find_child("BtnTab_items", true, false) as Button
	assert_eq(items_btn.text, "Trinkets 0/12", "英文分段计数无中文残留")
	items_btn.pressed.emit()
	await get_tree().process_frame
	var unseen_id := str(ids[0])
	var card := page.find_child("ItemCard_%s" % unseen_id, true, false) as PanelContainer
	assert_not_null(card)
	if card == null:
		return
	var badge := card.find_child("ItemUnseen_%s" % unseen_id, true, false) as PanelContainer
	assert_not_null(badge, "英文也有未遇见角标")
	if badge != null:
		var label := badge.find_child("UnseenLabel", true, false) as Label
		assert_eq(label.text, "Not met", "英文角标")
		assert_false(_has_cjk(label.text))
		assert_true(card.get_global_rect().encloses(badge.get_global_rect()), "角标在卡内不溢出")
		var head := badge.get_parent() as Control
		assert_true(head.get_combined_minimum_size().x <= head.size.x + 1.0, "英文卡头行不溢出（名称+价格+角标）")


func test_source_contract_and_public_method_budget() -> void:
	var save_src := FileAccess.get_file_as_string("res://platform/game_save.gd")
	var meta_src := FileAccess.get_file_as_string("res://platform/game_save_meta.gd")
	var coll_src := FileAccess.get_file_as_string("res://platform/game_save_collection.gd")
	var codex_src := FileAccess.get_file_as_string("res://sim/codex_collection.gd")
	var bridge_src := FileAccess.get_file_as_string("res://view/run_save_bridge.gd")
	var list_src := FileAccess.get_file_as_string("res://view/collection_list.gd")
	var cards_src := FileAccess.get_file_as_string("res://view/collection_cards.gd")
	## GameSave public 方法仍 ≤40（不新增 public 方法，饰品块走 GameSaveCollection 直调）
	var public_count := 0
	for line in save_src.split("\n"):
		if line.begins_with("func ") and not line.begins_with("func _"):
			public_count += 1
	assert_lte(public_count, 40, "GameSave public 方法 ≤40（实际 %d）" % public_count)
	assert_true(save_src.find("record_seen_items") < 0, "不新增 GameSave public 方法")
	assert_true(meta_src.find('"seen_items"') >= 0, "GameSaveMeta 默认/规范化含 seen_items")
	assert_true(
		coll_src.find("static func record_seen_items(") >= 0, "GameSaveCollection.record_seen_items"
	)
	assert_true(coll_src.find("static func seen_items(") >= 0, "GameSaveCollection.seen_items")
	for fn in [
		"static func item_pool_ids(",
		"static func item_total(",
		"static func item_collected_count(",
		"static func item_is_seen(",
		"static func item_is_full(",
	]:
		assert_true(codex_src.find(fn) >= 0, "CodexCollection 含 %s" % fn)
	assert_true(bridge_src.find("_record_seen_items") >= 0, "RunSaveBridge 写入 seen_items")
	assert_true(
		list_src.find('"seen_items": CodexCollection.item_seen_ids(host._meta)') >= 0,
		"collection_list 传 seen_items"
	)
	assert_true(list_src.find('"is_item_seen"') >= 0, "collection_list 传 is_item_seen")
	assert_true(
		cards_src.find("func make_item_card(host, item_id: String, unseen: bool = false)") >= 0
	)
	assert_true(cards_src.find("ItemUnseen_%s") >= 0, "饰品卡建 ItemUnseen_<id> 角标")
	assert_true(cards_src.find("CodexUnitsParts.make_unseen_chip(") >= 0, "复用 make_unseen_chip")
	## 行数红线维持
	assert_lte(_count_lines(meta_src), 105, "game_save_meta.gd ≤105 行")
	assert_lte(_count_lines(list_src), 70, "collection_list.gd ≤70 行")


func _count_lines(src: String) -> int:
	var lines := src.split("\n")
	while lines.size() > 0 and (lines[lines.size() - 1] == "" or lines[lines.size() - 1] == "\n"):
		lines.remove_at(lines.size() - 1)
	return lines.size()


class FakeRun:
	extends RefCounted
	var offers: Array = []
	var field_calls := 0
	var bench_calls := 0

	func shop_offers() -> Array:
		return offers

	func field_piece(_slot: int) -> Dictionary:
		field_calls += 1
		return {}

	func bench_count() -> int:
		bench_calls += 1
		return 0

	func bench_piece(_index: int) -> Dictionary:
		return {}
