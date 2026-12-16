class_name VfxPlayer
extends Node2D

## 特效播放层：把事件里的 side/slot 交给外部坐标解析器换成屏幕坐标，再按 vfx_id 造节点。
## 只做表现：不知道伤害与胜负，也不 hook 任何 sim 状态；节点自己播完 queue_free()。

## 叠太多层会互相糊住，超过这个数就先把最老的收掉
const MAX_LIVE := 24
## 卡片中心与落点差这么多像素以上就当没对上卡片（只做回弹用，找不到就不回弹）
const TARGET_SNAP_PX := 24.0
## 「取不到点」的哨兵：Vector2.ZERO 本身是合法坐标，不能拿它当失败
const INVALID_POINT := Vector2.INF

## (side: int, slot: int) -> Control（战场卡片面板）。取不到坐标就退回 ZERO，不崩。
var panel_provider: Callable = Callable()

var _shake_px := 0.0
var _shake_ms := 0.0
var _shake_age_ms := 0.0


func _ready() -> void:
	## 压在卡片之上、暂停/结算层之下
	z_index = 90
	z_as_relative = false


func _process(_delta: float) -> void:
	## 顿帧看门狗：恢复计时器万一没跑到，也不会把游戏留在 0.05 倍速
	VfxImpact.tick()


func _exit_tree() -> void:
	VfxImpact.release()


## 最底层接口：给定特效 id 与起止点（全局坐标），放一次就走。
## target 是受击方卡片（可空）：光圈圆心取它、配方带 impact 时也用它做回弹。
## 受击卡取不到（已被打飞 / 卡片没了）就退回 to_global，绝不用出手者画光圈。
## star 是出手者星级（0 = 不知道）：只改强度档，不改打谁。
func play(
	vfx_id: String, from_global: Vector2, to_global: Vector2, target: Control = null, star: int = 0
) -> VfxEffect:
	while get_child_count() >= MAX_LIVE:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var origin := global_position
	var hit_global := to_global
	if target != null and is_instance_valid(target):
		var center := center_of(target)
		if center != Vector2.ZERO:
			hit_global = center
	var effect := VfxLibrary.make(
		vfx_id, from_global - origin, to_global - origin, hit_global - origin, star
	)
	effect.impact_target = target
	effect.impact_fired.connect(_on_impact)
	add_child(effect)
	return effect


## 相位切走：把所有还在飞的特效连同它们的受击链立刻收掉并释放目标卡属性。
func clear_live() -> void:
	for child in get_children().duplicate():
		if child is VfxEffect:
			var effect := child as VfxEffect
			effect.cancel()
			remove_child(effect)
			effect.queue_free()


## 事件入口：技能从 data/skills 的 vfx 字段取 id；装死事件经棋子 skill_id 取同一字段。
## star 由调用方（战场回放）按出手者的棋子星级给：同一套配方按 1★/2★/3★ 演成三档强度。
func play_event(
	event_type: String, ev: Dictionary, catalog: UnitCatalog = null, star: int = 0
) -> VfxEffect:
	var wanted := ""
	var skill_def := {}
	if catalog != null:
		if event_type == "skill":
			skill_def = catalog.get_skill(str(ev.get("skill_id", "")))
			wanted = VfxLibrary.vfx_for_skill(skill_def)
			var override_id := SkillVfxTells.override_vfx(str(ev.get("skill_id", "")), star)
			if override_id != "":
				wanted = override_id
		elif event_type == "play_dead":
			var unit_def := catalog.get_unit(str(ev.get("unit_id", "")))
			skill_def = catalog.get_skill(str(unit_def.get("skill_id", "")))
			wanted = VfxLibrary.vfx_for_skill(skill_def)
	var vfx_id := VfxLibrary.resolve_for_event(event_type, wanted)
	var pts := endpoints(ev, _pos_of, skill_def, _occupied_of)
	return play(vfx_id, pts[0], pts[1], _victim_panel(ev, pts[1]), star)


## 受击方卡片：先按事件里的 target_side / target_slot 精确定位（只看画面上真实存在的卡片），
## 定位不到（没有该字段 / 该格空了）再按落点就近找一张；都没有就返回 null，光圈退回 to_global。
func _victim_panel(ev: Dictionary, point: Vector2) -> Control:
	if ev.has("target_side") and ev.has("target_slot") and panel_provider.is_valid():
		var side := int(ev.get("target_side", -1))
		var slot := int(ev.get("target_slot", -1))
		if valid_cell(side, slot):
			var panel: Variant = panel_provider.call(side, slot)
			if panel != null and is_instance_valid(panel):
				return panel as Control
	return _panel_near(point)


## 冲击链的表现侧：屏震交给本节点统一驱动（衰减曲线在 VfxImpact 里），
## 顿帧与回弹由特效层自己在 at_ms 触发。
func _on_impact(impact: Dictionary) -> void:
	request_shake(float(impact.get("shake_px", 0.0)), float(impact.get("shake_ms", 0)) / 1000.0)


func request_shake(amplitude_px: float, duration_sec: float) -> void:
	if amplitude_px <= 0.0 or duration_sec <= 0.0:
		return
	## 正在震的时候再来一下：从当前剩余幅度接着来，别突然加倍
	var remaining := 1.0 - shake_progress()
	_shake_px = maxf(_shake_px * remaining, amplitude_px)
	_shake_ms = maxf(duration_sec * 1000.0, 1.0)
	_shake_age_ms = 0.0


func shake_progress() -> float:
	if _shake_ms <= 0.0:
		return 1.0
	return clampf(_shake_age_ms / _shake_ms, 0.0, 1.0)


## 每帧由 run_demo 调一次。
## 屏震走视口画布位移，而不是去改棋盘 position：棋盘在容器里，容器每帧会把它摆回去，
## 硬写 position 要么被覆盖、要么收尾时把棋盘扔到 (0,0)。
func tick_shake(delta: float) -> void:
	if _shake_ms <= 0.0:
		return
	_shake_age_ms = minf(_shake_age_ms + delta * 1000.0, _shake_ms)
	var offset := VfxImpact.shake_offset(shake_progress(), _shake_px)
	_apply_shake(offset)
	if _shake_age_ms >= _shake_ms:
		stop_shake()


## 收尾必须归位：这里只把画布位移写回 0，不碰任何容器的布局。
func stop_shake() -> void:
	_shake_px = 0.0
	_shake_ms = 0.0
	_shake_age_ms = 0.0
	_apply_shake(Vector2.ZERO)


func _apply_shake(offset: Vector2) -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	viewport.canvas_transform.origin = offset


## 纯函数：事件 → 两个屏幕坐标点。
## 有 target_side 就打出「出手→受击」；技能无该字段时用技能 effects.target 推表现落点，
## 并按 occupied_of 沿偏好顺序避开画面上的空位；否则原地。
static func endpoints(
	ev: Dictionary,
	pos_of: Callable,
	skill_def: Dictionary = {},
	occupied_of: Callable = Callable(),
) -> Array[Vector2]:
	var actor := _point_of(ev, "side", "slot", pos_of)
	if actor == INVALID_POINT:
		actor = Vector2.ZERO
	if ev.has("target_side"):
		var target := _point_of(ev, "target_side", "target_slot", pos_of)
		## sim 用 -1 表示「没有受击者」：这时不许按 -1 去取卡（会取到随便一张己方卡），
		## 原地方一回，光圈退回出手者自己的落点。
		if target != INVALID_POINT:
			return [actor, target]
		return [actor, actor]
	if not skill_def.is_empty():
		var hint := VfxTargeting.presentation_target(
			int(ev.get("side", 0)), int(ev.get("slot", 0)), skill_def, occupied_of
		)
		if not hint.is_empty() and pos_of.is_valid():
			var landed: Variant = pos_of.call(int(hint.get("side", 0)), int(hint.get("slot", 0)))
			if landed is Vector2:
				return [actor, landed]
	return [actor, actor]


## 棋盘上的合法格子；sim 的 -1（没有目标）与越界值都不算。
static func valid_cell(side: int, slot: int) -> bool:
	if side != Battle.Side.ENEMY and side != Battle.Side.PLAYER:
		return false
	return slot >= 0 and slot < Board.SLOT_COUNT


static func _point_of(
	ev: Dictionary, side_key: String, slot_key: String, pos_of: Callable
) -> Vector2:
	if not pos_of.is_valid() or not ev.has(side_key):
		return Vector2.ZERO
	var side := int(ev.get(side_key, -1))
	var slot := int(ev.get(slot_key, -1))
	if not valid_cell(side, slot):
		return INVALID_POINT
	var found: Variant = pos_of.call(side, slot)
	if found is Vector2:
		return found
	return INVALID_POINT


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


## 特效层自己判断画面占用：复用已有 panel_provider 取卡片，看卡片立绘是否还在。
## 不需要 run_demo 额外接入。
func _occupied_of(side: int, slot: int) -> bool:
	if not panel_provider.is_valid():
		return false
	return VfxTargeting.panel_occupied(panel_provider.call(side, slot))


func _pos_of(side: int, slot: int) -> Vector2:
	if not panel_provider.is_valid():
		return Vector2.ZERO
	var panel: Variant = panel_provider.call(side, slot)
	return center_of(panel)


## 落点最近的卡片：命中方回弹要作用在真实卡片上。取不到就 null（不回弹，不报错）。
func _panel_near(point: Vector2) -> Control:
	if not panel_provider.is_valid():
		return null
	var best: Control = null
	var best_gap := TARGET_SNAP_PX
	for side in [Battle.Side.ENEMY, Battle.Side.PLAYER]:
		for slot in Board.SLOT_COUNT:
			var panel: Variant = panel_provider.call(int(side), slot)
			if panel == null or not is_instance_valid(panel):
				continue
			var gap := center_of(panel).distance_to(point)
			if gap <= best_gap:
				best_gap = gap
				best = panel
	return best
