class_name BattleAwards
extends RefCounted

## 战斗结算「本场之最」：纯函数，只做事实型称号（理由必须带数字，不做加权综合分）。
## 输入 RunLoop.last_battle_report（或同结构的参战者快照数组），最多返回 3 条：
##   1) 必出「输出王」：damage_dealt 最高且 > 0；全员 0 伤害（如开局即败）则整块不出。
##   2) 从「铁壁 / 摸鱼大师 / 奶妈」里再选 2 条：每条有门槛，按分差大优先
##      （领先第一与第二名的差值 → 第一名数值 → 固定顺序 铁壁/摸鱼大师/奶妈）。
## 同一棋子最多一个称号（按 uid 绑定，不按 unit_id 聚合）；数据不足就少发，不强行凑。
## 平局规则：数值相同取 uid 小者，uid 也相同取 slot 小者。
## 输出元素：{id, title, uid, unit_id, name, star, slot, value, line}。

const MAX_AWARDS := 3

## 三条候选称号（门槛 value >= min_value 才可发）：
## - iron_wall 铁壁：承受伤害（damage_taken）最高，需 > 0。
## - slacker 摸鱼大师：跳过行动（skips）最多，需 >= 1；不用「actions 最少」口径。
## - healer 奶妈：治疗贡献 + 护盾获得（healed + shielded）最高，需 > 0。
const CATEGORIES := [
	{
		"id": "iron_wall",
		"title_key": "award.title.iron_wall",
		"metric": "damage_taken",
		"min_value": 1
	},
	{"id": "slacker", "title_key": "award.title.slacker", "metric": "skips", "min_value": 1},
	{"id": "healer", "title_key": "award.title.healer", "metric": "support", "min_value": 1},
]


static func select(report: Variant) -> Array:
	var awards: Array = []
	var pool := _fighters_from(report)
	if pool.is_empty():
		return awards
	var top := _leader(pool, "damage_dealt", 1)
	if top.is_empty():
		return awards
	var top_fighter: Dictionary = top["fighter"]
	awards.append(
		_make_award(
			"top_damage",
			I18n.t("award.title.top_damage"),
			top_fighter,
			int(top["value"]),
			I18n.t("award.line.top_damage", {"value": int(top["value"])})
		)
	)
	pool = _without(pool, top_fighter)
	var used: Array = []
	while awards.size() < MAX_AWARDS:
		var picked := _pick_category(pool, used)
		if picked.is_empty():
			break
		var cat: Dictionary = picked["category"]
		var fighter: Dictionary = picked["fighter"]
		var value := int(picked["value"])
		var line := ""
		match str(cat["id"]):
			"iron_wall":
				line = I18n.t("award.line.iron_wall", {"value": value})
			"slacker":
				line = I18n.t("award.line.slacker", {"value": value})
			"healer":
				line = (
					I18n
					. t(
						"award.line.healer",
						{
							"healed": int(fighter.get("healed", 0)),
							"shielded": int(fighter.get("shielded", 0)),
						}
					)
				)
		awards.append(
			_make_award(str(cat["id"]), I18n.t(str(cat["title_key"])), fighter, value, line)
		)
		used.append(str(cat["id"]))
		pool = _without(pool, fighter)
	return awards


static func _fighters_from(report: Variant) -> Array:
	var out: Array = []
	var list: Variant = []
	if typeof(report) == TYPE_DICTIONARY:
		list = (report as Dictionary).get("combatants", [])
	elif typeof(report) == TYPE_ARRAY:
		list = report
	if typeof(list) != TYPE_ARRAY:
		return out
	for entry in list:
		if typeof(entry) == TYPE_DICTIONARY:
			out.append((entry as Dictionary).duplicate(true))
	return out


static func _fighter_key(fighter: Dictionary) -> String:
	var uid := int(fighter.get("uid", 0))
	if uid > 0:
		return "u%d" % uid
	return "s%d" % int(fighter.get("slot", 0))


static func _without(pool: Array, target: Dictionary) -> Array:
	var key := _fighter_key(target)
	var out: Array = []
	for fighter in pool:
		if _fighter_key(fighter as Dictionary) != key:
			out.append(fighter)
	return out


static func _metric_value(fighter: Dictionary, metric: String) -> int:
	match metric:
		"damage_dealt":
			return int(fighter.get("damage_dealt", 0))
		"damage_taken":
			return int(fighter.get("damage_taken", 0))
		"skips":
			return int(fighter.get("skips", 0))
		"support":
			return int(fighter.get("healed", 0)) + int(fighter.get("shielded", 0))
	return 0


static func _is_better(candidate: Dictionary, best: Dictionary, metric: String) -> bool:
	## 值高者胜；同值取 uid 小者，再同取 slot 小者。
	if best.is_empty():
		return true
	var cv := _metric_value(candidate, metric)
	var bv := _metric_value(best, metric)
	if cv != bv:
		return cv > bv
	var cu := int(candidate.get("uid", 0))
	var bu := int(best.get("uid", 0))
	if cu != bu:
		return cu < bu
	return int(candidate.get("slot", 0)) < int(best.get("slot", 0))


static func _leader(pool: Array, metric: String, min_value: int) -> Dictionary:
	## 返回 {fighter, value, second}：leader 为达标参战者里的第一名，second 为其余人中的最高值（没有则 0）；不足门槛返回 {}。
	var best: Dictionary = {}
	for fighter in pool:
		if typeof(fighter) != TYPE_DICTIONARY:
			continue
		var f: Dictionary = fighter
		if _metric_value(f, metric) < min_value:
			continue
		if _is_better(f, best, metric):
			best = f
	if best.is_empty():
		return {}
	var best_value := _metric_value(best, metric)
	var second := 0
	var skipped_self := false
	for fighter in pool:
		if typeof(fighter) != TYPE_DICTIONARY:
			continue
		var f2: Dictionary = fighter
		if _fighter_key(f2) == _fighter_key(best):
			skipped_self = true
			continue
		second = maxi(second, _metric_value(f2, metric))
	if not skipped_self:
		second = 0
	return {"fighter": best, "value": best_value, "second": second}


static func _pick_category(pool: Array, used: Array) -> Dictionary:
	## 在剩余参战者里给三条候选称号排名：分差（第一名 - 第二名）大者优先，
	## 分差相同比第一名数值，再相同按 CATEGORIES 固定顺序。
	var winner: Dictionary = {}
	var winner_margin := -1
	var winner_value := -1
	for cat in CATEGORIES:
		var cat_id := str(cat["id"])
		if used.has(cat_id):
			continue
		var lead := _leader(pool, str(cat["metric"]), int(cat["min_value"]))
		if lead.is_empty():
			continue
		var value := int(lead["value"])
		var margin := value - int(lead["second"])
		var better := false
		if winner.is_empty():
			better = true
		elif margin > winner_margin:
			better = true
		elif margin == winner_margin and value > winner_value:
			better = true
		if better:
			winner = {
				"category": cat,
				"fighter": lead["fighter"],
				"value": value,
				"margin": margin,
			}
			winner_margin = margin
			winner_value = value
	return winner


static func _make_award(
	id: String, title: String, fighter: Dictionary, value: int, line: String
) -> Dictionary:
	return {
		"id": id,
		"title": title,
		"uid": int(fighter.get("uid", 0)),
		"unit_id": str(fighter.get("unit_id", "")),
		"name": str(fighter.get("name", fighter.get("unit_id", ""))),
		"star": int(fighter.get("star", 1)),
		"slot": int(fighter.get("slot", 0)),
		"value": value,
		"line": line,
	}
