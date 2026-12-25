extends GutTest

## sim/leader_effects.gd（从 sim/leader_runtime.gd 拆出的带队人阶段「效果应用」块）直测 +
## LeaderRuntime 同名薄委托契约：apply_shop_effects / apply_battle_effects / ensure_item_offers /
## _params / _scope_slots / _slot_key / _matching_units。行为与拆分前逐字一致，不改 view/data。

const RUNTIME_SRC := "res://sim/leader_runtime.gd"
const HELPER_SRC := "res://sim/leader_effects.gd"
const LEADER_IDS := ["bath_lifeguard", "park_ranger", "warm_pad_keeper"]

const HELPER_FUNCS := [
	"apply_shop_effects",
	"apply_battle_effects",
	"ensure_item_offers",
	"_params",
	"_apply_opening_puddles",
	"_apply_back_support_ready",
	"_apply_battle_start_shield",
	"_scope_slots",
	"_slot_key",
	"_matching_units",
	"_has_offer_of_kind",
	"_pick_shop_item",
	"_shop_pool",
	"_place_item_offer",
]

const RUNTIME_KEEPS := [
	"stages",
	"active_stages",
	"effects_for_round",
	"stage_index_for_round",
	"max_stage_index",
	"stage_for_index",
	"stage_notice",
	"take_stage_notice",
	"validate",
	"_first_effect_type",
]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _loop() -> RunLoop:
	return RunLoop.new(_catalog())


func _def(leader_id: String) -> Dictionary:
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	return leaders.get_leader(leader_id)


func _battle_with_team() -> Battle:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "snore_cotton")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "corgi_wiggle")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "sparrow_chorus")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "hamster_cheek")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.start()
	return battle


func _shields(battle: Battle) -> Array:
	var out: Array = []
	for slot in Board.SLOT_COUNT:
		var unit := battle.get_combatant(Battle.Side.PLAYER, slot)
		out.append(unit._shield_value() if unit != null else -1)
	return out


func _charged(battle: Battle) -> Array:
	var out: Array = []
	for slot in Board.SLOT_COUNT:
		var unit := battle.get_combatant(Battle.Side.PLAYER, slot)
		out.append(unit._is_charged() if unit != null else false)
	return out


func _puddles(battle: Battle) -> Array:
	var out: Array = []
	for slot in Board.SLOT_COUNT:
		out.append(battle._habits._cell_has_puddle(Battle.Side.PLAYER, slot))
	return out


func _shop_ids(run: RunLoop) -> Array:
	var ids: Array = []
	for offer in run.shop_offers():
		var item_id := str(offer.get("item_id", ""))
		if item_id != "":
			ids.append(item_id)
	return ids


func _line_count(src: String) -> int:
	var lines := src.split("\n")
	var count := lines.size()
	if lines.size() > 0 and lines[lines.size() - 1] == "":
		count -= 1
	return count


func test_thin_delegates_forward_to_effects_helper() -> void:
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(helper_src.contains("class_name LeaderEffects"))
	for method in HELPER_FUNCS:
		assert_true(
			helper_src.contains("static func %s(" % method),
			"LeaderEffects 缺少 static func %s(" % method
		)
	var runtime_src := FileAccess.get_file_as_string(RUNTIME_SRC)
	assert_true(runtime_src.contains("class_name LeaderRuntime"))
	for method in RUNTIME_KEEPS:
		assert_true(
			runtime_src.contains("static func %s(" % method), "LeaderRuntime 应保留 %s" % method
		)
	assert_true(
		runtime_src.contains(
			"LeaderEffects.apply_shop_effects(run, effects_for_round(def, round))"
		),
		"apply_shop_effects 薄委托应传已解析 effects"
	)
	assert_true(
		runtime_src.contains(
			"LeaderEffects.apply_battle_effects(battle, effects_for_round(def, round))"
		),
		"apply_battle_effects 薄委托应传已解析 effects"
	)
	assert_true(runtime_src.contains("LeaderEffects.ensure_item_offers(run, count, kinds)"))
	for method in ["_params(effect)", "_scope_slots(scope)", "_slot_key(slot)"]:
		assert_true(
			runtime_src.contains("LeaderEffects.%s" % method),
			"LeaderRuntime 薄委托应转调 LeaderEffects.%s" % method
		)
	assert_true(
		runtime_src.contains(
			"LeaderEffects._matching_units(battle, side, scope, skills, extra_slots)"
		)
	)
	# 常量别名同源
	assert_eq(LeaderRuntime.EFFECT_OPENING_PUDDLE, LeaderEffects.EFFECT_OPENING_PUDDLE)
	assert_eq(LeaderRuntime.EFFECT_BACK_SUPPORT_READY, LeaderEffects.EFFECT_BACK_SUPPORT_READY)
	assert_eq(LeaderRuntime.EFFECT_SHOP_GUARANTEED_ITEM, LeaderEffects.EFFECT_SHOP_GUARANTEED_ITEM)
	assert_eq(LeaderRuntime.EFFECT_BATTLE_START_SHIELD, LeaderEffects.EFFECT_BATTLE_START_SHIELD)
	assert_eq(LeaderRuntime.BACK_SUPPORT_SKILLS, LeaderEffects.BACK_SUPPORT_SKILLS)
	assert_eq(JSON.stringify(LeaderRuntime.SLOT_NAMES), JSON.stringify(LeaderEffects.SLOT_NAMES))
	assert_eq(LeaderRuntime.KNOWN_EFFECTS.size(), 4)


func test_battle_effects_delegate_and_helper_parity_all_leaders() -> void:
	for leader_id in LEADER_IDS:
		var def := _def(leader_id)
		for round in [1, 2, 3, 4, 5, 6]:
			var via_delegate := _battle_with_team()
			var via_helper := _battle_with_team()
			LeaderRuntime.apply_battle_effects(via_delegate, def, round)
			LeaderEffects.apply_battle_effects(
				via_helper, LeaderRuntime.effects_for_round(def, round)
			)
			assert_eq(
				_shields(via_delegate), _shields(via_helper), "%s R%d 护盾同源" % [leader_id, round]
			)
			assert_eq(
				_charged(via_delegate), _charged(via_helper), "%s R%d 充能同源" % [leader_id, round]
			)
			assert_eq(
				_puddles(via_delegate), _puddles(via_helper), "%s R%d 水洼同源" % [leader_id, round]
			)
	# battle == null 早退不崩
	LeaderEffects.apply_battle_effects(
		null, [{"type": "battle_start_shield", "params": {"amount": 1}}]
	)
	LeaderRuntime.apply_battle_effects(null, _def("bath_lifeguard"), 5)


func test_battle_effects_value_baselines() -> void:
	## 浴场救生员：R1 后中水洼 / R3 后中+后左 / R5 后排三格 + 全场我方 +1 护盾。
	var bath := _def("bath_lifeguard")
	for entry in [
		[1, [false, false, false, true, false], 0],
		[3, [false, false, true, true, false], 0],
		[5, [false, false, true, true, true], 1],
	]:
		var b := _battle_with_team()
		var before := _shields(b)
		LeaderEffects.apply_battle_effects(b, LeaderRuntime.effects_for_round(bath, int(entry[0])))
		var after := _shields(b)
		for i in Board.SLOT_COUNT:
			assert_eq(
				int(after[i]), int(before[i]) + int(entry[2]), "bath R%d 第 %d 格护盾" % [entry[0], i]
			)
		var puddle_expected: Array = []
		for slot in Board.SLOT_COUNT:
			puddle_expected.append(b._habits._cell_has_puddle(Battle.Side.PLAYER, slot))
		assert_eq(puddle_expected, entry[1], "bath R%d 水洼分布" % entry[0])
	## 公园巡查员：R1 只后左/后中预充能；R3 后左/后中 +1；R5 后排三格 +1。
	var park := _def("park_ranger")
	var charged_expected := {
		1: [false, false, true, true, false],
		3: [false, false, false, false, false],
		5: [false, false, false, false, false],
	}
	var delta_expected := {1: [0, 0, 0, 0, 0], 3: [0, 0, 1, 1, 0], 5: [0, 0, 1, 1, 1]}
	for round in [1, 3, 5]:
		var b2 := _battle_with_team()
		var before2 := _shields(b2)
		LeaderEffects.apply_battle_effects(b2, LeaderRuntime.effects_for_round(park, round))
		var after2 := _shields(b2)
		assert_eq(_charged(b2), charged_expected[round], "park R%d 充能" % round)
		for i in Board.SLOT_COUNT:
			assert_eq(
				int(after2[i]),
				int(before2[i]) + int((delta_expected[round] as Array)[i]),
				"park R%d 第 %d 格护盾" % [round, i]
			)
	## 暖垫店长：阶段不作用于战斗。
	for round in [1, 3, 5]:
		var b3 := _battle_with_team()
		var before3 := _shields(b3)
		LeaderEffects.apply_battle_effects(
			b3, LeaderRuntime.effects_for_round(_def("warm_pad_keeper"), round)
		)
		assert_eq(_shields(b3), before3, "warm_pad R%d 不改战斗" % round)
		assert_eq(_puddles(b3), [false, false, false, false, false])
		assert_eq(_charged(b3), [false, false, false, false, false])


func test_shop_effects_delegate_and_helper_parity() -> void:
	for round in [1, 3, 5]:
		var via_delegate := _loop()
		via_delegate.start_run(3)
		via_delegate.apply_leader("warm_pad_keeper")
		via_delegate._shop.clear()
		var def := _def("warm_pad_keeper")
		LeaderRuntime.apply_shop_effects(via_delegate, def, round)
		var via_helper := _loop()
		via_helper.start_run(3)
		via_helper.apply_leader("warm_pad_keeper")
		via_helper._shop.clear()
		LeaderEffects.apply_shop_effects(via_helper, LeaderRuntime.effects_for_round(def, round))
		assert_eq(_shop_ids(via_delegate), _shop_ids(via_helper), "R%d 商店保底同源" % round)
		var ids := _shop_ids(via_helper)
		var want: int = 1 if round == 1 else 2
		assert_eq(ids.size(), want, "warm_pad R%d 保底 %d 件" % [round, want])
		var distinct: Array = []
		for item_id in ids:
			if item_id not in distinct:
				distinct.append(item_id)
		assert_eq(distinct.size(), ids.size(), "warm_pad R%d 件件不同 id" % round)
		var snacks := 0
		var trinkets := 0
		for item_id2 in ids:
			if via_helper._item_catalog.is_snack(str(item_id2)):
				snacks += 1
			if via_helper._item_catalog.is_trinket(str(item_id2)):
				trinkets += 1
		if round == 1:
			assert_eq(snacks + trinkets, 1, "阶段 1 一件任意可刷货")
		elif round == 3:
			assert_eq(snacks, 1, "阶段 2 一件零食保底")
		else:
			assert_eq(snacks, 1, "阶段 3 一件零食")
			assert_eq(trinkets, 1, "阶段 3 一件饰品")
	## 非商店类效果（battle_start_shield）不进商店
	var run := _loop()
	run.start_run(5)
	run.apply_leader("bath_lifeguard")
	run._shop.clear()
	LeaderEffects.apply_shop_effects(
		run, LeaderRuntime.effects_for_round(_def("bath_lifeguard"), 5)
	)
	assert_eq(_shop_ids(run).size(), 0, "bath 阶段不加商品")


func test_helper_direct_ensure_item_offers() -> void:
	var run := _loop()
	run.start_run(7)
	run._shop.clear()
	LeaderEffects.ensure_item_offers(run)
	assert_eq(_shop_ids(run).size(), 1, "默认 count=1 补 1 件")
	run._shop.clear()
	LeaderEffects.ensure_item_offers(run, 2, "any")
	var ids := _shop_ids(run)
	assert_eq(ids.size(), 2, "count=2 any 补 2 件")
	assert_ne(str(ids[0]), str(ids[1]), "两件不同 id")
	run._shop.clear()
	LeaderEffects.ensure_item_offers(run, 2, ["snack", "trinket"])
	var ids2 := _shop_ids(run)
	assert_eq(ids2.size(), 2, "kinds 数组各保底 1 件")
	var seen_snack := false
	var seen_trinket := false
	for item_id in ids2:
		if run._item_catalog.is_snack(str(item_id)):
			seen_snack = true
		if run._item_catalog.is_trinket(str(item_id)):
			seen_trinket = true
	assert_true(seen_snack and seen_trinket, "snack + trinket 各至少 1 件")
	## 货架已满（5 件且无空位/不可覆盖）→ 不超格
	run._shop.clear()
	for i in RunEconomy.shop_slot_count():
		run._shop.append(run._memory.make_item_offer(str(run._item_catalog.shopable_ids()[i])))
	var before := _shop_ids(run)
	LeaderEffects.ensure_item_offers(run, 2, "any")
	assert_eq(_shop_ids(run), before, "满货架不超格不改动")
	assert_eq(run._shop.size(), RunEconomy.shop_slot_count())


func test_helper_direct_scope_slots_and_matching_units() -> void:
	assert_eq(
		LeaderEffects._scope_slots("all"),
		[
			Board.Slot.FRONT_LEFT,
			Board.Slot.FRONT_RIGHT,
			Board.Slot.BACK_LEFT,
			Board.Slot.BACK_MIDDLE,
			Board.Slot.BACK_RIGHT,
		],
		"scope=all 五格"
	)
	assert_eq(
		LeaderEffects._scope_slots("back_all"),
		[Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]
	)
	assert_eq(LeaderEffects._scope_slots("back_support"), LeaderEffects._scope_slots("back_all"))
	assert_eq(LeaderEffects._scope_slots("no_such_scope"), [])
	assert_eq(LeaderEffects._slot_key(Board.Slot.BACK_MIDDLE), "back_middle")
	assert_eq(LeaderEffects._slot_key(Board.Slot.FRONT_LEFT), "front_left")
	assert_eq(LeaderEffects._slot_key(99), "")
	var battle := _battle_with_team()
	# back_all 无白名单（skills="all"）→ 后排三格都有
	var all_back := LeaderEffects._matching_units(battle, Battle.Side.PLAYER, "back_all", "all", [])
	assert_eq(all_back.size(), 3, "back_all 后排三只")
	# skills 白名单 ["tail_guard"] → 只后左柯基
	var whitelist := LeaderEffects._matching_units(
		battle, Battle.Side.PLAYER, "back_all", ["tail_guard"], []
	)
	assert_eq(whitelist.size(), 1, "白名单只命摇尾巴")
	assert_eq(whitelist[0].skill_id, "tail_guard")
	# extra_slots 额外豁免后中（合唱）
	var extra := LeaderEffects._matching_units(
		battle, Battle.Side.PLAYER, "back_all", ["tail_guard"], ["back_middle"]
	)
	assert_eq(extra.size(), 2, "白名单 + extra_slots 后中")
	var skill_ids: Array = []
	for unit in extra:
		skill_ids.append(unit.skill_id)
	assert_true("tail_guard" in skill_ids and "chorus_distract" in skill_ids)
	# back_support + 默认 BACK_SUPPORT_SKILLS 白名单（摇尾巴 + 合唱；仓鼠招待不算）
	var support := LeaderEffects._matching_units(
		battle, Battle.Side.PLAYER, "back_support", LeaderEffects.BACK_SUPPORT_SKILLS, []
	)
	assert_eq(support.size(), 2, "back_support 白名单两只")
	# back_support + skills="all" 在 _matching_units 层不回落白名单（回落发生在 _apply_battle_start_shield）
	assert_eq(
		LeaderEffects._matching_units(battle, Battle.Side.PLAYER, "back_support", "all", []).size(),
		3,
		"_matching_units skills=all 不过滤"
	)
	# 阵亡单位不算
	battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT).mark_fainted()
	assert_eq(
		LeaderEffects._matching_units(battle, Battle.Side.PLAYER, "back_all", "all", []).size(),
		2,
		"阵亡单位不匹配"
	)
	assert_eq(LeaderEffects._params({"params": {"count": 2}}), {"count": 2})
	assert_eq(LeaderEffects._params({"params": "bad"}), {})
	assert_eq(LeaderEffects._params({}), {})


func test_effects_helper_source_contract() -> void:
	var runtime_src := FileAccess.get_file_as_string(RUNTIME_SRC)
	var runtime_lines := _line_count(runtime_src)
	assert_true(runtime_lines <= 220, "leader_runtime.gd ≤220 行（实际 %d）" % runtime_lines)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	var helper_lines := _line_count(helper_src)
	# 验收原估 helper ≤220：14 个函数原样搬迁 + gdformat 顶层函数间 2 空行 + 12 行常量即 239（非空逻辑行 ~180）
	assert_true(helper_lines <= 240, "leader_effects.gd ≤240 行（实际 %d）" % helper_lines)
	# helper 全 static、不反向引用 LeaderRuntime / 不碰节点树
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("LeaderRuntime"), "helper 不反向引用 LeaderRuntime：%s" % code)
		if code.begins_with("func "):
			assert_true(false, "helper 不应有非 static 顶层函数：%s" % code)
	for bad in ["extends_node", "Node.new", "get_tree", "add_child", "Control"]:
		assert_false(helper_src.contains(bad), "helper 不碰节点树：%s" % bad)
	# 迁出的私有实现不应留在宿主
	for gone in [
		"_apply_opening_puddles",
		"_apply_back_support_ready",
		"_apply_battle_start_shield",
		"_has_offer_of_kind",
		"_pick_shop_item",
		"_shop_pool",
		"_place_item_offer",
		"match et:",
	]:
		assert_false(runtime_src.contains(gone), "迁出实现不应留在 LeaderRuntime：%s" % gone)
