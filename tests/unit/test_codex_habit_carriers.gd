extends GutTest

## codex-habit-carriers：图鉴·羁绊卡显示携带棋子名单（只读展示，不改规则）。
## 名单只算 pool_24（按池顺序）、不含池外单位；未知 habit / 无携带者不建节点；
## 文案走 I18n.content_text("units") + 新增 collection.habit_carriers（双表）。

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


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _host(catalog: UnitCatalog) -> CollectionScreen:
	var host := CollectionScreen.new()
	host._catalog = catalog
	host._meta = {}
	return host


func _pool_carriers(catalog: UnitCatalog, habit_id: String) -> Array:
	var out: Array = []
	for raw in CodexCollection.pool_ids():
		var uid := str(raw)
		if not catalog.has_unit(uid):
			continue
		var def: Dictionary = catalog.get_unit(uid)
		var habits: Variant = def.get("habits", [])
		if typeof(habits) == TYPE_ARRAY and (habits as Array).has(habit_id):
			out.append(uid)
	return out


func _unit_name(catalog: UnitCatalog, unit_id: String) -> String:
	return I18n.content_text(
		"units", unit_id, "name", str(catalog.get_unit(unit_id).get("name", unit_id))
	)


func _cjk_count(text: String) -> int:
	var re := RegEx.new()
	re.compile("[\\x{4e00}-\\x{9fff}]")
	return re.search_all(text).size()


func _build_page(host_size: Vector2) -> Control:
	var host := Control.new()
	host.size = host_size
	add_child_autofree(host)
	_screen_ref = CollectionScreen.new()
	var page := _screen_ref.build(host, {"meta": {}, "on_back": func() -> void: pass})
	page.visible = true
	return page


func test_carrier_ids_match_pool_units_for_every_habit() -> void:
	var catalog := _catalog()
	assert_eq(catalog.habit_ids().size(), 9, "9 条羁绊")
	for raw_hid in catalog.habit_ids():
		var hid := str(raw_hid)
		var expected := _pool_carriers(catalog, hid)
		assert_false(expected.is_empty(), "池内每条羁绊都有携带者：%s" % hid)
		assert_eq(
			CollectionCards.habit_carrier_ids(catalog, hid),
			expected,
			"携带者==pool_24 按池顺序过滤：%s" % hid
		)


func test_carriers_exclude_units_outside_pool() -> void:
	var catalog := _catalog()
	var pool: Array = CodexCollection.pool_ids()
	var outside: Array = []
	for raw in catalog.unit_ids():
		var uid := str(raw)
		if pool.has(uid) or not catalog.has_unit(uid):
			continue
		var def: Dictionary = catalog.get_unit(uid)
		var habits: Variant = def.get("habits", [])
		if typeof(habits) != TYPE_ARRAY or (habits as Array).is_empty():
			continue
		for raw_hid in habits as Array:
			outside.append([uid, str(raw_hid)])
	assert_false(outside.is_empty(), "数据里确有池外单位带羁绊（reserve），断言才有意义")
	for pair in outside:
		var ids := CollectionCards.habit_carrier_ids(catalog, str(pair[1]))
		assert_false(ids.has(str(pair[0])), "池外单位 %s 不进 %s 携带名单" % [str(pair[0]), str(pair[1])])


func test_habit_card_shows_carriers_line_before_tiers() -> void:
	var catalog := _catalog()
	var host := _host(catalog)
	var card := CollectionCards.make_habit_card(host, "nap")
	add_child_autofree(card)
	var label := card.find_child("HabitCarriers_nap", true, false) as Label
	assert_not_null(label, "羁绊卡应有 HabitCarriers_nap 节点")
	if label == null:
		return
	var ids := CollectionCards.habit_carrier_ids(catalog, "nap")
	var names := CollectionCards.habit_carrier_names(catalog, "nap")
	assert_eq(names.size(), ids.size(), "名字与 id 一一对应")
	assert_eq(str(names[0]), _unit_name(catalog, str(ids[0])), "名字走 content_text 当前语言")
	assert_eq(
		label.text,
		I18n.t("collection.habit_carriers", {"names": " · ".join(PackedStringArray(names))}),
		"文案走 collection.habit_carriers + 「 · 」连接"
	)
	assert_eq(label.text, "携带：呼噜棉棉 · 水豚随波 · 猫头鹰歪头 · 鼹鼠迷糊", "zh_CN 逐字基线")
	assert_eq(label.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART, "长名单自动换行")
	var col := label.get_parent()
	var carriers_idx := label.get_index()
	var tier_idx := -1
	for i in col.get_child_count():
		if str(col.get_child(i).name) == "HabitTier_nap_0":
			tier_idx = i
	assert_true(tier_idx >= 0, "tier 行仍在")
	assert_true(carriers_idx < tier_idx, "携带行在 HabitDesc 之后、tier 行之前")
	for raw_hid in catalog.habit_ids():
		var hid := str(raw_hid)
		var c := CollectionCards.make_habit_card(host, hid)
		add_child_autofree(c)
		assert_not_null(c.find_child("HabitCarriers_%s" % hid, true, false), "每条羁绊都列携带者：%s" % hid)


func test_unknown_habit_has_no_carriers_line() -> void:
	var catalog := _catalog()
	var card := CollectionCards.make_habit_card(_host(catalog), "no_such_habit")
	add_child_autofree(card)
	assert_null(card.find_child("HabitCarriers_no_such_habit", true, false), "未知 habit 不建携带行")
	assert_null(card.find_child("HabitCarriers_", true, false), "不建空 id 携带行")


func test_carriers_en_us_use_english_names_without_cjk() -> void:
	assert_true(I18n.set_locale("en_US"))
	var catalog := _catalog()
	var card := CollectionCards.make_habit_card(_host(catalog), "laoyoutiao")
	add_child_autofree(card)
	var label := card.find_child("HabitCarriers_laoyoutiao", true, false) as Label
	assert_not_null(label)
	if label == null:
		return
	assert_eq(_cjk_count(label.text), 0, "en_US 无中文残留：%s" % label.text)
	assert_true(label.text.begins_with("Carried by: "), "en_US 前缀走 collection.habit_carriers")
	for raw_id in CollectionCards.habit_carrier_ids(catalog, "laoyoutiao"):
		var en_name := _unit_name(catalog, str(raw_id))
		assert_eq(_cjk_count(en_name), 0, "英文棋子名无中文：%s" % en_name)
		assert_true(label.text.find(en_name) >= 0, "英文名单含 %s" % en_name)


func test_carriers_line_fits_720_canvas_zh_and_en() -> void:
	for locale in ["zh_CN", "en_US"]:
		I18n.set_locale(locale)
		var page := _build_page(Vector2(720, 1560))
		(page.find_child("BtnTab_habits", true, false) as Button).pressed.emit()
		await get_tree().process_frame
		var catalog := _catalog()
		for raw_hid in catalog.habit_ids():
			var hid := str(raw_hid)
			var label := page.find_child("HabitCarriers_%s" % hid, true, false) as Label
			assert_not_null(label, "%s 携带行存在：%s" % [locale, hid])
			if label == null:
				continue
			if label.get_combined_minimum_size().x > 664.0:
				assert_true(
					false,
					(
						"%s %s 携带行最小宽 %.1f 超 664"
						% [
							locale,
							hid,
							label.get_combined_minimum_size().x,
						]
					)
				)
			if label.global_position.x + label.size.x > 720.0 + 0.5:
				assert_true(
					false,
					(
						"%s %s 携带行越出 720 画布：right=%.1f"
						% [
							locale,
							hid,
							label.global_position.x + label.size.x,
						]
					)
				)
		page.queue_free()
		await get_tree().process_frame
