class_name SkillInfoCopy
extends RefCounted

## 角色技能说明文案：数值与模拟层同一套星级倍率；六只瘦循环对齐文案底稿。
## 纯数据，不碰节点、不改规则。

## 2★ 只升级演出（横幅星阶徽章 + 技能特效配方档位），不改机制；全角色共用一句。
const STAR2_COPY := "技能演出升级：施放横幅与技能特效更醒目。"
## 3★ 文案对应 data/skills/*.json 的 by_star["3"]；缺失时自动加此前缀，避免说明面板放空炮
## （24 只池内棋子均已实装 by_star["3"]，此兜底留给后续新增角色）。
const PENDING_STAR3_PREFIX := "（3★ 升级待实装）"

## 静态表常量拆到 view/skill_info_copy_data.gd（真值在 SkillInfoCopyData），保留同名别名外部读法不变。
const LEAN_SKILL := SkillInfoCopyData.LEAN_SKILL
const ITEM_SUMMARY_COPY := SkillInfoCopyData.ITEM_SUMMARY_COPY
const TRIGGER_KEY := SkillInfoCopyData.TRIGGER_KEY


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
	if opts.has("merge_hint"):
		out["merge_hint"] = opts["merge_hint"]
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
	## 具体效果短语实现迁至 SkillInfoCopyParts（薄委托，调用路径不变）。
	return SkillInfoCopyParts.effect_phrase(eff, atk)


static func leader_stage_line(leader_def: Dictionary) -> String:
	## 带队人阶段摘要实现迁至 SkillInfoCopyParts（薄委托）。
	return SkillInfoCopyParts.leader_stage_line(leader_def)


static func leader_stage_rows(leader_def: Dictionary) -> Array[String]:
	## 三阶段完整文案行实现迁至 SkillInfoCopyParts（薄委托）。
	return SkillInfoCopyParts.leader_stage_rows(leader_def)


static func leader_stage_tooltip(leader_def: Dictionary) -> String:
	## 三阶段提示实现迁至 SkillInfoCopyParts（薄委托）。
	return SkillInfoCopyParts.leader_stage_tooltip(leader_def)
