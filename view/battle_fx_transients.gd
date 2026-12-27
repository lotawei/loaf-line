class_name BattleFxTransients
extends RefCounted

## BattleFx 的一次性特效与血条反馈时钟块（全 static，host 为 BattleFx 实例动态读写
## slot_anims/rigs/motions/squash_left/flash_left/flash_kind/spark_left/hit_flash_left/
## hp_states/decal_ids/pose_tag 并调 host.play；不反向引用 BattleFx 以免 class_name 循环）。

## 旧像素逐帧动画一帧的秒数：挤压/高亮按帧数折算秒数时用。
const FRAME_SEC := 0.125
## 命中压扁的宽高：旧像素逐帧的挤压值，扁平矢量攻击/受击走 UnitMotion 时读 flat_motion.json 里同一组数
const SQUASH_SCALE := Vector2(1.12, 0.82)


static func flush_transients(host) -> void:
	## 战斗结束时把一次性特效（闪白/星花/挤压/血条残影/数字跳动）收掉，但保留动画状态机，
	## 否则倒地的单位会被 clear() 打回 idle，看着像还活着。
	host.flash_left.clear()
	host.flash_kind.clear()
	host.spark_left.clear()
	host.hit_flash_left.clear()
	host.squash_left.clear()
	host.hp_states.clear()


static func advance(host, delta: float, speed: float) -> bool:
	var stepped := false
	var dt := delta * speed
	for key in host.slot_anims.keys():
		var player: UnitAnimPlayer = host.slot_anims[key]
		var before := player.frame_index
		var before_state := String(player.state)
		player.advance(dt)
		if player.frame_index != before or String(player.state) != before_state:
			stepped = true
	for key in host.rigs.keys():
		var rig: UnitRig = host.rigs[key]
		if rig != null and is_instance_valid(rig):
			rig.advance(dt * 1000.0)
	var squash_changed := _tick_squash(host, dt)
	var flash_changed := _tick_flash(host, dt)
	var spark_changed := _tick_spark(host, dt)
	var hit_changed := _tick_hit_flash(host, dt)
	var hp_changed := _tick_hp(host, dt)
	return stepped or squash_changed or flash_changed or spark_changed or hit_changed or hp_changed


## 命中通道的单一负责人：配方特效（impact_burst 等）声明了白闪/抖动后，
## 这里的旧命中染色与旧命中闪白一律不再叠——否则同一次命中会双闪双抖。
## 技能高亮、状态高亮不走这条判定，行为不变。
static func push_flash(host, key: String, sec: float, kind: String = "skill") -> void:
	if kind == "hit" and VfxLibrary.hit_feedback_owner() != "":
		return
	host.flash_left[key] = maxf(float(host.flash_left.get(key, 0.0)), sec)
	host.flash_kind[key] = kind


static func push_spark(host, key: String, sec: float) -> void:
	host.spark_left[key] = maxf(float(host.spark_left.get(key, 0.0)), sec)


static func push_hit_flash(host, key: String, sec: float) -> void:
	if VfxLibrary.hit_feedback_owner() != "":
		return
	host.hit_flash_left[key] = maxf(float(host.hit_flash_left.get(key, 0.0)), sec)


static func _tick_hit_flash(host, dt: float) -> bool:
	if host.hit_flash_left.is_empty():
		return false
	var changed := false
	for key in host.hit_flash_left.keys():
		var left := float(host.hit_flash_left[key]) - dt
		if left <= 0.0:
			host.hit_flash_left.erase(key)
			changed = true
		else:
			host.hit_flash_left[key] = left
	return changed


static func _tick_hp(host, dt: float) -> bool:
	## 血条反馈时钟：延迟不掉（lag_age 走完 delay 才追）、闪白与数字跳动按各自时长线性归零。
	if host.hp_states.is_empty():
		return false
	var changed := false
	for key in host.hp_states.keys():
		var st: Dictionary = host.hp_states[key]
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


static func _tick_spark(host, dt: float) -> bool:
	if host.spark_left.is_empty():
		return false
	var changed := false
	for key in host.spark_left.keys():
		var left := float(host.spark_left[key]) - dt
		if left <= 0.0:
			host.spark_left.erase(key)
			changed = true
		else:
			host.spark_left[key] = left
	return changed


static func _tick_flash(host, dt: float) -> bool:
	if host.flash_left.is_empty():
		return false
	var changed := false
	for key in host.flash_left.keys():
		var left := float(host.flash_left[key]) - dt
		if left <= 0.0:
			host.flash_left.erase(key)
			changed = true
		else:
			host.flash_left[key] = left
	return changed


static func push_squash(host, key: String, frames: int) -> void:
	var sec := float(frames) * FRAME_SEC
	host.squash_left[key] = maxf(float(host.squash_left.get(key, 0.0)), sec)


static func push_decal(host, key: String, decal_id: String) -> void:
	var tid := decal_id.strip_edges()
	if tid == "":
		return
	host.decal_ids[key] = tid


static func decal_id_of(host, key: String) -> String:
	return str(host.decal_ids.get(key, ""))


static func push_pose(host, key: String, pose: String) -> void:
	if pose == "":
		return
	host.pose_tag[key] = pose
	if pose == "faint":
		var parts := key.split(":")
		if parts.size() == 2:
			host.play(int(parts[0]), int(parts[1]), &"faint")


static func _tick_squash(host, dt: float) -> bool:
	if host.squash_left.is_empty():
		return false
	var changed := false
	var keys: Array = host.squash_left.keys()
	for key in keys:
		var left := float(host.squash_left[key]) - dt
		if left <= 0.0:
			host.squash_left.erase(key)
			changed = true
		else:
			host.squash_left[key] = left
	return changed


static func texture_for(host, key: String, fallback: Texture2D) -> Texture2D:
	if host.slot_anims.has(key):
		var player: UnitAnimPlayer = host.slot_anims[key]
		var tex := player.texture()
		if tex != null:
			return tex
	return fallback


static func apply_sprite_fx(host, sprite: TextureRect, key: String) -> void:
	var rig := UnitRig.of(sprite)
	if rig != null:
		## 分件 rig：受击/姿势走 rig 自己，绝不直接写 Sprite 的 scale/rotation
		if host.squash_left.has(key) and float(host.squash_left[key]) > 0.0:
			rig.play(UnitRig.STATE_HIT)
		rig.set_pose(str(host.pose_tag.get(key, "")))
		return
	var motion := UnitMotion.of(sprite)
	if motion != null:
		## 扁平矢量：挤压/姿态交给代码动效（每帧都会重画，直接写 scale/rotation 会把动效拍回原形）
		if host.squash_left.has(key) and float(host.squash_left[key]) > 0.0:
			motion.play(UnitMotion.STATE_HIT)
		motion.set_pose(str(host.pose_tag.get(key, "")))
		return
	if host.squash_left.has(key) and float(host.squash_left[key]) > 0.0:
		sprite.scale = SQUASH_SCALE
	else:
		sprite.scale = Vector2.ONE
	var pose := str(host.pose_tag.get(key, ""))
	if pose == "belly_up":
		sprite.rotation_degrees = 90.0
	else:
		sprite.rotation_degrees = 0.0
