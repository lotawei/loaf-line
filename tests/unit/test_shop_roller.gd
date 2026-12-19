extends GutTest

## 商店抽卡管线抽象 + 随机策略扩展点：
##   - ShopRoller parity（重构前抓的 20 seeds × 6 回合 shop_offers fixture）
##   - ForceUnitModifier / UnitRateUpModifier / RarityBiasModifier 行为与非法数据忽略报告
##   - data/roll_modifiers 读取校验；命名 RNG 流不动主 rng；RunLoop 端到端入口

const Runner := preload("res://scripts/balance_probe_runner.gd")
const PARITY_FIXTURE := "res://tests/fixtures/shop_roll_parity.json"
const MODIFIER_DIR := "res://data/roll_modifiers"

var _catalog: UnitCatalog
var _item_catalog: ItemCatalog
var _pool_ids: Array


func before_each() -> void:
	_catalog = UnitCatalog.new()
	_catalog.load_all()
	_item_catalog = ItemCatalog.new()
	_item_catalog.load_all()
	_pool_ids = RosterCatalog.pool_ids("pool_24")


func _make_item_offer(item_id: String) -> Dictionary:
	var item: Dictionary = _item_catalog.get_item(item_id)
	return {
		"unit_id": "",
		"item_id": item_id,
		"name": str(item.get("name", item_id)),
		"star": 0,
		"price": int(item.get("price", 2)),
		"sold": false,
		"frozen": false,
	}


func _ctx(seed_value: int = 7, band: Array = [100, 0, 0]) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return {
		"shop": [],
		"carried_frozen": [],
		"forced_items": [],
		"force_snack": false,
		"rng": rng,
		"catalog": _catalog,
		"item_catalog": _item_catalog,
		"make_item_offer": Callable(self, "_make_item_offer"),
		"round_index": 1,
		"pool_ids": _pool_ids,
		"band": band.duplicate(),
		"modifiers": [],
		"master_seed": seed_value,
	}


func _new_run(seed_value: int) -> RunLoop:
	var run := RunLoop.new(_catalog)
	run.start_run(seed_value)
	return run


func _normalize(offers: Array) -> Array:
	var out: Array = []
	for offer in offers:
		(
			out
			. append(
				{
					"unit_id": str(offer.get("unit_id", "")),
					"item_id": str(offer.get("item_id", "")),
					"name": str(offer.get("name", "")),
					"star": int(offer.get("star", 0)),
					"price": int(offer.get("price", 0)),
					"sold": bool(offer.get("sold", false)),
					"frozen": bool(offer.get("frozen", false)),
				}
			)
		)
	return out


func _normalize_expected(offers: Array) -> Array:
	return _normalize(offers)


func _unit_ids(offers: Array) -> Array:
	var out: Array = []
	for offer in offers:
		out.append(str(offer.get("unit_id", "")))
	return out


func _count_id(offers: Array, unit_id: String) -> int:
	var n := 0
	for offer in offers:
		if str(offer.get("unit_id", "")) == unit_id:
			n += 1
	return n


func _frozen_offer(unit_id: String) -> Dictionary:
	return {
		"unit_id": unit_id,
		"item_id": "",
		"name": str(_catalog.get_unit(unit_id).get("name", unit_id)),
		"star": 1,
		"price":
		RunEconomy.price_for_rarity(str(_catalog.get_unit(unit_id).get("rarity", "common"))),
		"sold": false,
		"frozen": true,
	}


## —— A. parity ——
func test_parity_fixture_matches_current_shop_offers() -> void:
	var text := FileAccess.get_file_as_string(PARITY_FIXTURE)
	assert_ne(text, "", "parity fixture 必须存在")
	var parsed: Variant = JSON.parse_string(text)
	assert_true(typeof(parsed) == TYPE_DICTIONARY)
	var fixture: Dictionary = parsed
	var rounds_limit := int(fixture.get("rounds", 6))
	var runs: Array = fixture.get("runs", [])
	assert_eq(runs.size(), 20, "20 seeds")
	for entry in runs:
		var run_entry: Dictionary = entry
		var seed_value := int(run_entry["seed"])
		var expected_rounds: Array = run_entry["rounds"]
		var run := _new_run(seed_value)
		for round_index in rounds_limit:
			var want: Dictionary = expected_rounds[round_index]
			var got_entry := _normalize(run.shop_offers())
			assert_eq(
				JSON.stringify(got_entry),
				JSON.stringify(_normalize_expected(want["entry"])),
				"seed %d R%d 入口货架必须与重构前逐字节一致" % [seed_value, round_index + 1]
			)
			if round_index + 1 < rounds_limit:
				run.toggle_freeze_shop_slot(run.shop_offers().size() - 1)
			if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
				Runner._shop_phase(run, "accept", seed_value, round_index + 1)
			var got_after := _normalize(run.shop_offers())
			assert_eq(
				JSON.stringify(got_after),
				JSON.stringify(_normalize_expected(want["after"])),
				"seed %d R%d 买完/刷新后货架一致" % [seed_value, round_index + 1]
			)
			if not run.can_begin_battle():
				break
			run.begin_battle()
			while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
				run.step_battle()
			if int(run.snapshot()["phase"]) != RunLoop.Phase.SETTLE:
				break
			if round_index + 1 < rounds_limit:
				if not run.return_to_shop():
					break


func test_run_loop_default_roll_has_no_modifier_reports() -> void:
	var run := _new_run(7)
	assert_eq(run.debug("last_roll_reports"), [], "默认无 modifier → 无报告")
	assert_eq(run.shop_offers().size(), 5)


## —— B. ForceUnitModifier ——
func test_force_unit_default_places_on_last_slot() -> void:
	var ctx := _ctx(11, [100, 0, 0])
	ctx["modifiers"] = [ForceUnitModifier.new("snore_cotton", -1, 1)]
	var offers: Array = ShopRoller.new().roll(ctx)
	assert_eq(offers.size(), 5)
	assert_eq(str(offers[4].get("unit_id", "")), "snore_cotton", "默认优先末槽")
	assert_eq(_count_id(offers, "snore_cotton"), 1)
	assert_eq(ctx["reports"], [], "正常放入不应有报告")


func test_force_unit_explicit_slot_and_count() -> void:
	var ctx := _ctx(12, [100, 0, 0])
	ctx["modifiers"] = [ForceUnitModifier.new("mole_blur", 1, 1)]
	var offers: Array = ShopRoller.new().roll(ctx)
	assert_eq(str(offers[1].get("unit_id", "")), "mole_blur", "指定槽 1")
	var ctx_two := _ctx(12, [100, 0, 0])
	ctx_two["modifiers"] = [ForceUnitModifier.new("mole_blur", -1, 2)]
	var offers_two: Array = ShopRoller.new().roll(ctx_two)
	assert_eq(_count_id(offers_two, "mole_blur"), 2, "count=2 放两张")
	assert_eq(str(offers_two[3].get("unit_id", "")), "mole_blur")
	assert_eq(str(offers_two[4].get("unit_id", "")), "mole_blur")


func test_force_unit_respects_frozen_slot_and_falls_back() -> void:
	var ctx := _ctx(13, [100, 0, 0])
	ctx["shop"] = [_frozen_offer("possum_flop")]
	ctx["modifiers"] = [ForceUnitModifier.new("snore_cotton", 0, 1)]
	var offers: Array = ShopRoller.new().roll(ctx)
	assert_eq(str(offers[0].get("unit_id", "")), "possum_flop", "冻结格原位保留")
	assert_eq(str(offers[1].get("unit_id", "")), "snore_cotton", "指定格冻结 → 退到首个空槽")
	var hit := false
	for line in ctx["reports"]:
		if str(line).contains("指定槽位被冻结"):
			hit = true
	assert_true(hit, "降级应写入报告：%s" % str(ctx["reports"]))


func test_force_unit_respects_same_name_cap() -> void:
	var ctx := _ctx(14, [100, 0, 0])
	ctx["shop"] = [_frozen_offer("snore_cotton"), _frozen_offer("snore_cotton")]
	ctx["modifiers"] = [ForceUnitModifier.new("snore_cotton", -1, 1)]
	var offers: Array = ShopRoller.new().roll(ctx)
	assert_lte(_count_id(offers, "snore_cotton"), RunLoop.SHOP_MAX_COPIES, "同名上限 2")
	assert_eq(int(ctx["taken"].get("snore_cotton", 0)), 2)
	var hit := false
	for line in ctx["reports"]:
		if str(line).contains("上限"):
			hit = true
	assert_true(hit, "同名上限拦截应报告：%s" % str(ctx["reports"]))


func test_force_unit_full_shelf_reports_and_keeps_shelf() -> void:
	var ctx := _ctx(15, [100, 0, 0])
	var frozen: Array = []
	for uid in ["snore_cotton", "possum_flop", "hamster_cheek", "corgi_wiggle", "otter_towel"]:
		frozen.append(_frozen_offer(uid))
	ctx["shop"] = frozen
	ctx["modifiers"] = [ForceUnitModifier.new("mole_blur", -1, 1)]
	var offers: Array = ShopRoller.new().roll(ctx)
	assert_eq(offers.size(), 5, "满货架不被覆盖")
	assert_eq(_count_id(offers, "mole_blur"), 0)
	assert_true(str(ctx["reports"]).contains("未能放入"), "满架应报告：%s" % str(ctx["reports"]))


func test_force_unit_unknown_id_is_ignored_and_reported() -> void:
	var ctx := _ctx(16, [100, 0, 0])
	ctx["modifiers"] = [ForceUnitModifier.new("no_such_unit", -1, 1)]
	var offers: Array = ShopRoller.new().roll(ctx)
	assert_eq(offers.size(), 5)
	assert_true(str(ctx["reports"]).contains("未知 unit_id"), "未知 id 报告：%s" % str(ctx["reports"]))
	for uid in _unit_ids(offers):
		if str(uid) != "":
			assert_true(uid in _pool_ids, "货架仍只出池内单位")


func test_force_unit_override_keeps_main_rng_state() -> void:
	var base_ctx := _ctx(9, [100, 0, 0])
	base_ctx["slot_count"] = 1
	var mod_ctx := _ctx(9, [100, 0, 0])
	mod_ctx["slot_count"] = 1
	mod_ctx["modifiers"] = [ForceUnitModifier.new("mole_blur", -1, 1)]
	var base_offers: Array = ShopRoller.new().roll(base_ctx)
	var mod_offers: Array = ShopRoller.new().roll(mod_ctx)
	assert_eq(str(mod_offers[0].get("unit_id", "")), "mole_blur", "覆盖槽生效")
	assert_ne(str(base_offers[0].get("unit_id", "")), "mole_blur", "基线不是强制结果")
	assert_eq(int(mod_ctx["rng"].state), int(base_ctx["rng"].state), "主 rng 序列不位移")


## —— C. UnitRateUpModifier ——
func test_unit_rate_up_makes_target_more_frequent_deterministically() -> void:
	var base_total := 0
	var up_total := 0
	for seed_value in range(1, 41):
		var base_ctx := _ctx(seed_value, [100, 0, 0])
		var base_offers: Array = ShopRoller.new().roll(base_ctx)
		base_total += _count_id(base_offers, "mole_blur")
		var up_ctx := _ctx(seed_value, [100, 0, 0])
		up_ctx["modifiers"] = [UnitRateUpModifier.new("mole_blur", 4.0)]
		var up_offers: Array = ShopRoller.new().roll(up_ctx)
		up_total += _count_id(up_offers, "mole_blur")
		var repeat_ctx := _ctx(seed_value, [100, 0, 0])
		repeat_ctx["modifiers"] = [UnitRateUpModifier.new("mole_blur", 4.0)]
		var repeat_offers: Array = ShopRoller.new().roll(repeat_ctx)
		assert_eq(
			JSON.stringify(_unit_ids(repeat_offers)),
			JSON.stringify(_unit_ids(up_offers)),
			"同 seed 确定性"
		)
	assert_gt(up_total, base_total, "×4 后同 rare 桶出现次数应增加（%d > %d）" % [up_total, base_total])


func test_unit_rate_up_does_not_change_other_rarity_totals() -> void:
	var base_ctx := _ctx(21, [0, 100, 0])
	var base_offers: Array = ShopRoller.new().roll(base_ctx)
	var up_ctx := _ctx(21, [0, 100, 0])
	up_ctx["modifiers"] = [UnitRateUpModifier.new("mole_blur", 4.0)]
	var up_offers: Array = ShopRoller.new().roll(up_ctx)
	assert_eq(
		JSON.stringify(_unit_ids(up_offers)),
		JSON.stringify(_unit_ids(base_offers)),
		"目标不在 uncommon 桶 → 与基线完全一致"
	)


func test_unit_rate_up_stacks_and_keeps_main_rng_state() -> void:
	var base_ctx := _ctx(22, [100, 0, 0])
	var up_ctx := _ctx(22, [100, 0, 0])
	up_ctx["modifiers"] = [
		UnitRateUpModifier.new("mole_blur", 4.0), UnitRateUpModifier.new("mole_blur", 2.0)
	]
	var base_offers: Array = ShopRoller.new().roll(base_ctx)
	var up_offers: Array = ShopRoller.new().roll(up_ctx)
	assert_eq(up_offers.size(), base_offers.size())
	assert_almost_eq(float(up_ctx["rate_up"].get("mole_blur", 0.0)), 8.0, 0.001, "乘区叠加 ×8")
	assert_eq(int(up_ctx["rng"].state), int(base_ctx["rng"].state), "加权用独立命名流，主 rng 状态不变")


func test_unit_rate_up_supports_multiple_units() -> void:
	var ctx := _ctx(23, [100, 0, 0])
	ctx["modifiers"] = [UnitRateUpModifier.new("", 1.0, {"mole_blur": 4.0, "snore_cotton": 3.0})]
	ShopRoller.new().roll(ctx)
	assert_almost_eq(float(ctx["rate_up"].get("mole_blur", 0.0)), 4.0, 0.001)
	assert_almost_eq(float(ctx["rate_up"].get("snore_cotton", 0.0)), 3.0, 0.001)


func test_unit_rate_up_invalid_data_is_ignored_and_reported() -> void:
	var base_ctx := _ctx(24, [100, 0, 0])
	var base_offers: Array = ShopRoller.new().roll(base_ctx)
	var bad_ctx := _ctx(24, [100, 0, 0])
	bad_ctx["modifiers"] = [
		UnitRateUpModifier.new("no_such_unit", 4.0), UnitRateUpModifier.new("mole_blur", 0.0)
	]
	var bad_offers: Array = ShopRoller.new().roll(bad_ctx)
	assert_eq(
		JSON.stringify(_unit_ids(bad_offers)),
		JSON.stringify(_unit_ids(base_offers)),
		"非法 modifier 全部忽略 = 基线"
	)
	assert_gte(bad_ctx["reports"].size(), 2, "两条非法数据都应报告：%s" % str(bad_ctx["reports"]))


## —— D. RarityBiasModifier ——
func test_rarity_bias_scales_band_and_raises_rare_count() -> void:
	var inspect_ctx := _ctx(1, [10, 20, 30])
	var bias := RarityBiasModifier.new("common", 2.0, {"rare": 3.0})
	assert_eq(bias.validate(_pool_ids, _catalog), "")
	bias.before_roll(inspect_ctx)
	assert_eq(inspect_ctx["band"], [20, 20, 90], "按乘区改写 band")
	var base_rare := 0
	var bias_rare := 0
	for seed_value in range(1, 31):
		var base_ctx := _ctx(seed_value, [100, 1, 1])
		var base_offers: Array = ShopRoller.new().roll(base_ctx)
		base_rare += _count_rarity(base_offers, "rare")
		var bias_ctx := _ctx(seed_value, [100, 1, 1])
		bias_ctx["modifiers"] = [RarityBiasModifier.new("rare", 80.0)]
		var bias_offers: Array = ShopRoller.new().roll(bias_ctx)
		bias_rare += _count_rarity(bias_offers, "rare")
	assert_gt(bias_rare, base_rare, "稀有度偏置后 rare 更多（%d > %d）" % [bias_rare, base_rare])


func test_rarity_bias_invalid_is_ignored_and_reported() -> void:
	var ctx := _ctx(25, [100, 0, 0])
	ctx["modifiers"] = [
		RarityBiasModifier.new("legendary", 2.0), RarityBiasModifier.new("rare", -1.0)
	]
	var offers: Array = ShopRoller.new().roll(ctx)
	assert_eq(offers.size(), 5)
	assert_gte(ctx["reports"].size(), 2, "未知稀有度/负倍率均报告：%s" % str(ctx["reports"]))


func _count_rarity(offers: Array, rarity: String) -> int:
	var n := 0
	for offer in offers:
		var uid := str(offer.get("unit_id", ""))
		if uid == "":
			continue
		if str(_catalog.get_unit(uid).get("rarity", "")) == rarity:
			n += 1
	return n


## —— E. data/roll_modifiers + 工厂 ——
func test_data_roll_modifiers_load_and_validate() -> void:
	var result := RollModifierFactory.load_dir(MODIFIER_DIR, _pool_ids, _catalog)
	assert_eq(result["errors"], [], "示例 JSON 应全部合法")
	var modifiers: Array = result["modifiers"]
	assert_eq(modifiers.size(), 2)
	var by_id: Dictionary = {}
	for raw_mod in modifiers:
		var mod: RollModifier = raw_mod
		by_id[mod.id()] = mod
	assert_true(by_id.has("force_unit_ticket"), "force_unit_ticket 已加载")
	assert_true(by_id.has("unit_rate_up_ticket"), "unit_rate_up_ticket 已加载")
	var force: ForceUnitModifier = by_id["force_unit_ticket"]
	assert_eq(force.unit_id, "snore_cotton")
	assert_eq(force.count, 1)
	assert_eq(force.slot, -1)
	assert_ne(force.note(), "", "note 从 JSON 读入")
	var rate: UnitRateUpModifier = by_id["unit_rate_up_ticket"]
	assert_almost_eq(rate.multiplier_for("mole_blur"), 4.0, 0.001)
	assert_ne(rate.note(), "")


func test_factory_rejects_invalid_modifier_data() -> void:
	var cases: Array = [
		{"id": "", "type": "force_unit", "params": {"unit_id": "snore_cotton"}},
		{"id": "x", "type": "bogus", "params": {}},
		{"id": "x", "type": "force_unit", "params": {"unit_id": "no_such_unit"}},
		{"id": "x", "type": "force_unit", "params": {"unit_id": "snore_cotton", "count": 0}},
		{"id": "x", "type": "unit_rate_up", "params": {"unit_id": "mole_blur", "multiplier": 0}},
		{"id": "x", "type": "unit_rate_up", "params": {"unit_id": "no_such_unit", "multiplier": 2}},
		{"id": "x", "type": "rarity_bias", "params": {"rarity": "legendary", "multiplier": 2}},
		{
			"id": "x",
			"type": "force_unit",
			"params": {"unit_id": "snore_cotton", "pool": "no_such_pool"}
		},
		{"id": "x", "type": "force_unit", "params": []},
	]
	for raw_case in cases:
		var built := RollModifierFactory.from_dict(raw_case, _pool_ids, _catalog)
		assert_null(built["modifier"], "非法数据不得产出 modifier: %s" % str(raw_case))
		assert_ne(str(built["error"]), "", "非法数据必须给出 error: %s" % str(raw_case))


func test_factory_load_dir_missing_directory_reports_error() -> void:
	var result := RollModifierFactory.load_dir("res://data/no_such_dir", _pool_ids, _catalog)
	assert_eq(result["modifiers"], [])
	assert_false(result["errors"].is_empty())


## —— F. 命名 RNG 流 ——
func test_named_rng_stream_is_pure_and_independent_of_main_rng() -> void:
	assert_eq(
		ShopRoller.derive_seed(7, "roll"), ShopRoller.derive_seed(7, "roll"), "同 master/tag 稳定"
	)
	assert_ne(ShopRoller.derive_seed(7, "roll"), ShopRoller.derive_seed(7, "battle"), "不同 tag 分流")
	assert_ne(ShopRoller.derive_seed(7, "roll"), ShopRoller.derive_seed(8, "roll"), "不同 master 分流")
	var a := ShopRoller.derive_rng(7, "roll")
	var b := ShopRoller.derive_rng(7, "roll")
	assert_eq(a.randi_range(0, 100000), b.randi_range(0, 100000), "独立流可复现")
	assert_eq(a.randi_range(0, 100000), b.randi_range(0, 100000), "独立流连续一致")


## —— G. RunLoop 端到端 ——
func test_run_loop_injected_force_unit_modifier_and_reports() -> void:
	var run := _new_run(7)
	run.debug("set_gold", {"amount": 50})
	assert_true(
		run.debug(
			"set_roll_modifiers", {"modifiers": [ForceUnitModifier.new("snore_cotton", 0, 1)]}
		)
	)
	assert_true(run.reroll_shop(), "刷新商店")
	assert_eq(str(run.shop_offers()[0].get("unit_id", "")), "snore_cotton", "注入后指定槽必出")
	assert_eq(run.debug("last_roll_reports"), [], "成功注入无报告")
	run.debug("set_roll_modifiers", {"modifiers": [ForceUnitModifier.new("no_such_unit", -1, 1)]})
	assert_true(run.reroll_shop())
	var reports: Variant = run.debug("last_roll_reports")
	assert_true(
		typeof(reports) == TYPE_ARRAY and not (reports as Array).is_empty(), "非法注入报告到 RunLoop"
	)
	assert_eq(run.shop_offers().size(), 5, "非法 modifier 不破坏货架")


func test_run_loop_default_after_clearing_modifiers_matches_fresh_run() -> void:
	var run_a := _new_run(7)
	run_a.debug("set_roll_modifiers", {"modifiers": [UnitRateUpModifier.new("mole_blur", 4.0)]})
	run_a.debug("set_roll_modifiers", {"modifiers": []})
	run_a.debug("set_gold", {"amount": 50})
	var run_b := _new_run(7)
	run_b.debug("set_gold", {"amount": 50})
	## 清空 modifiers 后从同一主 rng 状态重 roll：两边结果一致（modifier 不残留、不扰流）
	var snapshot_state := int(run_a._rng.state)
	run_b._rng.state = snapshot_state
	assert_true(run_a.reroll_shop())
	assert_true(run_b.reroll_shop())
	assert_eq(
		JSON.stringify(_normalize(run_a.shop_offers())),
		JSON.stringify(_normalize(run_b.shop_offers())),
		"空 modifiers 路径等价"
	)
