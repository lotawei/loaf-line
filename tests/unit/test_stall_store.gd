extends GutTest

## 摊位 2/4（stall-store）：商品表 data/stall/offers.json + StallOffers 拥有/佩戴逻辑 +
## GameSave meta.stall_owned / stall_equipped 规范化与 stall_* API +
## content_text 覆写（en_US 英文 / zh_CN 原数据回退）+ 双表 stall.* 静态文案。

const OFFERS_PATH := "res://data/stall/offers.json"


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	GameAssets.clear_cache()
	I18n.reset()


func after_each() -> void:
	GameAssets.clear_cache()
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _disk_doc() -> Dictionary:
	assert_true(FileAccess.file_exists(OFFERS_PATH), "缺 data/stall/offers.json")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(OFFERS_PATH))
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "offers.json 须是 JSON 对象")
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


func test_offers_table_schema_order_and_find() -> void:
	var doc := _disk_doc()
	assert_eq(StallOffers.validate(doc), [], "盘上 offers.json 通过校验")
	var offers := StallOffers.offers()
	assert_eq(offers.size(), 3, "3 件称号商品")
	assert_eq(
		offers.map(func(o: Dictionary) -> String: return str(o.get("id", ""))),
		["title_nap_master", "title_floor_regular", "title_shop_legend"],
		"按 order 1/2/3 排序"
	)
	var prices: Array = []
	for raw in offers:
		var offer: Dictionary = raw
		assert_eq(str(offer.get("kind", "")), "title", "纯外观称号")
		assert_true(str(offer.get("name", "")) != "", "name 非空")
		assert_true(str(offer.get("desc", "")) != "", "desc 非空")
		prices.append(int(offer.get("price", -1)))
	assert_eq(prices, [3, 5, 8], "价格 3 / 5 / 8 金")
	assert_eq(str(StallOffers.find("title_floor_regular").get("name", "")), "地板常客")
	assert_eq(StallOffers.find("nope"), {}, "未知 id → {}")
	assert_eq(StallOffers.find(""), {}, "空 id → {}")


func test_bad_offers_table_degrades_gracefully() -> void:
	GameAssets._json_cache[OFFERS_PATH] = {}
	assert_eq(StallOffers.offers(), [], "缺 schema → 空表不崩")
	GameAssets._json_cache[OFFERS_PATH] = {"schema_version": 99, "offers": [{"id": "x"}]}
	assert_eq(StallOffers.offers(), [], "未知 schema 版本 → 空表")
	var bad := {
		"schema_version": 1,
		"offers":
		[
			{"id": "ok_a", "kind": "title", "price": 2, "order": 2, "name": "A", "desc": "d"},
			{"id": "ok_a", "kind": "title", "price": 2, "order": 1, "name": "重复", "desc": "d"},
			{"id": "no_desc", "kind": "title", "price": 1, "order": 3, "name": "缺 desc"},
			{"id": "neg", "kind": "title", "price": -1, "order": 4, "name": "负价", "desc": "d"},
			"oops",
		],
	}
	GameAssets._json_cache[OFFERS_PATH] = bad
	var offers := StallOffers.offers()
	assert_eq(offers.size(), 1, "坏条目/重复 id 跳过，只留 ok_a")
	assert_eq(str((offers[0] as Dictionary).get("id", "")), "ok_a", "重复 id 保留第一条")
	var errors := StallOffers.validate(bad)
	assert_true(errors.size() >= 3, "validate 报出坏条目：%s" % str(errors))
	GameAssets.clear_cache()
	assert_eq(StallOffers.offers().size(), 3, "清缓存后重读盘上表")


func test_buy_deducts_coins_and_marks_owned_without_auto_equip() -> void:
	var meta := {"coins": 5, "stall_owned": [], "stall_equipped": ""}
	assert_true(StallOffers.buy(meta, "title_nap_master"), "余额足 → 买成功")
	assert_eq(int(meta["coins"]), 2, "扣 3 金")
	assert_eq(meta["stall_owned"], ["title_nap_master"], "写 owned")
	assert_eq(str(meta["stall_equipped"]), "", "不自动佩戴")
	assert_false(StallOffers.buy(meta, "title_nap_master"), "已拥有不能再买")
	assert_eq(int(meta["coins"]), 2, "重复买不扣款")
	assert_false(StallOffers.buy(meta, "title_floor_regular"), "余额 2 < 5 买不起")
	assert_eq(int(meta["coins"]), 2, "买不起不扣款")
	assert_eq(meta["stall_owned"], ["title_nap_master"], "买不起不写 owned")
	assert_false(StallOffers.buy(meta, "nope"), "无此商品 false")


func test_can_afford_and_gap() -> void:
	var meta := {"coins": 4, "stall_owned": [], "stall_equipped": ""}
	assert_true(StallOffers.can_afford(meta, "title_nap_master"), "4 ≥ 3 可买")
	assert_false(StallOffers.can_afford(meta, "title_floor_regular"), "4 < 5 不可买")
	assert_eq(StallOffers.gap(meta, "title_nap_master"), 0, "够钱 gap 0")
	assert_eq(StallOffers.gap(meta, "title_floor_regular"), 1, "还差 1 金")
	assert_eq(StallOffers.gap(meta, "title_shop_legend"), 4, "还差 4 金")
	assert_false(StallOffers.can_afford(meta, "nope"), "未知商品不可买")
	assert_false(StallOffers.can_afford({"coins": -10}, "title_nap_master"), "负余额不可买")


func test_equip_requires_owned_and_equipped_title() -> void:
	var meta := {"coins": 0, "stall_owned": [], "stall_equipped": ""}
	assert_false(StallOffers.equip(meta, "title_nap_master"), "未拥有不能佩戴")
	assert_eq(str(meta["stall_equipped"]), "", "未拥有不写 equipped")
	meta["coins"] = 3
	assert_true(StallOffers.buy(meta, "title_nap_master"))
	assert_true(StallOffers.equip(meta, "title_nap_master"), "已拥有可佩戴")
	assert_eq(str(meta["stall_equipped"]), "title_nap_master")
	assert_eq(StallOffers.equipped_id(meta), "title_nap_master")
	assert_eq(StallOffers.equipped_title(meta), "午睡冠军", "zh_CN 取表内原文")
	assert_true(StallOffers.equip(meta, "title_nap_master"), "重复佩戴幂等 true")
	assert_true(StallOffers.unequip(meta))
	assert_eq(StallOffers.equipped_id(meta), "", "取消佩戴 → 空")
	assert_eq(StallOffers.equipped_title(meta), "", "未佩戴称号文本空串")


func test_meta_normalization_of_owned_and_equipped() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	var fresh := save.load_meta()
	assert_eq(fresh.get("stall_owned", []), [], "新存档 stall_owned = []")
	assert_eq(str(fresh.get("stall_equipped", "x")), "", '新存档 stall_equipped = ""')
	store.save(GameSave.SLOT_META, {"tutorial_done": true})
	assert_eq(save.load_meta().get("stall_owned", []), [], "老存档缺字段回落默认")
	assert_eq(str(save.load_meta().get("stall_equipped", "x")), "")
	(
		store
		. save(
			GameSave.SLOT_META,
			{
				"stall_owned":
				["title_shop_legend", "title_nap_master", "title_shop_legend", 7, ""],
				"stall_equipped": "title_floor_regular",
			}
		)
	)
	var loaded := save.load_meta()
	assert_eq(
		loaded.get("stall_owned", []), ["title_nap_master", "title_shop_legend"], "owned 去重排序、垃圾项丢掉"
	)
	assert_eq(str(loaded.get("stall_equipped", "x")), "", "equipped 不在 owned → 回落空串")
	store.save(
		GameSave.SLOT_META,
		{"stall_owned": ["title_nap_master"], "stall_equipped": "title_nap_master"}
	)
	assert_eq(str(save.load_meta().get("stall_equipped", "")), "title_nap_master", "owned 里的可佩戴")
	store.save(GameSave.SLOT_META, {"stall_owned": ["gone_offer"], "stall_equipped": "gone_offer"})
	assert_eq(str(save.load_meta().get("stall_equipped", "x")), "", "商品已不存在 → 回落空串")
	save.save_meta({"stall_owned": "oops", "stall_equipped": 5})
	assert_eq(save.load_meta().get("stall_owned", []), [], "save_meta 同样规范化垃圾值")
	assert_eq(str(save.load_meta().get("stall_equipped", "x")), "")


func test_game_save_stall_api_buy_equip_unequip_and_titles() -> void:
	var save := GameSave.new(MemorySaveStore.new())
	assert_false(save.stall_buy("title_nap_master"), "0 金买不起")
	assert_eq(save.stall_owned(), [])
	save.add_coins(10)
	assert_true(save.stall_can_afford("title_nap_master"), "10 金买得起 3 金")
	assert_true(save.stall_buy("title_nap_master"))
	assert_eq(save.stall_owned(), ["title_nap_master"], "owned 落盘")
	assert_eq(int(save.load_meta().get("coins", -1)), 7, "余额 10 - 3 = 7 落盘")
	assert_eq(save.stall_equipped(), "", "买后不自动佩戴")
	assert_false(save.stall_equip("title_floor_regular"), "未拥有不能佩戴")
	assert_true(save.stall_equip("title_nap_master"))
	assert_eq(save.stall_equipped(), "title_nap_master")
	assert_eq(save.stall_equipped_title(), "午睡冠军")
	assert_true(I18n.set_locale("en_US"))
	assert_eq(save.stall_equipped_title(), "Nap Champion", "en_US 内容覆写明文")
	I18n.reset()
	assert_true(save.stall_unequip())
	assert_eq(save.stall_equipped(), "", "取消佩戴落盘")
	assert_eq(save.stall_equipped_title(), "", "未佩戴 → 空串")


func test_en_us_content_override_and_zh_fallback() -> void:
	assert_eq(I18n.content_text("stall", "title_nap_master", "name", "午睡冠军"), "午睡冠军")
	assert_eq(StallOffers.text("title_shop_legend", "name"), "货架传说", "默认 zh_CN 取表内原文")
	assert_true(I18n.set_locale("en_US"))
	assert_eq(StallOffers.text("title_nap_master", "name"), "Nap Champion")
	assert_eq(StallOffers.text("title_floor_regular", "name"), "Floor Regular")
	assert_eq(StallOffers.text("title_shop_legend", "name"), "Shelf Legend")
	for raw in StallOffers.offers():
		var offer: Dictionary = raw
		var offer_id := str(offer.get("id", ""))
		var desc := StallOffers.text(offer_id, "desc")
		assert_true(desc != "", "英文 desc 非空：%s" % offer_id)
		assert_true(desc != str(offer.get("desc", "")), "英文 desc 是覆写：%s" % offer_id)
	assert_eq(StallOffers.text("title_nap_master", "bogus"), "", "非 name/desc 字段 → 空串")
	assert_eq(StallOffers.text("nope", "name"), "", "未知商品 → 空串")
	assert_eq(I18n.missing_keys(), [], "摊位内容文本不记 missing_keys")


func test_stall_static_copy_in_both_tables() -> void:
	var zh := GameAssets.json("res://data/i18n/zh_CN.json").get("strings", {}) as Dictionary
	var en := GameAssets.json("res://data/i18n/en_US.json").get("strings", {}) as Dictionary
	var keys: Array = []
	for key in zh.keys():
		if str(key).begins_with("stall."):
			keys.append(str(key))
	keys.sort()
	assert_true(keys.size() >= 12, "摊位静态文案齐备：%s" % str(keys))
	var cjk := RegEx.new()
	cjk.compile("[\\x{4e00}-\\x{9fff}]")
	var re := RegEx.new()
	re.compile("\\{[a-z_]+\\}")
	for key in keys:
		assert_true(en.has(key), "en_US 有 key：%s" % key)
		var en_text := str(en.get(key, ""))
		assert_true(en_text.strip_edges() != "", "英文值非空：%s" % key)
		assert_null(cjk.search(en_text), "英文值无中文残留：%s" % key)
		var zh_ph: Array = []
		for m in re.search_all(str(zh.get(key, ""))):
			zh_ph.append(m.get_string())
		zh_ph.sort()
		var en_ph: Array = []
		for m in re.search_all(en_text):
			en_ph.append(m.get_string())
		en_ph.sort()
		assert_eq(zh_ph, en_ph, "占位符一致：%s" % key)
