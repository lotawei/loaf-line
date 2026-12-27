class_name BattleFx
extends RefCounted

## 战场表现辅助：槽位动画/挤压/贴花/姿势（不改 sim）；一次性特效与血条反馈时钟块在 BattleFxTransients。

const FRAME_SEC := BattleFxTransients.FRAME_SEC
## 命中压扁的宽高：旧像素逐帧的挤压值，扁平矢量攻击/受击走 UnitMotion 时读 flat_motion.json 里同一组数
const SQUASH_SCALE := BattleFxTransients.SQUASH_SCALE
const POSE_KEYS := BattleFxCard.POSE_KEYS

var slot_anims: Dictionary = {}
## 五态代码动效（key → UnitMotion，逐帧表缺席时由它接手）与分件签名动作 rig（key → UnitRig，4 只有 data/anim）
var motions: Dictionary = {}
var rigs: Dictionary = {}
var squash_left: Dictionary = {}
var flash_left: Dictionary = {}
var flash_kind: Dictionary = {}
var spark_left: Dictionary = {}
var hit_flash_left: Dictionary = {}
var decal_ids: Dictionary = {}
var pose_tag: Dictionary = {}
## 血条伤害反馈状态：key → {unit_id, max_hp, hp, trail, target, lag_*, flash_*, pop_*}
var hp_states: Dictionary = {}


func flush_transients() -> void:
	BattleFxTransients.flush_transients(self)


func clear() -> void:
	slot_anims.clear()
	motions.clear()
	rigs.clear()
	squash_left.clear()
	flash_left.clear()
	flash_kind.clear()
	spark_left.clear()
	hit_flash_left.clear()
	decal_ids.clear()
	pose_tag.clear()
	hp_states.clear()


func clear_all_cards(panels: Array) -> void:
	## 相位切换统一收尾：清字典只是表面，还要把每张卡片残留的姿态/位移/透明度/抖动基准写回待机（中途值不能带进商店/布阵）。
	clear()
	for panel in panels:
		if panel is PanelContainer:
			reset_card(panel as PanelContainer)


static func reset_card(panel: PanelContainer) -> void:
	## 把一张棋盘卡收成中性待机态：卡片级（抖动/压扁/缩放/旋转/基准 meta）与立绘级（UnitMotion/scale/rotation/modulate/pivot）都归零，再按当前舞台尺寸重新锚位。
	if panel == null or not is_instance_valid(panel):
		return
	if panel.has_meta(VfxHitFeedback.BASE_META):
		panel.remove_meta(VfxHitFeedback.BASE_META)
	panel.rotation = 0.0
	panel.scale = Vector2.ONE
	panel.pivot_offset = Vector2.ZERO
	panel.modulate = Color(1, 1, 1, 1)
	if UnitCard.is_arena(panel):
		## 棋盘卡待机不裁切（立绘框头顶探出热区）；任何战斗路径留下的裁切都在这里收掉
		panel.clip_contents = false
	var sprite := panel.get_node_or_null("VBoxContainer/Sprite") as TextureRect
	if sprite != null:
		reset_sprite(sprite)
	if UnitCard.is_arena(panel):
		var side := str(panel.get_meta("arena_side", ""))
		var slot := int(panel.get_meta("board_slot", 0))
		var stage_size: Vector2 = panel.get_meta("stage_size", ArenaLayout.stage_rect(false).size)
		if side != "":
			ArenaBoard.place_hotspot(panel, side, slot, stage_size)


func bind_battle(battle: Battle) -> void:
	slot_anims.clear()
	motions.clear()
	rigs.clear()
	if battle == null:
		return
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = battle.get_combatant(side, slot)
			if unit == null:
				continue
			if UnitArtFlat.has_art(unit.unit_id):
				## 扁平矢量：五态改代码动效（UnitMotion），不建逐帧播放器；贴图由 texture_for 回退到 512 合成图
				continue
			var player := UnitAnimPlayer.load_for(unit.unit_id)
			if player != null:
				slot_anims["%d:%d" % [side, slot]] = player


func advance(delta: float, speed: float) -> bool:
	return BattleFxTransients.advance(self, delta, speed)


func play(side: int, slot: int, anim_state: StringName) -> void:
	var key := "%d:%d" % [side, slot]
	if slot_anims.has(key):
		var player: UnitAnimPlayer = slot_anims[key]
		player.play(anim_state)
	var rig: UnitRig = rigs.get(key, null)
	if rig != null and is_instance_valid(rig):
		rig.play(anim_state)
		return
	var motion: UnitMotion = motions.get(key, null)
	if motion != null:
		motion.play(anim_state)


func play_skill(side: int, slot: int) -> void:
	## 技能是「此刻发生」的事件：无条件起播，不被上一拍的攻击动作吞掉
	var key := "%d:%d" % [side, slot]
	if slot_anims.has(key):
		(slot_anims[key] as UnitAnimPlayer).play(&"skill", true)
	var rig: UnitRig = rigs.get(key, null)
	if rig != null and is_instance_valid(rig):
		rig.play(&"skill", true)
		return
	var motion: UnitMotion = motions.get(key, null)
	if motion != null:
		motion.play(UnitMotion.STATE_SKILL, true)


func push_flash(key: String, sec: float, kind: String = "skill") -> void:
	BattleFxTransients.push_flash(self, key, sec, kind)


func push_spark(key: String, sec: float) -> void:
	BattleFxTransients.push_spark(self, key, sec)


func push_hit_flash(key: String, sec: float) -> void:
	BattleFxTransients.push_hit_flash(self, key, sec)


func _tick_hit_flash(dt: float) -> bool:
	return BattleFxTransients._tick_hit_flash(self, dt)


func _tick_hp(dt: float) -> bool:
	return BattleFxTransients._tick_hp(self, dt)


func _tick_spark(dt: float) -> bool:
	return BattleFxTransients._tick_spark(self, dt)


func _tick_flash(dt: float) -> bool:
	return BattleFxTransients._tick_flash(self, dt)


func cancel(side: int, slot: int) -> void:
	var key := "%d:%d" % [side, slot]
	if slot_anims.has(key):
		var player: UnitAnimPlayer = slot_anims[key]
		player.cancel_to_idle()
	var rig: UnitRig = rigs.get(key, null)
	if rig != null and is_instance_valid(rig):
		rig.play(&"idle", true)
		return
	var motion: UnitMotion = motions.get(key, null)
	if motion != null:
		motion.play(UnitMotion.STATE_IDLE, true)


func push_squash(key: String, frames: int) -> void:
	BattleFxTransients.push_squash(self, key, frames)


func push_decal(key: String, decal_id: String) -> void:
	BattleFxTransients.push_decal(self, key, decal_id)


func decal_id_of(key: String) -> String:
	return BattleFxTransients.decal_id_of(self, key)


func push_pose(key: String, pose: String) -> void:
	BattleFxTransients.push_pose(self, key, pose)


func texture_for(key: String, fallback: Texture2D) -> Texture2D:
	return BattleFxTransients.texture_for(self, key, fallback)


func apply_sprite_fx(sprite: TextureRect, key: String) -> void:
	BattleFxTransients.apply_sprite_fx(self, sprite, key)


## 旧文字占位已退役；保留函数名避免外部残留调用，一律返回空。
static func decal_label(_decal_id: String) -> String:
	return ""


static func pose_label(pose: String) -> String:
	## 姿态签进文案表（battle.pose.*）；未知 pose 原样返回。
	var key := str(POSE_KEYS.get(pose, ""))
	if key == "":
		return pose
	return I18n.t(key)


static func reset_sprite(sprite: TextureRect) -> void:
	## 代码动效一起收（姿态 / 缩放 / 透明度写回原值），否则摊平姿态会残留到回商店之后
	if sprite == null or not is_instance_valid(sprite):
		return
	UnitRig.release(sprite)
	var motion := UnitMotion.of(sprite)
	if motion != null:
		motion.set_suspended(false)
	UnitMotion.release(sprite)
	sprite.scale = Vector2.ONE
	sprite.rotation_degrees = 0.0
	sprite.modulate = Color(1, 1, 1, 1)
	sprite.self_modulate = Color(1, 1, 1, 1)
	sprite.pivot_offset = Vector2.ZERO


func _tick_squash(dt: float) -> bool:
	return BattleFxTransients._tick_squash(self, dt)


func paint_battle_card(
	panel: PanelContainer, unit: Combatant, key: String, opts: Dictionary
) -> void:
	BattleFxCard.paint_battle_card(self, panel, unit, key, opts)


func clear_card_fx(panel: PanelContainer) -> void:
	BattleFxCard.clear_card_fx(self, panel)


func _hp_state_for(key: String, unit: Combatant, cfg: Dictionary) -> Dictionary:
	return BattleFxCard.hp_state_for(self, key, unit, cfg)


func _apply_hp_pop(hp_l: Label, st: Dictionary, cfg: Dictionary, arena: bool) -> void:
	BattleFxCard.apply_hp_pop(hp_l, st, cfg, arena)


static func reset_hp_card(panel: Control) -> void:
	BattleFxCard.reset_hp_card(panel)


static func hide_card_overlays(panel: PanelContainer) -> void:
	BattleFxCard.hide_card_overlays(panel)


static func _apply_decal_node(node: Control, decal_id: String) -> void:
	BattleFxCard.apply_decal_node(node, decal_id)
