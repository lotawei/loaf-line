class_name AttackLunge
extends RefCounted

## 攻击冲刺：棋子真的「冲过去再弹回来」，玩家才看得出谁打谁。
## 只做位移表现，不碰任何战斗数值：冲 30%（clamp 14~46px），永远盖不到对面棋子上。

## 冲出去的距离 = 双方间距的 30%，上下限夹住：贴脸别看不出来，隔排也别越界。
const DIST_RATIO := 0.30
const DIST_MIN := 14.0
const DIST_MAX := 46.0
## 时序（秒，实际时长再除以速度倍率）
const WIND_SEC := 0.10
const DASH_SEC := 0.10
const HOLD_SEC := 0.06
const BACK_SEC := 0.16
## 蓄力时反方向缩回的比例（相对冲出距离）
const WIND_BACK := 0.25
## 位移量为这个值时视为「无方向」（两点重合），不做归一化，避免除零出 NaN
const EPSILON := 0.0001

var _tweens: Dictionary = {}
var _bases: Dictionary = {}
var _sprites: Dictionary = {}
var _cards: Dictionary = {}
## 冲刺前的卡片裁切状态：冲刺期间放开裁切，收尾时必须还原成「原来是什么」而不是一律 true。
## 棋盘卡（竞技场）待机本就不裁切，立绘框比热区高（头顶探出卡片上沿）——一律写 true 会把脑袋切掉。
var _clip_before: Dictionary = {}


## 纯函数：给间距，返回这次冲刺的位移长度。
static func lunge_distance(gap: float) -> float:
	return clampf(gap * DIST_RATIO, DIST_MIN, DIST_MAX)


## 纯函数：给起止点，返回单位方向向量；两点重合时返回 ZERO（不产生 NaN）。
static func lunge_dir(from_pos: Vector2, to_pos: Vector2) -> Vector2:
	var delta := to_pos - from_pos
	if delta.length_squared() <= EPSILON:
		return Vector2.ZERO
	return delta.normalized()


func play(sprite: TextureRect, target_global: Vector2, speed: float, key := "") -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	var id := key if key != "" else str(sprite.get_instance_id())
	## 同一张卡再次出手：先收掉旧 tween 并回到静止位，否则 base 会越叠越偏
	cancel(id)
	var base := sprite.position
	var from := sprite.global_position
	var dir := lunge_dir(from, target_global)
	var dist := lunge_distance(from.distance_to(target_global))
	var rate := 1.0 / maxf(speed, 0.05)
	_bases[id] = base
	_sprites[id] = sprite
	## 冲刺这几帧要放开卡片裁切，否则冲出去的头会被切掉；先记下原值，收尾时原样还原
	var card := _card_of(sprite)
	if card != null:
		_clip_before[id] = card.clip_contents
		card.clip_contents = false
		_cards[id] = card
	var tween := sprite.create_tween()
	_tweens[id] = tween
	var step := func(v: float) -> void:
		if is_instance_valid(sprite):
			sprite.position = base + dir * dist * v
	## 蓄力（反向缩 25%）→ 冲到位 → 停住（hit 闪光正好落在这一段）→ 回弹归位
	tween.tween_method(step, 0.0, -WIND_BACK, WIND_SEC * rate)
	tween.tween_method(step, -WIND_BACK, 1.0, DASH_SEC * rate)
	tween.tween_interval(HOLD_SEC * rate)
	tween.tween_method(step, 1.0, 0.0, BACK_SEC * rate)
	tween.tween_callback(_settle.bind(id))


## 收掉某张卡的冲刺并把 sprite 精确复位（倒地 / 取消 / 回商店都要调）。
func cancel(key: String) -> void:
	var tween: Tween = _tweens.get(key, null)
	if tween != null and tween.is_valid():
		tween.kill()
	_settle(key)


func cancel_all() -> void:
	for key in _tweens.keys():
		cancel(str(key))


func _settle(key: String) -> void:
	_tweens.erase(key)
	var card: Control = _cards.get(key, null)
	_cards.erase(key)
	if card != null and is_instance_valid(card):
		## 还原成冲刺前的裁切状态：棋盘卡本来就不裁切，写死 true 会把头顶切掉
		card.clip_contents = bool(_clip_before.get(key, false))
	_clip_before.erase(key)
	var sprite: TextureRect = _sprites.get(key, null)
	var base: Variant = _bases.get(key, null)
	_sprites.erase(key)
	_bases.erase(key)
	if sprite == null or not is_instance_valid(sprite) or base == null:
		return
	sprite.position = base


## 精灵往上找一层 PanelContainer：卡片在待机时是裁切的，冲刺期间要放开。
static func _card_of(sprite: Node) -> Control:
	var node := sprite.get_parent()
	while node != null and not (node is PanelContainer):
		node = node.get_parent()
	return node as Control
