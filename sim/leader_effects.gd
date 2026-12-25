class_name LeaderEffects
extends RefCounted

## 带队人局内阶段的「效果应用」块（原样从 sim/leader_runtime.gd 迁出，行为零变化）：
## 全 static、入参只有已解析 effects 数组 / run / battle / 字典 / 数组 / 整数，不碰节点树；
## 不反向引用 LeaderRuntime（同 sim/skill_interaction_handlers.gd）：effects 由宿主解好再传进来。

const EFFECT_OPENING_PUDDLE := "opening_puddle_back_middle"
const EFFECT_BACK_SUPPORT_READY := "back_support_ready"
const EFFECT_SHOP_GUARANTEED_ITEM := "shop_guaranteed_item"
const EFFECT_BATTLE_START_SHIELD := "battle_start_shield"
const BACK_SUPPORT_SKILLS := ["tail_guard", "lookout", "chorus_distract"]
const SLOT_NAMES := {
	"front_left": Board.Slot.FRONT_LEFT,
	"front_right": Board.Slot.FRONT_RIGHT,
	"back_left": Board.Slot.BACK_LEFT,
	"back_middle": Board.Slot.BACK_MIDDLE,
	"back_right": Board.Slot.BACK_RIGHT,
}


static func apply_shop_effects(run: RunLoop, effects: Array) -> void:
	## 商店类阶段效果：进入商店时（_roll_shop 末尾）与选人时调用。
	for eff in effects:
		var d: Dictionary = eff
		if str(d.get("type", "")) != EFFECT_SHOP_GUARANTEED_ITEM:
			continue
		var params := _params(d)
		ensure_item_offers(run, int(params.get("count", 1)), params.get("kinds", "any"))


static func apply_battle_effects(battle: Battle, effects: Array) -> void:
	## 战斗开场阶段效果：开战初始化后调用（替换旧 passive_id if/elif 链）。
	if battle == null:
		return
	for eff in effects:
		var d: Dictionary = eff
		var et := str(d.get("type", ""))
		var params := _params(d)
		match et:
			EFFECT_OPENING_PUDDLE:
				_apply_opening_puddles(battle, params)
			EFFECT_BACK_SUPPORT_READY:
				_apply_back_support_ready(battle, params)
			EFFECT_BATTLE_START_SHIELD:
				_apply_battle_start_shield(battle, params)


static func ensure_item_offers(run: RunLoop, count: int = 1, kinds: Variant = "any") -> void:
	## 商店保底（暖垫店长）：kinds = "any" 保证 count 件不同 id 的零食/小饰品；
	## kinds = ["snack","trinket"] 保证每种 kind 各至少 1 件。
	var existing: Array = []
	for offer in run._shop:
		if typeof(offer) != TYPE_DICTIONARY:
			continue
		var id := str((offer as Dictionary).get("item_id", ""))
		if id != "" and id not in existing:
			existing.append(id)
	if typeof(kinds) == TYPE_ARRAY and not (kinds as Array).is_empty():
		for kind_value in kinds:
			var kind := str(kind_value)
			if _has_offer_of_kind(run, kind):
				continue
			var pick := _pick_shop_item(run, kind, existing)
			if pick == "":
				continue
			if _place_item_offer(run, pick):
				existing.append(pick)
	## 指定 kind 保底之后，再用随机货补到 count 件（如 warm_pad_keeper 阶段 2：1 件零食 + 1 件随机）。
	var target := maxi(count, 1)
	var guard := 0
	while existing.size() < target and guard < 16:
		guard += 1
		var pick2 := _pick_shop_item(run, "any", existing)
		if pick2 == "":
			break
		if not _place_item_offer(run, pick2):
			break
		existing.append(pick2)


static func _params(effect: Dictionary) -> Dictionary:
	var raw: Variant = effect.get("params", {})
	if typeof(raw) == TYPE_DICTIONARY:
		return raw as Dictionary
	return {}


static func _apply_opening_puddles(battle: Battle, params: Dictionary) -> void:
	var raw: Variant = params.get("slots", ["back_middle"])
	if typeof(raw) != TYPE_ARRAY:
		return
	for slot_name in raw:
		if not SLOT_NAMES.has(str(slot_name)):
			continue
		battle._habits.register_puddle(Battle.Side.PLAYER, int(SLOT_NAMES[str(slot_name)]))


static func _apply_back_support_ready(battle: Battle, params: Dictionary) -> void:
	var scope := str(params.get("scope", "back_support"))
	var skills: Variant = params.get("skills", BACK_SUPPORT_SKILLS)
	var extra_slots: Array = []
	var raw_extra: Variant = params.get("extra_slots", [])
	if typeof(raw_extra) == TYPE_ARRAY:
		extra_slots = raw_extra
	## 热身 = _set_charged；绝不挂 bandage_first_skill（会清 item_id 并跳过普攻）。
	for unit in _matching_units(battle, Battle.Side.PLAYER, scope, skills, extra_slots):
		unit._set_charged(true)


static func _apply_battle_start_shield(battle: Battle, params: Dictionary) -> void:
	## 开场护盾：scope 缺省 all（该方全场五格）；back_all / back_support 可配合 skills 白名单 / extra_slots。
	var side := Battle.Side.PLAYER
	if str(params.get("side", "player")) == "enemy":
		side = Battle.Side.ENEMY
	var amount := int(params.get("amount", 1))
	if amount <= 0:
		return
	var scope := str(params.get("scope", "all"))
	var skills: Variant = params.get("skills", "all")
	if typeof(skills) != TYPE_ARRAY and str(skills) == "all" and scope == "back_support":
		skills = BACK_SUPPORT_SKILLS
	var extra_slots: Array = []
	var raw_extra: Variant = params.get("extra_slots", [])
	if typeof(raw_extra) == TYPE_ARRAY:
		extra_slots = raw_extra
	for unit in _matching_units(battle, side, scope, skills, extra_slots):
		unit._add_shield(amount)


static func _scope_slots(scope: String) -> Array:
	## 通用格位范围：all = 全场五格；back_all / back_support = 后排三格（其余返回空）。
	match scope:
		"all":
			return [
				Board.Slot.FRONT_LEFT,
				Board.Slot.FRONT_RIGHT,
				Board.Slot.BACK_LEFT,
				Board.Slot.BACK_MIDDLE,
				Board.Slot.BACK_RIGHT,
			]
		"back_all", "back_support":
			return [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]
	return []


static func _slot_key(slot: int) -> String:
	for key in SLOT_NAMES.keys():
		if int(SLOT_NAMES[key]) == int(slot):
			return str(key)
	return ""


static func _matching_units(
	battle: Battle, side: int, scope: String, skills: Variant, extra_slots: Array
) -> Array:
	## 范围内存活单位；skills 为数组时只留白名单技能，extra_slots 是额外豁免的格名（如 back_middle）。
	var out: Array = []
	for slot in _scope_slots(scope):
		var unit: Combatant = battle.get_combatant(side, int(slot))
		if unit == null or not unit.is_alive():
			continue
		var slot_key := _slot_key(int(slot))
		var in_extra: bool = slot_key != "" and extra_slots.has(slot_key)
		if (
			typeof(skills) == TYPE_ARRAY
			and not (skills as Array).has(unit.skill_id)
			and not in_extra
		):
			continue
		out.append(unit)
	return out


static func _has_offer_of_kind(run: RunLoop, kind: String) -> bool:
	for offer in run._shop:
		if typeof(offer) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = offer
		if bool(d.get("sold", false)):
			continue
		var item_id := str(d.get("item_id", ""))
		if item_id == "":
			continue
		if kind == "snack" and run._item_catalog.is_snack(item_id):
			return true
		if kind == "trinket" and run._item_catalog.is_trinket(item_id):
			return true
	return false


static func _pick_shop_item(run: RunLoop, kind: String, exclude: Array) -> String:
	var pool := _shop_pool(run, kind)
	var fresh: Array[String] = []
	for item_id in pool:
		if item_id not in exclude:
			fresh.append(item_id)
	if fresh.is_empty():
		fresh = pool
	if fresh.is_empty():
		return ""
	return str(fresh[run._rng.randi_range(0, fresh.size() - 1)])


static func _shop_pool(run: RunLoop, kind: String) -> Array[String]:
	var out: Array[String] = []
	for item_id in run._item_catalog.shopable_ids():
		if kind == "snack" and not run._item_catalog.is_snack(item_id):
			continue
		if kind == "trinket" and not run._item_catalog.is_trinket(item_id):
			continue
		out.append(item_id)
	if out.is_empty():
		out = ["dried_fish"] as Array[String]
	return out


static func _place_item_offer(run: RunLoop, item_id: String) -> bool:
	var offer: Dictionary = run._memory.make_item_offer(item_id)
	if run._shop.size() < RunEconomy.shop_slot_count():
		run._shop.append(offer)
		return true
	for i in run._shop.size():
		var slot_offer: Dictionary = run._shop[i]
		if bool(slot_offer.get("frozen", false)):
			continue
		if bool(slot_offer.get("roll_forced", false)):
			continue
		if bool(slot_offer.get("sold", false)):
			continue
		if str(slot_offer.get("item_id", "")) != "":
			continue
		run._shop[i] = offer
		return true
	return false
