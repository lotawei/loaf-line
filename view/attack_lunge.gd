class_name AttackLunge
extends RefCounted

## 攻击冲刺 / 技能前探 / 受击后仰：棋子真的「动一下」，玩家才看得出谁打谁。
## 只做位移表现，不碰任何战斗数值；永远盖不到对面棋子上。

## 风格：普攻冲刺 / 技能前探（更短） / 受击后仰（更短、无蓄力）
const STYLE_ATTACK := "attack"
const STYLE_SKILL := "skill"
const STYLE_RECOIL := "recoil"

## 冲出去的距离 = 双方间距 × 比例，上下限夹住：贴脸别看不出来，隔排也别越界。
## Phase 1.6 位移加大（只动距离、不动时序）：普攻上限 80px、受击后仰 44px，两者加起来 124px 仍小于后排一格
## 161px（arena_layout 后排 u=0.27/0.50/0.73 × 702）——冲得再猛也不许盖住对面棋子。
const DIST_RATIO := 0.54
const DIST_RATIO_SKILL := 0.34
const DIST_RATIO_RECOIL := 0.28
const DIST_MIN := 16.0
const DIST_MAX := 80.0
const DIST_MIN_SKILL := 12.0
const DIST_MAX_SKILL := 56.0
const DIST_MIN_RECOIL := 10.0
const DIST_MAX_RECOIL := 44.0
## 时序（秒，实际时长再除以速度倍率）
const WIND_SEC := 0.09
const DASH_SEC := 0.07
const HOLD_SEC := 0.07
const BACK_SEC := 0.18
const SKILL_WIND_SEC := 0.07
const SKILL_DASH_SEC := 0.09
const SKILL_HOLD_SEC := 0.05
const SKILL_BACK_SEC := 0.14
const RECOIL_OUT_SEC := 0.06
const RECOIL_HOLD_SEC := 0.06
const RECOIL_BACK_SEC := 0.16
## 蓄力时反方向缩回的比例（相对冲出距离）；后仰无蓄力
const WIND_BACK := 0.25
const WIND_BACK_SKILL := 0.18
## 位移量为这个值时视为「无方向」（两点重合），不做归一化，避免除零出 NaN
const EPSILON := 0.0001
## 起止点过近则不做位移（自施法 / 同格）
const MIN_GAP_PX := 8.0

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


static func skill_distance(gap: float) -> float:
	return clampf(gap * DIST_RATIO_SKILL, DIST_MIN_SKILL, DIST_MAX_SKILL)


static func recoil_distance(gap: float) -> float:
	return clampf(gap * DIST_RATIO_RECOIL, DIST_MIN_RECOIL, DIST_MAX_RECOIL)


## 纯函数：给起止点，返回单位方向向量；两点重合时返回 ZERO（不产生 NaN）。
static func lunge_dir(from_pos: Vector2, to_pos: Vector2) -> Vector2:
	var delta := to_pos - from_pos
	if delta.length_squared() <= EPSILON:
		return Vector2.ZERO
	return delta.normalized()


func play(sprite: TextureRect, target_global: Vector2, speed: float, key := "") -> void:
	_play_style(sprite, target_global, speed, key, STYLE_ATTACK)


## 技能前探：比普攻短，仍朝目标；自施法（落点过近）直接跳过。
func play_skill(sprite: TextureRect, target_global: Vector2, speed: float, key := "") -> void:
	_play_style(sprite, target_global, speed, key, STYLE_SKILL)


## 受击后仰：沿「攻击者→自己」方向再退一小段，无蓄力。
## 基准取「攻击者→自己」的真实间距：以前固定按 40px 当基准（40×0.12=4.8 → 永远被夹到
## DIST_MIN_RECOIL 8px），后仰形同没动；真实间距下 20% 才会落在 8~34px 的脚本区间里。
func play_recoil(sprite: TextureRect, attacker_global: Vector2, speed: float, key := "") -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	var gap := sprite.global_position.distance_to(attacker_global)
	if gap < MIN_GAP_PX:
		return
	var away := sprite.global_position + lunge_dir(attacker_global, sprite.global_position) * gap
	_play_style(sprite, away, speed, key, STYLE_RECOIL)


func _play_style(
	sprite: TextureRect, target_global: Vector2, speed: float, key: String, style: String
) -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	var id := key if key != "" else str(sprite.get_instance_id())
	## 同一张卡再次出手：先收掉旧 tween 并回到静止位，否则 base 会越叠越偏
	cancel(id)
	var base := sprite.position
	var from := sprite.global_position
	var gap := from.distance_to(target_global)
	if gap < MIN_GAP_PX:
		return
	var dir := lunge_dir(from, target_global)
	if dir == Vector2.ZERO:
		return
	var dist := lunge_distance(gap)
	var wind_back := WIND_BACK
	var wind_sec := WIND_SEC
	var dash_sec := DASH_SEC
	var hold_sec := HOLD_SEC
	var back_sec := BACK_SEC
	match style:
		STYLE_SKILL:
			dist = skill_distance(gap)
			wind_back = WIND_BACK_SKILL
			wind_sec = SKILL_WIND_SEC
			dash_sec = SKILL_DASH_SEC
			hold_sec = SKILL_HOLD_SEC
			back_sec = SKILL_BACK_SEC
		STYLE_RECOIL:
			dist = recoil_distance(gap)
			wind_back = 0.0
			wind_sec = 0.0
			dash_sec = RECOIL_OUT_SEC
			hold_sec = RECOIL_HOLD_SEC
			back_sec = RECOIL_BACK_SEC
		_:
			pass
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
	if wind_sec > 0.0 and wind_back > 0.0:
		tween.tween_method(step, 0.0, -wind_back, wind_sec * rate)
		tween.tween_method(step, -wind_back, 1.0, dash_sec * rate)
	else:
		tween.tween_method(step, 0.0, 1.0, dash_sec * rate)
	tween.tween_interval(hold_sec * rate)
	tween.tween_method(step, 1.0, 0.0, back_sec * rate)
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
