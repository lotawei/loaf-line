class_name SkillInfoCopy
extends RefCounted

## 角色技能说明文案：数值与模拟层同一套星级倍率；六只瘦循环对齐文案底稿。
## 纯数据，不碰节点、不改规则。

## 2★ 只升级演出（横幅星阶徽章 + 技能特效配方档位），不改机制；全角色共用一句。
const STAR2_COPY := "技能演出升级：施放横幅与技能特效更醒目。"
## 3★ 文案对应 data/skills/*.json 的 by_star["3"]；缺失时自动加此前缀，避免说明面板放空炮
## （24 只池内棋子均已实装 by_star["3"]，此兜底留给后续新增角色）。
const PENDING_STAR3_PREFIX := "（3★ 升级待实装）"

## 六只商店棋子技能正文（对齐 prototype 04-six-units-copy-sheet，麻雀按代码写必定打空）
## 旧 6 与处世哲学 18 只的 3★ 改模均已落 data/skills/*.json 的 by_star；build() 仍按 by_star
## 有无自动补「（3★ 升级待实装）」前缀，作为新增角色漏写改模时的兜底。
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
	## 处世哲学首批 6 只（docs/design/philosophy-skills.md 第 4 节）：规则正文一律拍子制。
	## 3★ 升星改模文案与 data/skills/*.json 的 by_star["3"] 同步。
	"capybara_drift":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "攻击改成全场存活平均值（向下取整，至少 1），进入 2 拍「和光同尘」：不可被单体选中，横排与全体仍能命中；只剩自己时 +1 护盾。",
		"star3": "「和光同尘」延长到 3 拍，平均后再给自己 +1 护盾。",
	},
	"whale_float":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "往软垫上一躺，进入 2 拍「无为而治」：每次轮到自己跳过行动，本拍受伤 −1，并给相邻存活友军各 +1 护盾。",
		"star3": "躺平时相邻友军每拍 +2 护盾，自己额外 +1 护盾。",
	},
	"shiba_sigh":
	{
		"trigger": "被动（对面连续打不赢时）",
		"body": "对面连续 3 次出手没打倒任何一只，就让发起第 3 次出手的那只犹豫 1 拍：下一拍跳过行动。",
		"star3": "对面连续 2 次没打倒人就叹气，让出手的那只犹豫 1 拍。",
	},
	"owl_tilt":
	{
		"trigger": "被动",
		"body": "看着什么都懂，打起来全凭缘分：不吃犯困、犹豫、被诱导、易空；普攻目标按固定散列在敌方存活里挑，不连着两拍打同一只。",
		"star3": "「随缘一打」照旧覆盖敌方全场，被控仍免疫，开场顺手获得 1 点护盾。",
	},
	"fox_envy":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "盯上对面带饰品的敌人（没有就挑攻击最高），挂 3 拍「德不配位」：每次行动先掉最大生命 6%（无饰品 4%）的血，第 2 次行动跳过 1 拍。",
		"star3": "「德不配位」延长到 4 个目标行动，第 2、4 次各跳过 1 拍。",
	},
	"snakehead_guard":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "抽最近友军当前生命的 30%（向下取整，至少 1 点，且友军至少留 1 血），换成等量护盾再 +1；没有友军或友军残血时改为自己 +1 护盾。",
		"star3": "抽血上调到 35%，护盾额外 +2。",
	},
	## 处世哲学第二批 6 只（docs/design/philosophy-skills.md §5.1）：三个新系统先按最小可行替代（拍子制）。
	"beaver_grind":
	{
		"trigger": "被动（全场记账）",
		"body":
		"全场累计输出与承伤：存活至少 2 只时，输出唯一最高的那只造成伤害 ×0.7，承伤唯一最高的那只受到的伤害 ×1.3（向上取整）；并列第一不罚，开局第 1 拍不判定。",
		"star3": "「过犹不及」的输出 / 承伤修正改为 ×0.6 / ×1.4。",
	},
	"raccoon_balance":
	{
		"trigger": "开场时",
		"body": "开场链接己方生命最高与最低的两只不同单位：受到伤害 50/50 平摊（主目标向上取整），接受治疗也 50/50 平分；任一方阵亡、装死或藏起后链接永久断开。",
		"star3": "链接双方开场各 +1 护盾，平摊的两半都向上取整。",
	},
	"weasel_karma":
	{
		"trigger": "被动（第 4 拍结账）",
		"body":
		"前 3 拍每次受伤都记下原始伤害为「债」；第 4 拍向敌方攻击最高的一只讨还债 ×1.2 的真伤（至少 1，最多不超过目标最大生命的一半，无视护盾减伤）。每场一次。",
		"star3": "讨债倍率提高到 1.5，上限放宽到目标最大生命的 70%。",
	},
	"pig_fortune":
	{
		"trigger": "被动（受到重击时）",
		"body":
		"单次原始伤害达到自身最大生命 40%（且至少 2 点）算重击，福祸交替：第 1 次重击先给自己 +2 倍伤害的护盾再挨打；第 2 次重击本次伤害 +50%（向上取整）。",
		"star3": "重击门槛降到最大生命 30%，福的护盾提高到 3 倍伤害。",
	},
	"dolphin_grace":
	{
		"trigger": "被动（队友倒下过半时）",
		"body":
		"己方存活不超过上阵数一半（上阵至少 2 只）时悟道一次：回满血并进入 2 拍「上善若水」，期间不可被单体选中；2 拍结束对敌方前排两格各造成 1 点真伤并自回 1 血。",
		"star3": "「上善若水」结束时改为前排各 2 点真伤，自回 2 血。",
	},
	"mole_blur":
	{
		"trigger": "被动",
		"body": "每 5 次被单体打中，第 2、第 4 次必定闪过（不掉血不掉盾）；每 5 次普攻，第 2、第 4 次必定打偏（消耗行动）。群攻、真伤与主动技能不在此列。",
		"star3": "闪避与打偏改为每 5 次取 3 次（第 1、3、5 次）。",
	},
	## 处世哲学第三批 6 只（docs/design/m2-roster-stages-leaders.md §A.3 #19-24）：拍子制规则正文。
	"squirrel_hoard":
	{
		"trigger": "被动（攒行动）",
		"body": "每完成 3 次行动攒 1 层，第 4 次出手的普攻多打 2 点伤害，然后重新攒起。",
		"star3": "每完成 2 次行动就攒满 1 层，第 3 次出手的普攻多打 3 点伤害。",
	},
	"pony_misstep":
	{
		"trigger": "被动（己方单位阵亡时）",
		"body": "己方每次有单位阵亡，自己下次普攻多打 1 点伤害（可叠加，一次攻击后清空）。",
		"star3": "每次己方阵亡，下次普攻多打 2 点伤害。",
	},
	"ostrich_cover":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "先把头埋进沙里 1 拍：期间不可被单体选中（横排与全体仍能命中）；下一拍解除埋头，攻击对面前排并多打 2 点伤害。",
		"star3": "埋头时额外获得 1 点护盾，下一拍攻击多打 3 点伤害。",
	},
	"badger_grit":
	{
		"trigger": "被动（残血时）",
		"body": "生命不超过最大生命的三分之一时，普攻多打 1 点伤害。",
		"star3": "生命不超过最大生命的一半时，普攻多打 2 点伤害。",
	},
	"snake_extra":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "对对面前排造成自身攻击 +1 的伤害，但自己下一拍犹豫 1 拍：直接跳过行动。",
		"star3": "多打的伤害提高到 +2，仍只犹豫 1 拍。",
	},
	"snail_wait":
	{
		"trigger": "被动（跳过行动时）",
		"body": "每跳过 1 拍攒 1 层，下次普攻每层多打 1 点伤害，最多攒 2 层，攻击后清空。",
		"star3": "最多攒 3 层。",
	},
}

## 饰品数据 summary 里的代码词换成玩家能看懂的中文；数据文件本身不改。
const ITEM_SUMMARY_COPY := {
	"bow": "摇尾巴多吸一次（同一击再按一半吸一轮）。柯基摇摇。",
}

## 触发枚举 → 界面文案 key（zh_CN 值逐字不变；缺条目回退原 trigger id）。
const TRIGGER_KEY := {
	"after_basic_attack": "enum.trigger.after_basic_attack",
	"on_lethal": "enum.trigger.on_lethal",
	"on_battle_start_or_ally_hurt": "enum.trigger.on_battle_start_or_ally_hurt",
	"on_front_ally_hit": "enum.trigger.on_front_ally_hit",
	"as_action": "enum.trigger.as_action",
	"on_battle_start": "enum.trigger.on_battle_start",
	"before_basic_attack": "enum.trigger.before_basic_attack",
	"on_ally_faint": "enum.trigger.on_ally_faint",
	"on_hit": "enum.trigger.on_hit",
	"passive": "enum.trigger.passive",
	"on_hit_taken": "enum.trigger.on_hit_taken",
}


static func trigger_label(trigger_id: String) -> String:
	## 触发枚举标签走 I18n.t（enum.trigger.*）；未知 id 原样返回不吞字。
	var key := str(TRIGGER_KEY.get(trigger_id, ""))
	if key == "" or not I18n.has(key):
		return trigger_id
	return I18n.t(key)


static func star_multiplier(star: int) -> float:
	## 数值只有一份：data/balance/tuning.json（兜底在 Balance.FALLBACK_STAR_MULT）。
	return Balance.star_multiplier(star)


static func scaled_stat(base: int, star: int, rarity: String = "common") -> int:
	return maxi(1, int(round(Balance.final_stat(float(base), star, rarity))))


static func rarity_label(rarity: String) -> String:
	match rarity:
		"uncommon":
			return I18n.t("enum.rarity.uncommon")
		"rare":
			return I18n.t("enum.rarity.rare")
		_:
			return I18n.t("enum.rarity.common")


static func row_label(preferred_row: String) -> String:
	match preferred_row:
		"front":
			return I18n.t("enum.row.front")
		"mid":
			return I18n.t("enum.row.mid")
		"back":
			return I18n.t("enum.row.back")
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
	var star3_impl := _has_star3_morph(skill)
	if lean.is_empty():
		var raw_trigger := trigger_label(str(skill.get("trigger", "")))
		trigger = I18n.content_text("skills", skill_id, "trigger", raw_trigger)
		var generic_body := _generic_skill_body(skill, atk)
		body = I18n.content_text("skills", skill_id, "body", generic_body, {"atk": atk})
		star3 = I18n.content_text("skills", skill_id, "star3", _generic_star3(skill))
	else:
		trigger = I18n.content_text("skills", skill_id, "trigger", trigger)
		body = I18n.content_text("skills", skill_id, "body", body, {"atk": atk})
		if star3 != "" and not star3_impl:
			star3 = PENDING_STAR3_PREFIX + star3
		star3 = I18n.content_text("skills", skill_id, "star3", star3)
	var star3_pending := star3 != "" and not star3_impl
	var habits_out: Array = []
	var raw_progress: Variant = opts.get("habit_progress", {})
	for hid in def.get("habits", []):
		var habit_id := str(hid)
		var hdef := catalog.get_habit(habit_id)
		var row := {
			"id": habit_id,
			"name": I18n.content_text("habits", habit_id, "name", str(hdef.get("name", habit_id))),
			"blurb": I18n.content_text("habits", habit_id, "blurb", str(hdef.get("blurb", ""))),
			"tier2": habit_tier2_text(hdef),
		}
		if typeof(raw_progress) == TYPE_DICTIONARY:
			var prog: Variant = (raw_progress as Dictionary).get(habit_id, {})
			if typeof(prog) == TYPE_DICTIONARY and not (prog as Dictionary).is_empty():
				row["progress"] = prog
		habits_out.append(row)
	var out := {
		"unit_id": unit_id,
		"name": I18n.content_text("units", unit_id, "name", str(def.get("name", unit_id))),
		"star": star,
		"rarity": str(def.get("rarity", "common")),
		"rarity_label": rarity_label(str(def.get("rarity", "common"))),
		"row_label": row_label(str(def.get("preferred_row", ""))),
		"atk": atk,
		"hp": hp,
		"stat_ladder": ladder,
		"skill_id": skill_id,
		"skill_name":
		I18n.content_text("skills", skill_id, "name", str(skill.get("name", skill_id))),
		"skill_trigger": trigger,
		"skill_body": body,
		"star2": I18n.content_text("skills", skill_id, "star2", STAR2_COPY),
		"star3": star3,
		"star3_pending": star3_pending,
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
		out["item_name"] = I18n.content_text(
			"items", item_id, "name", str(item.get("name", item_id))
		)
		out["item_summary"] = item_summary_text(item_id, str(item.get("summary", "")))
		out["item_cost"] = item_cost_text(item_id)
	return out


static func item_summary_text(item_id: String, raw: String) -> String:
	var fallback := str(ITEM_SUMMARY_COPY.get(item_id, raw))
	return I18n.content_text("items", item_id, "summary", fallback)


static func item_benefit_text(item_id: String) -> String:
	var items := ItemCatalog.new()
	items.load_all()
	var raw := str(items.get_item(item_id).get("benefit", ""))
	return I18n.content_text("items", item_id, "benefit", raw)


static func item_cost_text(item_id: String) -> String:
	var items := ItemCatalog.new()
	items.load_all()
	var raw := str(items.get_item(item_id).get("cost", ""))
	return I18n.content_text("items", item_id, "cost", raw)


static func item_cost_line(item_id: String) -> String:
	return cost_line(item_cost_text(item_id))


static func cost_line(raw: String) -> String:
	if raw.strip_edges() == "":
		return ""
	return I18n.t("collection.cost", {"cost": raw})


static func build_item(item_id: String, price: int = -1) -> Dictionary:
	var items := ItemCatalog.new()
	items.load_all()
	var item: Dictionary = items.get_item(item_id)
	if item.is_empty():
		return {}
	var item_name := I18n.content_text("items", item_id, "name", str(item.get("name", item_id)))
	var item_benefit := I18n.content_text("items", item_id, "benefit", str(item.get("benefit", "")))
	var item_cost := I18n.content_text("items", item_id, "cost", str(item.get("cost", "")))
	var is_trinket := str(item.get("kind", "")) == "trinket"
	var out := {
		"unit_id": "",
		"item_id": item_id,
		"name": item_name,
		"star": 0,
		"rarity_label": I18n.t("item.kind_trinket" if is_trinket else "item.kind_snack"),
		"row_label": "",
		"atk": 0,
		"hp": 0,
		"stat_ladder": [],
		"skill_name": "",
		"skill_trigger": "",
		"skill_body": item_summary_text(item_id, str(item.get("summary", ""))),
		"star2": "",
		"star3": "",
		"star3_pending": false,
		"habits": [],
		"item_name": item_name,
		"item_summary": item_summary_text(item_id, str(item.get("summary", ""))),
		"item_benefit": item_benefit,
		"item_cost": item_cost,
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


static func _has_star3_morph(skill: Dictionary) -> bool:
	## 3★ 是否真的实装：by_star["3"] 存在且带非空 effects（只改 vfx 不算机制落地）。
	var by_star: Variant = skill.get("by_star", {})
	if typeof(by_star) != TYPE_DICTIONARY:
		return false
	var morph: Variant = (by_star as Dictionary).get("3", null)
	if typeof(morph) != TYPE_DICTIONARY:
		return false
	var effects: Variant = (morph as Dictionary).get("effects", [])
	return typeof(effects) == TYPE_ARRAY and not (effects as Array).is_empty()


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


static func habit_tier2_text(hdef: Dictionary) -> String:
	## 习性 2 档文案：统一从 data/habits/*.json 的最低档 desc 拼（view 不再硬编码）。
	## 输出字段名仍是 tier2，既有说明面板与测试接口不变；desc 走内容文本覆写（tier<count>_desc）。
	var best: Dictionary = {}
	for tier in hdef.get("tiers", []):
		if typeof(tier) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = tier
		if best.is_empty() or int(d.get("count", 0)) < int(best.get("count", 999)):
			best = d
	if not best.is_empty():
		var count := int(best.get("count", 2))
		var raw_desc := str(best.get("desc", "")).strip_edges()
		if raw_desc != "":
			var habit_id := str(hdef.get("id", ""))
			var desc := I18n.content_text("habits", habit_id, "tier%d_desc" % count, raw_desc)
			return I18n.t("skill_info.habit_tier2", {"count": count, "desc": desc})
	return _generic_habit_tier2(hdef)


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
		"blend_in":
			return "攻击改成全场存活平均值，并进入 %d 拍「和光同尘」（不可被单体选中）" % int(eff.get("beats", 2))
		"lay_flat":
			return (
				"躺平 %d 拍：跳过行动、受伤 −%d，并给相邻友军各 +%d 护盾"
				% [
					int(eff.get("beats", 2)),
					int(eff.get("damage_reduce", 1)),
					int(eff.get("ally_shield", 1))
				]
			)
		"curse_envy":
			return (
				"给对面带饰品的敌人挂 %d 拍「德不配位」（每行动掉血，第 %d 次行动犹豫 %d 拍）"
				% [
					int(eff.get("beats", 3)),
					int(eff.get("hesitate_on_tick", 2)),
					int(eff.get("hesitate_beats", 1))
				]
			)
		"sacrifice_shield":
			return (
				"抽最近友军当前生命的 %d%%，换成等量护盾再 +%d"
				% [int(round(float(eff.get("pct", 0.3)) * 100.0)), int(eff.get("bonus_shield", 1))]
			)
		"learned_helplessness":
			return (
				"对面连续 %d 次出手未击倒，让出手的那只犹豫 %d 拍"
				% [int(eff.get("streak_needed", 3)), int(eff.get("hesitate_beats", 1))]
			)
		"fool_immunity":
			return "不吃控制（犯困/犹豫/诱导/易空），普攻目标随缘挑"
		"over_work":
			return (
				"全场记账：输出唯一最高者造成伤害 ×%s，承伤唯一最高者受伤 ×%s"
				% [str(eff.get("work_mult", 0.7)), str(eff.get("hit_mult", 1.3))]
			)
		"link_water":
			return "开场链接己方生命最高与最低的两只不同单位，伤害与治疗 50/50 平摊"
		"karma_debt":
			return (
				"前 %d 拍受伤记为债，第 %d 拍对敌方攻击最高者讨还债 ×%s 真伤（上限目标最大生命一半）"
				% [
					int(eff.get("window_beats", 3)),
					int(eff.get("settle_beat", 4)),
					str(eff.get("multiplier", 1.2)),
				]
			)
		"fortune":
			return (
				"单次伤害达最大生命 %d%% 算重击：第 1 次先加 %s 倍护盾，第 2 次伤害 +%d%%，福祸交替"
				% [
					int(round(float(eff.get("heavy_pct", 0.4)) * 100.0)),
					str(eff.get("bless_mult", 2)),
					int(round((float(eff.get("curse_mult", 1.5)) - 1.0) * 100.0)),
				]
			)
		"enlighten":
			return (
				"己方存活不超过上阵一半时悟道一次：回满血、%d 拍不可被单体选中，结束对敌方前排各 1 点真伤并自回 1 血" % int(eff.get("beats", 2))
			)
		"blur_counter":
			return (
				"每 %d 次单体受击第 2、4 次闪避；每 %d 次普攻第 2、4 次打偏"
				% [int(eff.get("cycle", 5)), int(eff.get("cycle", 5))]
			)
		"hoard_charge":
			return (
				"每 %d 次行动攒 1 层，第 %d 次攻击 +%d 伤害"
				% [
					int(eff.get("actions", 3)),
					int(eff.get("actions", 3)) + 1,
					int(eff.get("bonus", 2)),
				]
			)
		"misstep_swing":
			return "己方有单位阵亡时，下次攻击 +%d 伤害" % int(eff.get("bonus", 1))
		"head_in_sand":
			return (
				"埋头 %d 拍不可被单体选中，下一拍攻击对面前排并 +%d 伤害"
				% [int(eff.get("beats", 1)), int(eff.get("bonus_damage", 2))]
			)
		"last_man":
			return (
				"生命不超过最大生命的 %d/%d 时，攻击 +%d 伤害"
				% [int(eff.get("hp_num", 1)), int(eff.get("hp_den", 3)), int(eff.get("bonus", 1))]
			)
		"extra_step":
			return (
				"对对面前排造成攻击 +%d 的伤害，自己下一拍犹豫 %d 拍"
				% [int(eff.get("bonus_damage", 1)), int(eff.get("hesitate_beats", 1))]
			)
		"still_counter":
			return (
				"每跳过 1 拍，下次攻击 +%d 伤害（最多攒 %d 层）"
				% [int(eff.get("bonus_per_skip", 1)), int(eff.get("cap", 2))]
			)
		_:
			return t


static func leader_stage_line(leader_def: Dictionary) -> String:
	## 带队人卡片阶段摘要：阶段名 + at_round（只读 leader json 的 stages[]）；
	## 阶段 name/text 走内容文本覆写（leaders.<leader_id>.stage<N>_name|text，N = 阶段 index）。
	var raw: Variant = leader_def.get("stages", [])
	if typeof(raw) != TYPE_ARRAY or (raw as Array).is_empty():
		return ""
	var leader_id := str(leader_def.get("id", ""))
	var parts: Array = []
	for pos in (raw as Array).size():
		var entry: Variant = (raw as Array)[pos]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var st: Dictionary = entry
		var index := int(st.get("index", pos + 1))
		var stage_name := I18n.content_text(
			"leaders", leader_id, "stage%d_name" % index, str(st.get("name", ""))
		)
		(
			parts
			. append(
				(
					I18n
					. t(
						"leader.stage_line_item",
						{"round": int(st.get("at_round", 0)), "name": stage_name},
					)
				)
			)
		)
	if parts.is_empty():
		return ""
	return I18n.t("leader.stage_line", {"list": I18n.t("leader.stage_line_join").join(parts)})


static func leader_stage_rows(leader_def: Dictionary) -> Array[String]:
	## 三阶段完整文案行：每行「第{round}回合 {阶段名}：{效果文本}」（走内容文本覆写）。
	var rows: Array[String] = []
	var raw: Variant = leader_def.get("stages", [])
	if typeof(raw) != TYPE_ARRAY:
		return rows
	var leader_id := str(leader_def.get("id", ""))
	for pos in (raw as Array).size():
		var entry: Variant = (raw as Array)[pos]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var st: Dictionary = entry
		var index := int(st.get("index", pos + 1))
		var stage_name := I18n.content_text(
			"leaders", leader_id, "stage%d_name" % index, str(st.get("name", ""))
		)
		var stage_text := I18n.content_text(
			"leaders", leader_id, "stage%d_text" % index, str(st.get("text", ""))
		)
		(
			rows
			. append(
				(
					I18n
					. t(
						"leader.stage_tooltip_item",
						{
							"round": int(st.get("at_round", 0)),
							"name": stage_name,
							"text": stage_text,
						},
					)
				)
			)
		)
	return rows


static func leader_stage_tooltip(leader_def: Dictionary) -> String:
	return "\n".join(leader_stage_rows(leader_def))
