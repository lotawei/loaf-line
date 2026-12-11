class_name VfxTargeting
extends RefCounted

## 表现层技能落点：只读技能数据里的 target 描述 + 出手者 side/slot，推出屏幕定位用的格。
## 不调用 sim 私有选敌逻辑，也不改战斗规则；同列偏好与公开棋盘枚举对齐。

const SELF_EFFECT_TYPES := {
	"play_dead": true,
	"heal_self": true,
	"gain_shield": true,
	"hide": true,
	"bath": true,
}


## 从技能 effects 里取第一个「有落点含义」的 target 令牌；自身类效果或没有 target → 空串。
static func primary_target_token(skill_def: Dictionary) -> String:
	var effects: Variant = skill_def.get("effects", [])
	if typeof(effects) != TYPE_ARRAY:
		return ""
	for raw in effects:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var effect: Dictionary = raw
		var etype := str(effect.get("type", ""))
		if SELF_EFFECT_TYPES.has(etype) and not effect.has("target"):
			return ""
		if effect.has("target"):
			return str(effect.get("target", "")).strip_edges()
		## damage_enemy_front 一类把目标写进 type 名
		if etype.begins_with("damage_enemy_front"):
			return "enemy_front"
		if etype.begins_with("damage_enemy_back"):
			return "enemy_back"
	return ""


## 返回 {"side": int, "slot": int}；自身技能返回空字典（调用方用出手者坐标）。
static func presentation_target(
	actor_side: int, actor_slot: int, skill_def: Dictionary
) -> Dictionary:
	var token := primary_target_token(skill_def)
	if token == "":
		return {}
	return resolve_token(actor_side, actor_slot, token)


static func resolve_token(actor_side: int, actor_slot: int, token: String) -> Dictionary:
	var enemy := _other_side(actor_side)
	match token:
		"enemy_front", "attack_target":
			return {"side": enemy, "slot": Board.Slot.FRONT_LEFT}
		"enemy_front_same_column":
			return {"side": enemy, "slot": _same_column_front_slot(actor_slot)}
		"enemy_back":
			return {"side": enemy, "slot": Board.Slot.BACK_LEFT}
		"ally_front":
			return {"side": actor_side, "slot": Board.Slot.FRONT_LEFT}
		"adjacent_needy":
			return {"side": actor_side, "slot": _adjacent_prefer_front(actor_slot)}
		_:
			## 未知令牌：保守落在出手者自己，避免斩击扫到奇怪地方
			return {}


static func _same_column_front_slot(actor_slot: int) -> int:
	match actor_slot:
		Board.Slot.FRONT_LEFT, Board.Slot.BACK_LEFT:
			return Board.Slot.FRONT_LEFT
		Board.Slot.FRONT_RIGHT, Board.Slot.BACK_RIGHT:
			return Board.Slot.FRONT_RIGHT
		_:
			return Board.Slot.FRONT_LEFT


static func _adjacent_prefer_front(actor_slot: int) -> int:
	match actor_slot:
		Board.Slot.FRONT_LEFT:
			return Board.Slot.FRONT_RIGHT
		Board.Slot.FRONT_RIGHT:
			return Board.Slot.FRONT_LEFT
		Board.Slot.BACK_LEFT:
			return Board.Slot.FRONT_LEFT
		Board.Slot.BACK_RIGHT:
			return Board.Slot.FRONT_RIGHT
		_:
			return Board.Slot.FRONT_LEFT


static func _other_side(side: int) -> int:
	return 1 if side == 0 else 0
