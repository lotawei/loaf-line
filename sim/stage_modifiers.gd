class_name StageModifiers
extends RefCounted

## 关卡专属规则（data/stages/runs/<id>.json 的 modifier 段）：纯规则、确定性、不消耗随机流。
## 现支持 evening_shower「夕照阵雨」：命中回合开战时把双方全场挂「湿」N 拍，并在双方后排登记水洼
## （复用既有 `apply_status` / `HabitRuntime.register_puddle` 原语，不加新状态、不改数值表）。
## 全 static，`host` 为 RunLoop 实例：动态读 `_stage_tables` / `_round_index` / `_battle` 并写
## `_battle_event_notice`（不写 `host: RunLoop` 以避免 class_name 循环引用，同 sim/run_battle_flow.gd）。
## Battle / RunLoop 只在开战处薄接入一行（RunBattleFlow.begin_battle），不按 stage_id 散落分支。

const TYPES := ["evening_shower"]
const SOURCE_ID := "stage_evening_shower"


static func has_type(type_name: String) -> bool:
	return type_name in TYPES


static func display_name(type_name: String) -> String:
	return I18n.t("stage.modifier.%s.name" % type_name)


static func rounds_of(modifier: Dictionary) -> Array:
	var params: Variant = modifier.get("params", {})
	if typeof(params) != TYPE_DICTIONARY:
		return []
	var raw: Variant = (params as Dictionary).get("rounds", [])
	var out: Array = []
	if typeof(raw) == TYPE_ARRAY:
		for entry in raw as Array:
			out.append(int(entry))
	return out


static func wet_beats_of(modifier: Dictionary) -> int:
	var params: Variant = modifier.get("params", {})
	if typeof(params) != TYPE_DICTIONARY:
		return 1
	return maxi(1, int((params as Dictionary).get("wet_beats", 1)))


static func summary_text(modifier: Dictionary) -> String:
	var type_name := str(modifier.get("type", ""))
	if not has_type(type_name):
		return ""
	return I18n.t(
		"stage.modifier.%s.summary" % type_name,
		{"rounds": _rounds_text(modifier), "beats": wet_beats_of(modifier)}
	)


static func notice_text(modifier: Dictionary) -> String:
	var type_name := str(modifier.get("type", ""))
	if not has_type(type_name):
		return ""
	return I18n.t("stage.modifier.%s.notice" % type_name, {"beats": wet_beats_of(modifier)})


static func card_text(modifier: Dictionary) -> String:
	var type_name := str(modifier.get("type", ""))
	if not has_type(type_name):
		return ""
	return I18n.t(
		"stage.modifier.card", {"name": display_name(type_name), "text": summary_text(modifier)}
	)


static func _rounds_text(modifier: Dictionary) -> String:
	var parts: Array = []
	for round_no in rounds_of(modifier):
		parts.append(str(round_no))
	return " / ".join(PackedStringArray(parts))


static func apply_battle_opening(host) -> bool:
	## 开战薄接入：关卡带 modifier 且当前回合命中 params.rounds 时应用规则；返回是否触发。
	var modifier: Dictionary = host._stage_tables.modifier()
	if modifier.is_empty():
		return false
	match str(modifier.get("type", "")):
		"evening_shower":
			return _apply_evening_shower(host, modifier)
		_:
			return false


static func _apply_evening_shower(host, modifier: Dictionary) -> bool:
	var battle: Battle = host._battle
	if battle == null:
		return false
	if not (int(host._round_index) in rounds_of(modifier)):
		return false
	var beats := wet_beats_of(modifier)
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in Board.SLOT_COUNT:
			var unit: Combatant = battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			if unit.has_status("wet"):
				continue  ## 已存在不刷新：事件/其他来源已挂湿就保持原拍数
			unit.apply_status("wet", beats)
			(
				battle
				. _emit(
					{
						"type": "status_applied",
						"status": "wet",
						"side": unit.side,
						"slot": unit.slot,
						"beats": beats,
						"unit_id": unit.unit_id,
						"source": SOURCE_ID,
					}
				)
			)
		## 后排靠河：开场地面留水洼（复用 register_puddle，含湿漉漉联动）。
		for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
			battle._habits.register_puddle(side, slot, -1, -1)
	if str(host._battle_event_notice) == "":
		host._battle_event_notice = (
			I18n
			. t(
				"stage.modifier.battle_notice",
				{
					"name": display_name(str(modifier.get("type", ""))),
					"text": notice_text(modifier),
				}
			)
		)
	return true
