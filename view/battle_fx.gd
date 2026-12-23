class_name BattleFx
extends RefCounted

## 战场表现辅助：槽位动画、挤压、贴花、姿势。不改 sim。

const FRAME_SEC := 0.125
## 命中压扁的宽高：旧像素逐帧的挤压值，扁平矢量攻击/受击走 UnitMotion 时读 flat_motion.json 里同一组数
const SQUASH_SCALE := Vector2(1.12, 0.82)
## 姿态签文案 key（battle.pose.*）：状态下签与卡片气泡共用，未知 pose 原样返回。
## 姿态签文案 key（battle.pose.*）：主干与卡绘制共用，真值在 BattleFxCard。
const POSE_KEYS := BattleFxCard.POSE_KEYS

var slot_anims: Dictionary = {}
## 扁平矢量棋子的五态代码动效：key → UnitMotion（逐帧表缺席时由它接手）
var motions: Dictionary = {}
## 分件签名动作 rig：key → UnitRig（4 只有 data/anim 数据；其余 20 只走 UnitMotion）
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
	## 战斗结束时把一次性特效（闪白/星花/挤压/血条残影/数字跳动）收掉，但保留动画状态机，
	## 否则倒地的单位会被 clear() 打回 idle，看着像还活着。
	flash_left.clear()
	flash_kind.clear()
	spark_left.clear()
	hit_flash_left.clear()
	squash_left.clear()
	hp_states.clear()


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
	## 相位切换统一收尾：清字典只是表面，必须把每张卡片上残留的姿态/位移/透明度/
	## 抖动基准一起写回待机，否则受击链/压扁/冲刺的中途值会跟着卡片进商店或布阵。
	clear()
	for panel in panels:
		if panel is PanelContainer:
			reset_card(panel as PanelContainer)


static func reset_card(panel: PanelContainer) -> void:
	## 把一张棋盘卡收成完全中性的待机态：卡片级（容器抖动/压扁/缩放/旋转/基准 meta）
	## 与立绘级（UnitMotion 状态、scale/rotation/modulate/pivot）两层都归零，再按当前
	## 舞台尺寸重新锚位——战斗相位记下的旧位置绝不许被写回布局。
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
	var stepped := false
	var dt := delta * speed
	for key in slot_anims.keys():
		var player: UnitAnimPlayer = slot_anims[key]
		var before := player.frame_index
		var before_state := String(player.state)
		player.advance(dt)
		if player.frame_index != before or String(player.state) != before_state:
			stepped = true
	for key in rigs.keys():
		var rig: UnitRig = rigs[key]
		if rig != null and is_instance_valid(rig):
			rig.advance(dt * 1000.0)
	var squash_changed := _tick_squash(dt)
	var flash_changed := _tick_flash(dt)
	var spark_changed := _tick_spark(dt)
	var hit_changed := _tick_hit_flash(dt)
	var hp_changed := _tick_hp(dt)
	return stepped or squash_changed or flash_changed or spark_changed or hit_changed or hp_changed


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


## 命中通道的单一负责人：配方特效（impact_burst 等）声明了白闪/抖动后，
## 这里的旧命中染色与旧命中闪白一律不再叠——否则同一次命中会双闪双抖。
## 技能高亮、状态高亮不走这条判定，行为不变。
func push_flash(key: String, sec: float, kind: String = "skill") -> void:
	if kind == "hit" and VfxLibrary.hit_feedback_owner() != "":
		return
	flash_left[key] = maxf(float(flash_left.get(key, 0.0)), sec)
	flash_kind[key] = kind


func push_spark(key: String, sec: float) -> void:
	spark_left[key] = maxf(float(spark_left.get(key, 0.0)), sec)


func push_hit_flash(key: String, sec: float) -> void:
	if VfxLibrary.hit_feedback_owner() != "":
		return
	hit_flash_left[key] = maxf(float(hit_flash_left.get(key, 0.0)), sec)


func _tick_hit_flash(dt: float) -> bool:
	if hit_flash_left.is_empty():
		return false
	var changed := false
	for key in hit_flash_left.keys():
		var left := float(hit_flash_left[key]) - dt
		if left <= 0.0:
			hit_flash_left.erase(key)
			changed = true
		else:
			hit_flash_left[key] = left
	return changed


func _tick_hp(dt: float) -> bool:
	## 血条反馈时钟：延迟不掉（lag_age 走完 delay 才追）、闪白与数字跳动按各自时长线性归零。
	if hp_states.is_empty():
		return false
	var changed := false
	for key in hp_states.keys():
		var st: Dictionary = hp_states[key]
		if bool(st.get("lag_active", false)):
			var age := float(st.get("lag_age", 0.0)) + dt
			st["lag_age"] = age
			var delay := float(st.get("lag_delay", 0.0))
			var catch_up := maxf(float(st.get("lag_catch", 0.001)), 0.001)
			var target := float(st.get("target", 0.0))
			if age <= delay:
				st["trail"] = float(st.get("lag_from", target))
			elif age >= delay + catch_up:
				st["trail"] = target
				st["lag_active"] = false
			else:
				var t := (age - delay) / catch_up
				var eased := 1.0 - pow(1.0 - t, 2.0)
				st["trail"] = lerpf(float(st.get("lag_from", target)), target, eased)
			changed = true
		var flash_left := float(st.get("flash_left", 0.0))
		if flash_left > 0.0:
			st["flash_left"] = maxf(flash_left - dt, 0.0)
			changed = true
		var pop_left := float(st.get("pop_left", 0.0))
		if pop_left > 0.0:
			st["pop_left"] = maxf(pop_left - dt, 0.0)
			changed = true
	return changed


func _tick_spark(dt: float) -> bool:
	if spark_left.is_empty():
		return false
	var changed := false
	for key in spark_left.keys():
		var left := float(spark_left[key]) - dt
		if left <= 0.0:
			spark_left.erase(key)
			changed = true
		else:
			spark_left[key] = left
	return changed


func _tick_flash(dt: float) -> bool:
	if flash_left.is_empty():
		return false
	var changed := false
	for key in flash_left.keys():
		var left := float(flash_left[key]) - dt
		if left <= 0.0:
			flash_left.erase(key)
			changed = true
		else:
			flash_left[key] = left
	return changed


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
	var sec := float(frames) * FRAME_SEC
	squash_left[key] = maxf(float(squash_left.get(key, 0.0)), sec)


func push_decal(key: String, decal_id: String) -> void:
	var tid := decal_id.strip_edges()
	if tid == "":
		return
	decal_ids[key] = tid


func decal_id_of(key: String) -> String:
	return str(decal_ids.get(key, ""))


func push_pose(key: String, pose: String) -> void:
	if pose == "":
		return
	pose_tag[key] = pose
	if pose == "faint":
		var parts := key.split(":")
		if parts.size() == 2:
			play(int(parts[0]), int(parts[1]), &"faint")


func texture_for(key: String, fallback: Texture2D) -> Texture2D:
	if slot_anims.has(key):
		var player: UnitAnimPlayer = slot_anims[key]
		var tex := player.texture()
		if tex != null:
			return tex
	return fallback


func apply_sprite_fx(sprite: TextureRect, key: String) -> void:
	var rig := UnitRig.of(sprite)
	if rig != null:
		## 分件 rig：受击/姿势走 rig 自己，绝不直接写 Sprite 的 scale/rotation
		if squash_left.has(key) and float(squash_left[key]) > 0.0:
			rig.play(UnitRig.STATE_HIT)
		rig.set_pose(str(pose_tag.get(key, "")))
		return
	var motion := UnitMotion.of(sprite)
	if motion != null:
		## 扁平矢量：挤压/姿态交给代码动效（每帧都会重画，直接写 scale/rotation 会把动效拍回原形）
		if squash_left.has(key) and float(squash_left[key]) > 0.0:
			motion.play(UnitMotion.STATE_HIT)
		motion.set_pose(str(pose_tag.get(key, "")))
		return
	if squash_left.has(key) and float(squash_left[key]) > 0.0:
		sprite.scale = SQUASH_SCALE
	else:
		sprite.scale = Vector2.ONE
	var pose := str(pose_tag.get(key, ""))
	if pose == "belly_up":
		sprite.rotation_degrees = 90.0
	else:
		sprite.rotation_degrees = 0.0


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
	if squash_left.is_empty():
		return false
	var changed := false
	var keys: Array = squash_left.keys()
	for key in keys:
		var left := float(squash_left[key]) - dt
		if left <= 0.0:
			squash_left.erase(key)
			changed = true
		else:
			squash_left[key] = left
	return changed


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
