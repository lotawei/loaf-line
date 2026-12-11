class_name VfxTargeting
extends RefCounted

## 表现层技能落点：只读技能数据里的 target 描述 + 出手者 side/slot，推出屏幕定位用的格。
## 不调用 sim 私有选敌逻辑，也不改战斗规则；偏好顺序与模拟层公开的选敌顺序对齐，
## 并按画面上哪些格子还有卡片，沿偏好顺序落到第一个有人的格子，避免特效打在空位上。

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
## occupied_of: (side, slot) -> bool，画面上该格是否还有棋子卡片；无效时退回首选格。
static func presentation_target(
	actor_side: int,
	actor_slot: int,
	skill_def: Dictionary,
	occupied_of: Callable = Callable(),
) -> Dictionary:
	var token := primary_target_token(skill_def)
	if token == "":
		return {}
	return resolve_token(actor_side, actor_slot, token, occupied_of)


static func resolve_token(
	actor_side: int, actor_slot: int, token: String, occupied_of: Callable = Callable()
) -> Dictionary:
	var candidates := preference_order(actor_side, actor_slot, token)
	if candidates.is_empty():
		## 未知令牌：保守落在出手者自己，避免斩击扫到奇怪地方
		return {}
	if occupied_of.is_valid():
		for cell in candidates:
			var side := int(cell[0])
			var slot := int(cell[1])
			if bool(occupied_of.call(side, slot)):
				return {"side": side, "slot": slot}
	## 没有占用信息，或偏好顺序里全都空：维持首选格
	var first: Array = candidates[0]
	return {"side": int(first[0]), "slot": int(first[1])}


## 令牌 → 按偏好排列的 [side, slot] 列表，首项即旧的固定首选格。
static func preference_order(actor_side: int, actor_slot: int, token: String) -> Array:
	var enemy := _other_side(actor_side)
	var out: Array = []
	match token:
		"enemy_front", "attack_target":
			## 敌前左、前右；都空再按出手顺序（前左→前右→后左→后中→后右）
			for slot in _turn_order():
				out.append([enemy, slot])
		"enemy_front_same_column":
			for slot in _same_column_front_order(actor_slot):
				out.append([enemy, slot])
			for slot in _back_order():
				out.append([enemy, slot])
		"enemy_back":
			for slot in _back_order():
				out.append([enemy, slot])
			for slot in _front_order():
				out.append([enemy, slot])
		"ally_front":
			for slot in _turn_order():
				out.append([actor_side, slot])
		"adjacent_needy":
			for slot in _adjacent_order(actor_slot):
				out.append([actor_side, slot])
		_:
			pass
	return out


## 画面占用：空位卡片仍然存在，但空位的立绘贴图会被清空（EmptySlotMark.paint_empty）。
## 所以以格子卡片的立绘贴图是否还在为准：倒下、装死的棋子立绘仍画在格子上，算占用。
## 核实过：空格记号（EmptySlotMark）在部分有棋子的我方格子上仍是显示状态，不能单独用来判空。
## 没有立绘节点的面板（非棋盘卡片）退回看空格记号；再看不出就当作占用，不误跳。
static func panel_occupied(panel: Variant) -> bool:
	if panel == null or not is_instance_valid(panel):
		return false
	var control := panel as Control
	if control == null:
		return false
	var sprite := control.get_node_or_null("VBoxContainer/Sprite") as TextureRect
	if sprite != null:
		return sprite.texture != null
	var mark := EmptySlotMark.of(control)
	if mark != null:
		return not mark.visible
	return true


static func _turn_order() -> Array[int]:
	var order: Array[int] = [
		Board.Slot.FRONT_LEFT,
		Board.Slot.FRONT_RIGHT,
		Board.Slot.BACK_LEFT,
		Board.Slot.BACK_MIDDLE,
		Board.Slot.BACK_RIGHT,
	]
	return order


static func _front_order() -> Array[int]:
	var order: Array[int] = [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]
	return order


static func _back_order() -> Array[int]:
	var order: Array[int] = [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]
	return order


static func _same_column_front_order(actor_slot: int) -> Array[int]:
	var order: Array[int] = [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]
	if actor_slot == Board.Slot.FRONT_RIGHT or actor_slot == Board.Slot.BACK_RIGHT:
		order = [Board.Slot.FRONT_RIGHT, Board.Slot.FRONT_LEFT]
	return order


static func _adjacent_order(actor_slot: int) -> Array[int]:
	## 与模拟层相邻格顺序一致：先同排，再前后
	var order: Array[int] = []
	match actor_slot:
		Board.Slot.FRONT_LEFT:
			order = [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.FRONT_RIGHT:
			order = [Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_LEFT:
			order = [Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_MIDDLE:
			order = [
				Board.Slot.BACK_LEFT,
				Board.Slot.BACK_RIGHT,
				Board.Slot.FRONT_LEFT,
				Board.Slot.FRONT_RIGHT,
			]
		Board.Slot.BACK_RIGHT:
			order = [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE]
		_:
			order = [Board.Slot.FRONT_LEFT]
	return order


static func _other_side(side: int) -> int:
	return 1 if side == 0 else 0
