extends GutTest

## 42 只棋子数据字段定齐，从 data/ 加载：24 只 MVP + 处世哲学首批 6 只 + 第二批 6 只 + 第三批 6 只。
## 前 24 只为当前商店池，其余 18 只旧 MVP 数据不进池（见表末与 data/roster/reserve.json）。


func test_roster_has_thirty_named_units_with_stats_and_skills() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var expected := _expected_roster()
	assert_eq(catalog.unit_ids().size(), 42, "应有 42 只棋子（24 MVP + 处世哲学三批各 6）")
	assert_eq(catalog.unit_ids(), _sorted_ids(expected), "棋子 id 应与策划名单一致")
	for row in expected:
		var unit_id: String = row["id"]
		assert_true(catalog.has_unit(unit_id), "缺少棋子 %s" % unit_id)
		var unit: Dictionary = catalog.get_unit(unit_id)
		assert_eq(str(unit.get("name", "")), row["name"], "%s 中文名应对齐策划" % unit_id)
		assert_eq(str(unit.get("rarity", "")), row["rarity"])
		assert_eq(unit.get("habits", []), row["habits"])
		assert_eq(str(unit.get("preferred_row", "")), row["row"])
		assert_eq(int(unit.get("atk", -1)), row["atk"])
		assert_eq(int(unit.get("hp", -1)), row["hp"])
		assert_eq(str(unit.get("skill_id", "")), row["skill_id"])
		assert_true(catalog.has_skill(str(unit["skill_id"])), "%s 技能数据缺失" % unit_id)


func test_rarity_counts_and_mid_row_are_preferences_only() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var counts := {"common": 0, "uncommon": 0, "rare": 0}
	var mid_count := 0
	for unit_id in catalog.unit_ids():
		var unit: Dictionary = catalog.get_unit(unit_id)
		var rarity := str(unit.get("rarity", ""))
		assert_true(counts.has(rarity), "%s 稀有度非法" % unit_id)
		counts[rarity] = int(counts[rarity]) + 1
		var row := str(unit.get("preferred_row", ""))
		assert_true(row in ["front", "mid", "back"], "%s 站位偏好非法" % unit_id)
		if row == "mid":
			mid_count += 1
	assert_eq(int(counts["common"]), 14, "常见：MVP 8 + 处世哲学首批 2 + 第二批 2 + 第三批 2")
	assert_eq(int(counts["uncommon"]), 16, "少见：MVP 8 + 处世哲学首批 2 + 第二批 2 + 第三批 4")
	assert_eq(int(counts["rare"]), 12, "稀有：MVP 8 + 处世哲学首批 2 + 第二批 2")
	assert_eq(mid_count, 11, "策划表中位：MVP 7 + 黄鼠狼/海豚 + 松鼠/小马，不是第三排")


func test_lean_loop_stats_match_design_draft() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	assert_eq(catalog.get_unit("snore_cotton")["atk"], 2)
	assert_eq(catalog.get_unit("snore_cotton")["hp"], 5)
	assert_eq(catalog.get_unit("snore_cotton")["name"], "呼噜棉棉")
	assert_eq(catalog.get_unit("possum_flop")["atk"], 2)
	assert_eq(catalog.get_unit("possum_flop")["hp"], 4)
	assert_eq(catalog.get_unit("hamster_cheek")["atk"], 2)
	assert_eq(catalog.get_unit("hamster_cheek")["hp"], 3)
	assert_eq(catalog.get_unit("corgi_wiggle")["atk"], 2)
	assert_eq(catalog.get_unit("corgi_wiggle")["hp"], 4)
	assert_eq(catalog.get_unit("otter_towel")["atk"], 2)
	assert_eq(catalog.get_unit("otter_towel")["hp"], 5)
	assert_eq(catalog.get_unit("sparrow_chorus")["atk"], 3)
	assert_eq(catalog.get_unit("sparrow_chorus")["hp"], 3)


func _sorted_ids(expected: Array) -> Array[String]:
	var ids: Array[String] = []
	for row in expected:
		ids.append(str(row["id"]))
	ids.sort()
	return ids


func _expected_roster() -> Array:
	return [
		_u("snore_cotton", "呼噜棉棉", "common", ["nap", "fluffy"], "front", 2, 5, "yawn"),
		_u("possum_flop", "负鼠翻车", "common", ["playdead"], "front", 2, 4, "play_dead"),
		_u("hamster_cheek", "仓鼠腮帮", "common", ["glutton"], "back", 2, 3, "share_treat"),
		_u("sheep_cloud", "绵羊云朵", "common", ["fluffy"], "front", 1, 6, "cloud_fleece"),
		_u("otter_towel", "水獭毛巾", "common", ["soggy"], "front", 2, 5, "wet_towel"),
		_u("sparrow_chorus", "麻雀合唱", "common", ["lively"], "back", 3, 3, "chorus_distract"),
		_u("corgi_wiggle", "柯基摇摇", "common", ["fluffy", "lively"], "back", 2, 4, "tail_guard"),
		_u("frog_raincoat", "青蛙雨衣", "common", ["soggy"], "back", 2, 4, "raincoat"),
		_u("sloth_mochi", "树懒年糕", "uncommon", ["nap"], "front", 4, 7, "heavy_yawn"),
		_u("redpanda_bamboo", "小熊猫竹筒", "uncommon", ["glutton", "nap"], "mid", 3, 6, "gnaw_bamboo"),
		_u("hedgehog_yarn", "刺猬线团", "uncommon", ["fluffy"], "mid", 3, 5, "yarn_tangle"),
		_u("duck_boots", "鸭鸭雨靴", "uncommon", ["soggy", "lively"], "mid", 3, 5, "puddle_stomp"),
		_u("meerkat_sentry", "狐獴哨兵", "uncommon", ["lively"], "back", 3, 4, "lookout"),
		_u(
			"bunny_slipper", "兔兔拖鞋", "uncommon", ["playdead", "fluffy"], "mid", 3, 5, "slipper_flop"
		),
		_u(
			"pigeon_bread",
			"鸽子面包",
			"uncommon",
			["glutton", "lively"],
			"back",
			2,
			5,
			"sprinkle_crumbs"
		),
		_u("lizard_sun", "蜥蜴日光", "uncommon", ["nap", "soggy"], "front", 3, 6, "sunbathe"),
		_u("koala_pillow", "考拉抱枕", "rare", ["nap", "fluffy"], "mid", 3, 8, "pillow_hug"),
		_u("tanuki_teahouse", "狸猫茶屋", "rare", ["glutton", "playdead"], "front", 4, 7, "belly_burp"),
		_u("alpaca_scarf", "羊驼围巾", "rare", ["fluffy", "lively"], "mid", 3, 7, "lend_scarf"),
		_u("seal_bathtub", "海豹浴缸", "rare", ["soggy", "nap"], "front", 3, 9, "bathtub_soak"),
		_u("penguin_slide", "企鹅滑梯", "rare", ["lively", "soggy"], "mid", 4, 6, "slide_bump"),
		_u("cat_box", "猫猫纸箱", "rare", ["playdead", "nap"], "back", 4, 5, "box_hide"),
		_u("panda_dumpling", "熊猫团子", "rare", ["glutton", "fluffy"], "front", 4, 8, "roll_dumpling"),
		_u(
			"sugar_glider_mail",
			"蜜袋鼯邮差",
			"rare",
			["lively", "playdead"],
			"back",
			3,
			5,
			"deliver_mail"
		),
		## 处世哲学首批 6 只（docs/design/philosophy-skills.md 第 4 节）：进 lean 商店池（12 池）
		_u("capybara_drift", "水豚随波", "uncommon", ["nap", "tianmingren"], "back", 2, 6, "blend_in"),
		_u("whale_float", "鲸鱼浮浮", "rare", ["soggy", "tangpingxue"], "front", 2, 9, "lay_flat"),
		_u(
			"shiba_sigh",
			"柴犬叹气",
			"common",
			["glutton", "tangpingxue"],
			"back",
			2,
			5,
			"learned_helplessness"
		),
		_u("owl_tilt", "猫头鹰歪头", "rare", ["nap", "laoyoutiao"], "back", 3, 5, "fool_immunity"),
		_u("fox_envy", "狐狸眼红", "uncommon", ["lively", "laoyoutiao"], "back", 3, 4, "curse_envy"),
		_u(
			"snakehead_guard",
			"乌鳢护崽",
			"common",
			["soggy", "tianmingren"],
			"front",
			2,
			5,
			"sacrifice_shield"
		),
		## 处世哲学第二批 6 只（docs/design/philosophy-skills.md §5.1）：只落数据 + 技能，尚未进 lean 池
		_u("beaver_grind", "河狸卷王", "uncommon", ["soggy", "laoyoutiao"], "front", 3, 6, "over_work"),
		_u(
			"raccoon_balance", "浣熊端水", "rare", ["glutton", "laoyoutiao"], "back", 2, 6, "link_water"
		),
		_u(
			"weasel_karma",
			"黄鼠狼讨债",
			"uncommon",
			["lively", "tianmingren"],
			"mid",
			3,
			5,
			"karma_debt"
		),
		_u("pig_fortune", "福气猪", "common", ["glutton", "tianmingren"], "front", 2, 6, "fortune"),
		_u("dolphin_grace", "海豚渡水", "rare", ["soggy", "tangpingxue"], "mid", 3, 8, "enlighten"),
		_u("mole_blur", "鼹鼠迷糊", "common", ["nap", "tangpingxue"], "back", 2, 4, "blur_counter"),
		## 处世哲学第三批 6 只（docs/design/m2-roster-stages-leaders.md §A.3 #19-24）：进 24 池
		_u(
			"squirrel_hoard",
			"松鼠攒攒",
			"uncommon",
			["fluffy", "laoyoutiao"],
			"mid",
			3,
			5,
			"hoard_charge"
		),
		_u(
			"pony_misstep",
			"小马失蹄",
			"uncommon",
			["lively", "tianmingren"],
			"mid",
			3,
			6,
			"misstep_swing"
		),
		_u(
			"ostrich_cover",
			"鸵鸟埋头",
			"uncommon",
			["playdead", "tangpingxue"],
			"back",
			3,
			5,
			"head_in_sand"
		),
		_u("badger_grit", "獾獾硬撑", "uncommon", ["fluffy", "tianmingren"], "front", 3, 7, "last_man"),
		_u("snake_extra", "画蛇添足", "common", ["lively", "laoyoutiao"], "front", 2, 5, "extra_step"),
		_u(
			"snail_wait",
			"蜗牛慢慢",
			"common",
			["playdead", "tangpingxue"],
			"back",
			2,
			6,
			"still_counter"
		),
	]


func _u(
	id: String,
	name: String,
	rarity: String,
	habits: Array,
	row: String,
	atk: int,
	hp: int,
	skill_id: String
) -> Dictionary:
	return {
		"id": id,
		"name": name,
		"rarity": rarity,
		"habits": habits,
		"row": row,
		"atk": atk,
		"hp": hp,
		"skill_id": skill_id,
	}
