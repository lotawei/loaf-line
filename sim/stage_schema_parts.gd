class_name StageSchemaParts
extends RefCounted

## StageSchema 子校验块：经济覆盖 / 事件 / 回合敌阵与权重 / 奖励 / 带队人阶段 /
## 池配比 / 组合关引用。全 static、入参只有数值/字符串/字典/数组/错误数组，
## 不反向引用 StageSchema（errors: Array[String] 就地 append）。

const ECONOMY_OVERRIDE_KEYS := [
	"starting_gold",
	"gold_per_round",
	"gold_per_win",
	"starting_hearts",
	"reroll_cost",
	"interest_per_stack",
	"interest_cap",
	"sell_refund_floor",
]
const FORBIDDEN_OVERRIDE_KEYS := [
	"wins_to_clear",
	"shop_slot_count",
	"bench_slot_count",
	"rarity_price",
]
const MODIFIER_FIELDS := ["type", "params"]
const MODIFIER_PARAM_FIELDS := ["rounds", "wet_beats"]


static func _is_int(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		var f := float(value)
		return absf(f - round(f)) < 0.000001 and absf(f) < 1000000000.0
	return false


static func _validate_economy(raw: Variant, source: String, errors: Array[String]) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: economy 必须是对象" % source)
		return
	var economy: Dictionary = raw
	for key in economy.keys():
		if str(key) != "overrides":
			errors.append("%s: economy.%s 不是允许的字段（只有 overrides）" % [source, str(key)])
	if not economy.has("overrides"):
		return
	var raw_overrides: Variant = economy["overrides"]
	if typeof(raw_overrides) != TYPE_DICTIONARY:
		errors.append("%s: economy.overrides 必须是对象" % source)
		return
	var overrides: Dictionary = raw_overrides
	for key in overrides.keys():
		var k := str(key)
		var path := "economy.overrides.%s" % k
		if k in FORBIDDEN_OVERRIDE_KEYS:
			errors.append("%s: %s 禁止按关覆盖（关长度由 rounds.length 决定；UI 布局与全局价格表不随关变）" % [source, path])
		elif not (k in ECONOMY_OVERRIDE_KEYS):
			errors.append("%s: %s 不在白名单" % [source, path])
		elif not _is_int(overrides[key]):
			errors.append("%s: %s 必须是整数" % [source, path])
		elif k == "starting_hearts" and int(overrides[key]) < 1:
			errors.append("%s: %s 必须 >= 1" % [source, path])
		elif int(overrides[key]) < 0:
			errors.append("%s: %s 必须 >= 0" % [source, path])


static func _validate_events(
	raw: Variant, source: String, events: Dictionary, errors: Array[String]
) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: events 必须是对象" % source)
		return
	var data: Dictionary = raw
	for key in data.keys():
		var k := str(key)
		if k != "enabled" and k != "per_round":
			errors.append("%s: events.%s 不是允许的字段" % [source, k])
	if data.has("enabled"):
		var raw_enabled: Variant = data["enabled"]
		if typeof(raw_enabled) != TYPE_ARRAY:
			errors.append("%s: events.enabled 必须是数组" % source)
		else:
			var seen := {}
			var enabled_list: Array = raw_enabled
			for i in enabled_list.size():
				var entry: Variant = enabled_list[i]
				if typeof(entry) != TYPE_STRING or str(entry) == "":
					errors.append("%s: events.enabled[%d] 必须是事件 id" % [source, i])
					continue
				var event_id := str(entry)
				if seen.has(event_id):
					errors.append("%s: events.enabled[%d]=%s 重复" % [source, i, event_id])
				seen[event_id] = true
				if not events.has(event_id):
					errors.append(
						"%s: events.enabled[%d]=%s 不存在于 data/events" % [source, i, event_id]
					)
				elif not bool(events[event_id]):
					errors.append(
						"%s: events.enabled[%d]=%s 在事件数据里不是 enabled:true" % [source, i, event_id]
					)
	if data.has("per_round"):
		var per_raw: Variant = data["per_round"]
		if not _is_int(per_raw) or not (int(per_raw) in [0, 1]):
			errors.append("%s: events.per_round 只能是 0 或 1" % source)


static func _validate_modifier(
	raw: Variant, source: String, errors: Array[String], round_count: int
) -> void:
	## 关卡专属规则段（可选）：type 走 StageModifiers.TYPES 白名单；未知类型/字段/越界回合直接报错。
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: modifier 必须是对象" % source)
		return
	var data: Dictionary = raw
	for key in data.keys():
		if not (str(key) in MODIFIER_FIELDS):
			errors.append("%s: modifier.%s 不是允许的字段（只有 type/params）" % [source, str(key)])
	var type_raw: Variant = data.get("type", "")
	var allowed := " / ".join(PackedStringArray(StageModifiers.TYPES))
	if typeof(type_raw) != TYPE_STRING or not StageModifiers.has_type(str(type_raw)):
		errors.append("%s: modifier.type=%s 不支持（只支持 %s）" % [source, str(type_raw), allowed])
		return
	if not data.has("params"):
		errors.append("%s: modifier.params 必填" % source)
		return
	var raw_params: Variant = data["params"]
	if typeof(raw_params) != TYPE_DICTIONARY:
		errors.append("%s: modifier.params 必须是对象" % source)
		return
	var params: Dictionary = raw_params
	for key in params.keys():
		if not (str(key) in MODIFIER_PARAM_FIELDS):
			errors.append("%s: modifier.params.%s 不是允许的参数" % [source, str(key)])
	_validate_modifier_rounds(params.get("rounds", null), source, errors, round_count)
	_validate_modifier_wet_beats(params.get("wet_beats", null), source, errors)


static func _validate_modifier_rounds(
	raw: Variant, source: String, errors: Array[String], round_count: int
) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("%s: modifier.params.rounds 必须是回合号数组" % source)
		return
	var rounds: Array = raw
	if rounds.is_empty():
		errors.append("%s: modifier.params.rounds 不能为空" % source)
		return
	var seen := {}
	for i in rounds.size():
		var entry: Variant = rounds[i]
		if not _is_int(entry):
			errors.append("%s: modifier.params.rounds[%d] 必须是整数回合号" % [source, i])
			continue
		var round_no := int(entry)
		if round_no < 1 or (round_count > 0 and round_no > round_count):
			errors.append(
				(
					"%s: modifier.params.rounds[%d]=%d 超出本关回合范围 1~%d"
					% [source, i, round_no, round_count]
				)
			)
		if seen.has(round_no):
			errors.append("%s: modifier.params.rounds[%d]=%d 重复" % [source, i, round_no])
		seen[round_no] = true


static func _validate_modifier_wet_beats(
	raw: Variant, source: String, errors: Array[String]
) -> void:
	if not _is_int(raw):
		errors.append("%s: modifier.params.wet_beats 必须是整数（1~3）" % source)
		return
	var beats := int(raw)
	if beats < 1 or beats > 3:
		errors.append("%s: modifier.params.wet_beats=%d 必须在 1~3" % [source, beats])


static func _validate_rounds(
	raw: Variant, source: String, units: Dictionary, errors: Array[String]
) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("%s: rounds 必须是数组" % source)
		return
	var rounds: Array = raw
	if rounds.is_empty() or rounds.size() > 12:
		errors.append("%s: rounds 必须有 1~12 条（当前 %d）" % [source, rounds.size()])
	for i in rounds.size():
		var round_path := "rounds[%d]" % i
		var raw_round: Variant = rounds[i]
		if typeof(raw_round) != TYPE_DICTIONARY:
			errors.append("%s: %s 必须是对象" % [source, round_path])
			continue
		var rd: Dictionary = raw_round
		if not _is_int(rd.get("round", null)) or int(rd.get("round", -1)) != i + 1:
			errors.append("%s: %s.round 必须是 %d（连续 1..N）" % [source, round_path, i + 1])
		if not rd.has("enemy"):
			errors.append("%s: %s 缺少 enemy" % [source, round_path])
		else:
			_validate_round_enemy(rd["enemy"], source, round_path, units, errors)
		if not rd.has("shop_weights"):
			errors.append("%s: %s 缺少 shop_weights" % [source, round_path])
		else:
			_validate_weights(rd["shop_weights"], source, round_path, errors)


static func _validate_round_enemy(
	raw: Variant, source: String, round_path: String, units: Dictionary, errors: Array[String]
) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("%s: %s.enemy 必须是数组" % [source, round_path])
		return
	var enemy_list: Array = raw
	if enemy_list.is_empty():
		errors.append("%s: %s.enemy 至少 1 条" % [source, round_path])
	var seen_slots := {}
	for j in enemy_list.size():
		var entry_path := "%s.enemy[%d]" % [round_path, j]
		var raw_entry: Variant = enemy_list[j]
		if typeof(raw_entry) != TYPE_DICTIONARY:
			errors.append("%s: %s 必须是对象" % [source, entry_path])
			continue
		var entry: Dictionary = raw_entry
		var slot_raw: Variant = entry.get("slot", null)
		if not _is_int(slot_raw):
			errors.append("%s: %s.slot 必须是整数" % [source, entry_path])
		else:
			var slot := int(slot_raw)
			if slot < 0 or slot >= 5:
				errors.append("%s: %s.slot=%d 必须在 0..4" % [source, entry_path, slot])
			elif seen_slots.has(slot):
				errors.append("%s: %s.slot=%d 同回合重复" % [source, entry_path, slot])
			seen_slots[slot] = true
		var unit_raw: Variant = entry.get("unit_id", null)
		if typeof(unit_raw) != TYPE_STRING or str(unit_raw) == "":
			errors.append("%s: %s.unit_id 必须是非空字符串" % [source, entry_path])
		elif not units.has(str(unit_raw)):
			errors.append("%s: %s.unit_id=%s 不存在" % [source, entry_path, str(unit_raw)])
		var star_raw: Variant = entry.get("star", null)
		if not _is_int(star_raw):
			errors.append("%s: %s.star 必须是整数" % [source, entry_path])
		elif int(star_raw) < 1 or int(star_raw) > 3:
			errors.append("%s: %s.star=%d 必须在 1..3" % [source, entry_path, int(star_raw)])


static func _validate_weights(
	raw: Variant, source: String, round_path: String, errors: Array[String]
) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("%s: %s.shop_weights 必须是数组" % [source, round_path])
		return
	var weights: Array = raw
	if weights.size() != 3:
		errors.append(
			"%s: %s.shop_weights 必须是长度 3 的数组（当前 %d）" % [source, round_path, weights.size()]
		)
	var total := 0
	var all_ints := true
	for k in weights.size():
		if not _is_int(weights[k]) or int(weights[k]) < 0:
			errors.append("%s: %s.shop_weights[%d] 必须是非负整数" % [source, round_path, k])
			all_ints = false
		else:
			total += int(weights[k])
	if all_ints and weights.size() == 3 and total <= 0:
		errors.append("%s: %s.shop_weights 合计必须 > 0" % [source, round_path])


static func _validate_rewards(raw: Variant, source: String, errors: Array[String]) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: rewards 必须是对象" % source)
		return
	var rewards: Dictionary = raw
	for key in rewards.keys():
		var k := str(key)
		if k == "gold_on_clear":
			if not _is_int(rewards[key]) or int(rewards[key]) < 0:
				errors.append("%s: rewards.gold_on_clear 必须是非负整数" % source)
		elif k == "gold_per_win":
			errors.append("%s: rewards.gold_per_win 不允许（仍在 economy.json，不按关复制）" % source)
		else:
			errors.append("%s: rewards.%s 不是允许的字段" % [source, k])


static func _validate_leader_stages(
	d: Dictionary, source: String, ctx: Dictionary, errors: Array[String]
) -> void:
	var raw_stages: Variant = d["stages"]
	if typeof(raw_stages) != TYPE_ARRAY:
		errors.append("%s: stages 必须是数组" % source)
		return
	var stages: Array = raw_stages
	if stages.is_empty() or stages.size() > 3:
		errors.append("%s: stages 必须有 1~3 条（当前 %d）" % [source, stages.size()])
	var max_rounds := int(ctx.get("max_rounds", 0))
	var prev_at := 0
	for i in stages.size():
		var stage_path := "stages[%d]" % i
		var raw_stage: Variant = stages[i]
		if typeof(raw_stage) != TYPE_DICTIONARY:
			errors.append("%s: %s 必须是对象" % [source, stage_path])
			continue
		var sd: Dictionary = raw_stage
		if not _is_int(sd.get("index", null)) or int(sd.get("index", -1)) != i + 1:
			errors.append("%s: %s.index 必须是 %d" % [source, stage_path, i + 1])
		for key in ["name", "text"]:
			var value: Variant = sd.get(key, "")
			if typeof(value) != TYPE_STRING or str(value).strip_edges() == "":
				errors.append("%s: %s.%s 必须是非空字符串" % [source, stage_path, key])
		var at_raw: Variant = sd.get("at_round", null)
		if not _is_int(at_raw):
			errors.append("%s: %s.at_round 必须是整数" % [source, stage_path])
		else:
			var at := int(at_raw)
			if at < 1:
				errors.append("%s: %s.at_round 必须 >= 1" % [source, stage_path])
			elif at <= prev_at:
				errors.append("%s: %s.at_round 必须严格递增" % [source, stage_path])
			elif max_rounds > 0 and at > max_rounds:
				errors.append(
					"%s: %s.at_round=%d 超过最长关卡回合数 %d（阶段永不触发）" % [source, stage_path, at, max_rounds]
				)
			prev_at = maxi(prev_at, at)
		var raw_effects: Variant = sd.get("effects", null)
		if typeof(raw_effects) != TYPE_ARRAY or (raw_effects as Array).is_empty():
			errors.append("%s: %s.effects 必须是非空数组" % [source, stage_path])
		else:
			for j in (raw_effects as Array).size():
				var eff_raw: Variant = (raw_effects as Array)[j]
				if (
					typeof(eff_raw) != TYPE_DICTIONARY
					or str((eff_raw as Dictionary).get("type", "")) == ""
				):
					errors.append("%s: %s.effects[%d].type 必须是非空字符串" % [source, stage_path, j])
	if stages.is_empty():
		return
	var first_raw: Variant = stages[0]
	if typeof(first_raw) != TYPE_DICTIONARY:
		return
	var first: Dictionary = first_raw
	var first_effects: Variant = first.get("effects", [])
	if typeof(first_effects) == TYPE_ARRAY and not (first_effects as Array).is_empty():
		var first_effect: Variant = (first_effects as Array)[0]
		if typeof(first_effect) == TYPE_DICTIONARY:
			var effect_type := str((first_effect as Dictionary).get("type", ""))
			if str(d.get("passive_id", "")) != effect_type:
				errors.append(
					(
						"%s: passive_id=%s 必须等于 stages[0].effects[0].type=%s"
						% [source, str(d.get("passive_id", "")), effect_type]
					)
				)
	if str(d.get("passive", "")) != str(first.get("text", "")):
		errors.append("%s: passive 必须等于 stages[0].text（避免两份文案漂移）" % source)


static func _validate_roster_mix(
	raw: Variant, source: String, ids: Array, units: Dictionary, errors: Array[String]
) -> void:
	if typeof(raw) != TYPE_ARRAY or (raw as Array).size() != 3:
		errors.append("%s: mix 必须是长度 3 的数组 [common, uncommon, rare]" % source)
		return
	var mix: Array = raw
	var mix_total := 0
	var mix_ok := true
	for i in 3:
		if not _is_int(mix[i]) or int(mix[i]) < 0:
			errors.append("%s: mix[%d] 必须是非负整数" % [source, i])
			mix_ok = false
		else:
			mix_total += int(mix[i])
	if not mix_ok:
		return
	if ids.size() != mix_total:
		errors.append("%s: units 数量 %d 与 mix 合计 %d 不一致" % [source, ids.size(), mix_total])
		return
	var rarity_counts := {"common": 0, "uncommon": 0, "rare": 0}
	for unit_id in ids:
		if not units.has(unit_id):
			continue
		var unit_def: Dictionary = units[unit_id]
		var rarity := str(unit_def.get("rarity", "common"))
		if rarity_counts.has(rarity):
			rarity_counts[rarity] = int(rarity_counts[rarity]) + 1
	var names := ["common", "uncommon", "rare"]
	for i in 3:
		var rarity_name: String = names[i]
		if int(rarity_counts[rarity_name]) != int(mix[i]):
			errors.append(
				(
					"%s: mix[%d]=%d 但 units 里 %s 实测 %d 只"
					% [source, i, int(mix[i]), rarity_name, int(rarity_counts[rarity_name])]
				)
			)


static func _check_combo_refs(
	stage: Dictionary, source: String, ctx: Dictionary, errors: Array[String]
) -> void:
	var units: Dictionary = ctx.get("units", {})
	for side_key in ["player", "enemy"]:
		var raw: Variant = stage.get(side_key, [])
		if typeof(raw) != TYPE_ARRAY:
			continue
		var entries: Array = raw
		for i in entries.size():
			var entry_raw: Variant = entries[i]
			if typeof(entry_raw) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = entry_raw
			var unit_id := str(entry.get("unit_id", ""))
			if unit_id != "" and not units.has(unit_id):
				errors.append(
					"%s: %s[%d].unit_id=%s 不存在于 data/units" % [source, side_key, i, unit_id]
				)
