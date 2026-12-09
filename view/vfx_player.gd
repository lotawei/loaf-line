class_name VfxPlayer
extends Node2D

## 特效播放层：把事件里的 side/slot 交给外部坐标解析器换成屏幕坐标，再按 vfx_id 造节点。
## 只做表现：不知道伤害与胜负，也不 hook 任何 sim 状态；节点自己播完 queue_free()。

## 叠太多层会互相糊住，超过这个数就先把最老的收掉
const MAX_LIVE := 24

## (side: int, slot: int) -> Control（战场卡片面板）。取不到坐标就退回 ZERO，不崩。
var panel_provider: Callable = Callable()


func _ready() -> void:
	## 压在卡片之上、暂停/结算层之下
	z_index = 90
	z_as_relative = false


## 最底层接口：给定特效 id 与起止点（全局坐标），放一次就走。
func play(vfx_id: String, from_global: Vector2, to_global: Vector2) -> VfxEffect:
	while get_child_count() >= MAX_LIVE:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var origin := global_position
	var effect := VfxLibrary.make(vfx_id, from_global - origin, to_global - origin)
	add_child(effect)
	return effect


## 事件入口：技能从 data/skills 的 vfx 字段取 id，其余按事件类型兜底。
func play_event(event_type: String, ev: Dictionary, catalog: UnitCatalog = null) -> VfxEffect:
	var wanted := ""
	if event_type == "skill" and catalog != null:
		wanted = VfxLibrary.vfx_for_skill(catalog.get_skill(str(ev.get("skill_id", ""))))
	var vfx_id := VfxLibrary.resolve_for_event(event_type, wanted)
	var pts := endpoints(ev, _pos_of)
	return play(vfx_id, pts[0], pts[1])


## 纯函数：事件 → 两个屏幕坐标点。有 target_side 就打出「出手→受击」，否则原地一次。
static func endpoints(ev: Dictionary, pos_of: Callable) -> Array[Vector2]:
	var actor := _point_of(ev, "side", "slot", pos_of)
	if ev.has("target_side"):
		return [actor, _point_of(ev, "target_side", "target_slot", pos_of)]
	return [actor, actor]


static func _point_of(
	ev: Dictionary, side_key: String, slot_key: String, pos_of: Callable
) -> Vector2:
	if not pos_of.is_valid() or not ev.has(side_key):
		return Vector2.ZERO
	var found: Variant = pos_of.call(int(ev.get(side_key, 0)), int(ev.get(slot_key, 0)))
	if found is Vector2:
		return found
	return Vector2.ZERO


## 卡片的视觉中心：优先取精灵，没有精灵就取面板中心。
static func center_of(node: Variant) -> Vector2:
	if node == null or not is_instance_valid(node):
		return Vector2.ZERO
	var panel := node as Control
	if panel == null:
		return Vector2.ZERO
	var sprite := panel.get_node_or_null("VBoxContainer/Sprite") as Control
	if sprite != null:
		return sprite.global_position + sprite.size * 0.5
	return panel.global_position + panel.size * 0.5


func _pos_of(side: int, slot: int) -> Vector2:
	if not panel_provider.is_valid():
		return Vector2.ZERO
	var panel: Variant = panel_provider.call(side, slot)
	return center_of(panel)
