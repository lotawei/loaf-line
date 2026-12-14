class_name SkillInfoCopy
extends RefCounted

## 角色技能说明文案：数值与模拟层同一套星级倍率；六只瘦循环对齐文案底稿。
## 纯数据，不碰节点、不改规则。

## 六只商店棋子技能正文（对齐 prototype 04-six-units-copy-sheet，麻雀按代码写必定打空）
const LEAN_SKILL := {
	"snore_cotton":
	{
		"trigger": "普攻之后",
		"body": "普攻之后打个哈欠，让对面同列前排的一只犯困 1 拍：它下一拍跳过行动。",
		"star3": "哈欠传给对面前排整排；自己获得 1 点护盾。",
	},
	"possum_flop":
	{
		"trigger": "第一次要倒下时",
		"body": "第一次生命归零时翻肚皮装死 1 拍，期间不能被选为目标；之后带 1 点生命爬起来。每场一次。",
		"star3": "装死期间对面打空，就立刻爬起来，打空的那只犹豫 1 拍。",
	},
	"hamster_cheek":
	{
		"trigger": "开场，或队友掉血时",
		"body": "开场，以及队友掉血时，给己方生命最低的一只治疗 1（可以是自己）。",
		"star3": "改给生命最低的两只队友各治疗 1，自己也回 1。",
	},
	"corgi_wiggle":
	{
		"trigger": "己方前排被打中时",
		"body": "己方前排被打中时摇尾巴，把这次伤害的一半吸到自己身上，前排只承受剩下的一半。",
		"star3": "同时照顾两只前排，并把吸来伤害的 25% 甩回攻击者。",
	},
	"otter_towel":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "轮到自己出手时甩湿毛巾，对对面前排一只造成等于自身攻击的伤害，并在那里留下水洼。当前伤害 {atk}。",
		"star3": "毛巾来回甩两次（两次都按自身攻击），再给自己减伤 1，持续 1 拍。",
	},
	"sparrow_chorus":
	{
		"trigger": "普攻之后",
		"body": "普攻之后唱歌，让刚打中的那只易空 1 拍：它下一次出手必定打空。",
		"star3": "变成三重唱，让对面前排整排易空 1 拍。",
	},
}

const HABIT_TIER2 := {
	"nap": "2 件：行动后打哈欠，对面相邻一只犯困 1 拍",
	"fluffy": "2 件：被打中掉一团毛，替相邻队友挡 1 次",
	"glutton": "2 件：有人阵亡时，分小鱼干给队友回 1",
	"soggy": "2 件：行动或受击后留水洼，踩到会滑倒",
	"lively": "2 件：相邻凑热闹队友会跟着补打一下",
	"playdead": "2 件：首次归零翻肚皮，复活时 1 血",
}

## 饰品数据 summary 里的代码词换成玩家能看懂的中文；数据文件本身不改。
const ITEM_SUMMARY_COPY := {
	"bow": "摇尾巴多吸一次（同一击再按一半吸一轮）。柯基摇摇。",
}

const TRIGGER_LABEL := {
	"after_basic_attack": "普攻之后",
	"on_lethal": "第一次要倒下时",
	"on_battle_start_or_ally_hurt": "开场，或队友掉血时",
	"on_front_ally_hit": "己方前排被打中时",
	"as_action": "轮到自己出手时（代替普攻）",
	"on_battle_start": "开场时",
	"before_basic_attack": "普攻之前",
	"on_ally_faint": "队友阵亡时",
	"on_hit": "被打中时",
}


static func star_multiplier(star: int) -> float:
	## 数值只有一份：data/balance/tuning.json（兜底在 Balance.FALLBACK_STAR_MULT）。
	return Balance.star_multiplier(star)


static func scaled_stat(base: int, star: int, rarity: String = "common") -> int:
	return maxi(1, int(round(Balance.final_stat(float(base), star, rarity))))


static func rarity_label(rarity: String) -> String:
	match rarity:
		"uncommon":
			return "少见"
		"rare":
			return "稀有"
		_:
			return "常见"


static func row_label(preferred_row: String) -> String:
	match preferred_row:
		"front":
			return "前"
		"mid":
			return "后中"
		"back":
			return "后"
		_:
			return ""


static func build(
	catalog: UnitCatalog, unit_id: String, star: int, opts: Dictionary = {}
) -> Dictionary:
	var def := catalog.get_unit(unit_id)
	if def.is_empty():
		return {}
	star = clampi(star, 1, 3)
	var base_atk := int(def.get("atk", 1))
	var base_hp := int(def.get("hp", 1))
	var atk := scaled_stat(base_atk, star)
	var hp := scaled_stat(base_hp, star)
	var skill_id := str(def.get("skill_id", ""))
	var skill := catalog.get_skill(skill_id)
	var ladder: Array = []
	for s in [1, 2, 3]:
		ladder.append({"star": s, "atk": scaled_stat(base_atk, s), "hp": scaled_stat(base_hp, s)})
	var lean: Dictionary = LEAN_SKILL.get(unit_id, {})
	var trigger := str(lean.get("trigger", ""))
	var body := str(lean.get("body", ""))
	var star3 := str(lean.get("star3", ""))
	if lean.is_empty():
		trigger = str(
			TRIGGER_LABEL.get(str(skill.get("trigger", "")), str(skill.get("trigger", "")))
		)
		body = _generic_skill_body(skill, atk)
		star3 = _generic_star3(skill)
	else:
		body = body.replace("{atk}", str(atk))
	var habits_out: Array = []
	for hid in def.get("habits", []):
		var habit_id := str(hid)
		var hdef := catalog.get_habit(habit_id)
		(
			habits_out
			. append(
				{
					"id": habit_id,
					"name": str(hdef.get("name", habit_id)),
					"tier2": str(HABIT_TIER2.get(habit_id, _generic_habit_tier2(hdef))),
				}
			)
		)
	var out := {
		"unit_id": unit_id,
		"name": str(def.get("name", unit_id)),
		"star": star,
		"rarity": str(def.get("rarity", "common")),
		"rarity_label": rarity_label(str(def.get("rarity", "common"))),
		"row_label": row_label(str(def.get("preferred_row", ""))),
		"atk": atk,
		"hp": hp,
		"stat_ladder": ladder,
		"skill_id": skill_id,
		"skill_name": str(skill.get("name", skill_id)),
		"skill_trigger": trigger,
		"skill_body": body,
		"star3": star3,
		"habits": habits_out,
	}
	if opts.has("hp_now"):
		out["hp_now"] = int(opts["hp_now"])
	if opts.has("side_label"):
		out["side_label"] = str(opts["side_label"])
	if opts.has("price"):
		out["price"] = int(opts["price"])
	var item_id := str(opts.get("item_id", ""))
	if item_id != "":
		var items := ItemCatalog.new()
		items.load_all()
		var item: Dictionary = items.get_item(item_id)
		out["item_id"] = item_id
		out["item_name"] = str(item.get("name", item_id))
		out["item_summary"] = item_summary_text(item_id, str(item.get("summary", "")))
		out["item_cost"] = item_cost_text(item_id)
	return out


static func item_summary_text(item_id: String, raw: String) -> String:
	return str(ITEM_SUMMARY_COPY.get(item_id, raw))


static func item_benefit_text(item_id: String) -> String:
	var items := ItemCatalog.new()
	items.load_all()
	return str(items.get_item(item_id).get("benefit", ""))


static func item_cost_text(item_id: String) -> String:
	var items := ItemCatalog.new()
	items.load_all()
	return str(items.get_item(item_id).get("cost", ""))


static func item_cost_line(item_id: String) -> String:
	return cost_line(item_cost_text(item_id))


static func cost_line(raw: String) -> String:
	if raw.strip_edges() == "":
		return ""
	return "代价：%s" % raw


static func build_item(item_id: String, price: int = -1) -> Dictionary:
	var items := ItemCatalog.new()
	items.load_all()
	var item: Dictionary = items.get_item(item_id)
	if item.is_empty():
		return {}
	var out := {
		"unit_id": "",
		"item_id": item_id,
		"name": str(item.get("name", item_id)),
		"star": 0,
		"rarity_label": "饰品" if str(item.get("kind", "")) == "trinket" else "零食",
		"row_label": "",
		"atk": 0,
		"hp": 0,
		"stat_ladder": [],
		"skill_name": "",
		"skill_trigger": "",
		"skill_body": item_summary_text(item_id, str(item.get("summary", ""))),
		"star3": "",
		"habits": [],
		"item_name": str(item.get("name", item_id)),
		"item_summary": item_summary_text(item_id, str(item.get("summary", ""))),
		"item_benefit": str(item.get("benefit", "")),
		"item_cost": str(item.get("cost", "")),
	}
	if price >= 0:
		out["price"] = price
	return out


static func _generic_skill_body(skill: Dictionary, atk: int) -> String:
	if skill.is_empty():
		return "（暂无技能说明）"
	var parts: PackedStringArray = PackedStringArray()
	var effects: Array = skill.get("effects", [])
	for eff in effects:
		if typeof(eff) != TYPE_DICTIONARY:
			continue
		parts.append(_effect_phrase(eff as Dictionary, atk))
	if parts.is_empty():
		return "触发后发动技能效果。"
	return "、".join(parts) + "。"


static func _generic_star3(skill: Dictionary) -> String:
	var by_star: Variant = skill.get("by_star", {})
	if typeof(by_star) != TYPE_DICTIONARY:
		return ""
	var morph: Variant = (by_star as Dictionary).get("3", {})
	if typeof(morph) != TYPE_DICTIONARY:
		return ""
	var effects: Array = (morph as Dictionary).get("effects", [])
	if effects.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for eff in effects:
		if typeof(eff) == TYPE_DICTIONARY:
			parts.append(_effect_phrase(eff as Dictionary, 0))
	return "、".join(parts) + "。" if not parts.is_empty() else ""


static func _generic_habit_tier2(hdef: Dictionary) -> String:
	var tiers: Array = hdef.get("tiers", [])
	for tier in tiers:
		if typeof(tier) != TYPE_DICTIONARY:
			continue
		if int((tier as Dictionary).get("count", 0)) != 2:
			continue
		var effects: Array = (tier as Dictionary).get("effects", [])
		var types: PackedStringArray = PackedStringArray()
		for eff in effects:
			if typeof(eff) == TYPE_DICTIONARY:
				types.append(str((eff as Dictionary).get("type", "")))
		return "2 件：%s" % "、".join(types)
	return "同习性凑够件数才生效"


static func _effect_phrase(eff: Dictionary, atk: int) -> String:
	var t := str(eff.get("type", ""))
	match t:
		"heal_lowest_ally":
			return "给生命最低的队友治疗 %d" % int(eff.get("amount", 1))
		"heal_allies_count":
			return "治疗生命最低的 %d 只（含自己）各 %d" % [int(eff.get("count", 1)), int(eff.get("amount", 1))]
		"damage_enemy_front":
			if str(eff.get("amount_from", "")) == "atk" and atk > 0:
				return "对对面前排造成 %d 点伤害" % atk
			return "对对面前排造成等于自身攻击的伤害"
		"leave_puddle":
			return "留下水洼"
		"delay_action":
			return "让目标犯困 %d 拍" % int(eff.get("beats", 1))
		"miss_prone":
			return "让目标易空 %d 拍（下一次出手必定打空）" % int(eff.get("beats", 1))
		"miss_prone_row":
			return "让对面前排整排易空 %d 拍" % int(eff.get("beats", 1))
		"redirect_hit":
			return "把伤害的一半吸到自己身上"
		"play_dead":
			return "装死 %d 拍后以 %d 血爬起" % [int(eff.get("beats", 1)), int(eff.get("revive_hp", 1))]
		"grant_self_shield":
			return "自己获得 %d 点护盾" % int(eff.get("amount", 1))
		"grant_self_damage_reduce":
			return "自己减伤 %d，持续 %d 拍" % [int(eff.get("amount", 1)), int(eff.get("beats", 1))]
		_:
			return t
