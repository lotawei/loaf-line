class_name BattleFx
extends RefCounted

## 战场表现辅助：槽位动画、挤压、贴花、姿势。不改 sim。

const FRAME_SEC := 0.125
## 命中压扁的宽高：旧像素逐帧的挤压值，扁平矢量攻击/受击走 UnitMotion 时读 flat_motion.json 里同一组数
const SQUASH_SCALE := Vector2(1.12, 0.82)
## 姿态签文案 key（battle.pose.*）：状态下签与卡片气泡共用，未知 pose 原样返回。
const POSE_KEYS := {
	"belly_up": "battle.pose.belly_up",
	"hide": "battle.pose.hide",
	"bath": "battle.pose.bath",
	"slipper": "battle.pose.slipper",
	"towel_cover": "battle.pose.towel_cover",
	"yawn": "battle.pose.yawn",
	"share_fish": "battle.pose.share_fish",
	"tail_guard": "battle.pose.tail_guard",
	"sing": "battle.pose.sing",
	"swing_towel": "battle.pose.swing_towel",
}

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
	var idle_tex: Texture2D = opts.get("idle_tex", null)
	var unit_name := str(opts.get("unit_name", ""))
	var highlight: Dictionary = opts.get("highlight", {})
	var status_overlay: Dictionary = opts.get("status_overlay", {})
	var bubble_text: Dictionary = opts.get("bubble_text", {})
	var float_text: Dictionary = opts.get("float_text", {})
	var col_pink: Color = opts.get("col_pink", Color.PINK)
	var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	var star_l: Label = panel.get_node_or_null("VBoxContainer/Star") as Label
	var hp_l: Label = panel.get_node("VBoxContainer/Hp")
	var bar: ProgressBar = panel.get_node("VBoxContainer/Bar")
	var st: Label = panel.get_node("VBoxContainer/Status")
	var decal: Control = panel.find_child("Decal", true, false)
	var bubble: Label = panel.find_child("Bubble", true, false)
	var flo: Label = panel.find_child("Float", true, false)
	sprite.texture = texture_for(key, idle_tex)
	## 扁平矢量合成图平滑缩放（linear + mipmap）；像素兜底图仍是 NEAREST
	UnitArtFlat.sync_filter(sprite)
	## 该格现在是谁：立绘按这只的脚底枢轴（pivot_feet / bbox 底）落位，换卡要重新锚一次
	panel.set_meta("arena_unit_id", unit.unit_id)
	var motion := UnitMotion.of(sprite)
	if motion != null:
		motions[key] = motion
	var rig := UnitCard.bind_rig(sprite, unit.unit_id)
	if rig != null:
		rigs[key] = rig
	else:
		rigs.erase(key)
	apply_sprite_fx(sprite, key)
	## 精灵只在倒地时压暗；有分件 rig 时合成图底图隐藏（素材仍留在 sprite.texture 供回退/测试），
	## 压暗改由 rig 的 RGB tint 承担，各件 alpha 在 rig 内沿链相乘。
	var base_tint := Color(0.55, 0.55, 0.55) if unit.is_fainted() else Color(1, 1, 1, 1)
	if rig != null:
		sprite.self_modulate = Color(base_tint.r, base_tint.g, base_tint.b, 0.0)
		rig.set_tint(base_tint)
	else:
		sprite.self_modulate = base_tint
	var arena := UnitCard.is_arena(panel)
	if arena:
		## 棋盘不显示棋子名：Name 收起，星级写在极小 Star 标签上
		name_l.text = ""
		name_l.visible = false
		if star_l != null:
			star_l.text = "★%d" % clampi(int(opts.get("star", 1)), 1, 3)
			star_l.visible = true
			StarBadge.sync(star_l, int(opts.get("star", 1)))
	else:
		name_l.text = unit_name
		name_l.add_theme_color_override("font_color", UnitCard.name_color(panel, 0.72))
		if star_l != null:
			star_l.text = ""
			star_l.visible = false
	panel.set_meta("battle_key", key)
	## 血条伤害反馈：检测本格 hp 变化（掉血→拖尾+闪白+数字跳动，回血→数字跳动），
	## 全部状态存在 hp_states 里，重画卡片不重建节点、不丢动画进度。
	var hp_cfg := HpBarFx.config()
	var hp_st := _hp_state_for(key, unit, hp_cfg)
	var hp_denom := float(maxi(unit.max_hp, 1))
	var target_ratio := float(unit.hp) / hp_denom
	if unit.is_fainted():
		target_ratio = 0.0
	elif unit.is_play_dead():
		target_ratio = 0.0
		hp_st["lag_active"] = false
	if not bool(hp_st.get("lag_active", false)):
		hp_st["trail"] = target_ratio
	hp_st["target"] = target_ratio
	if unit.is_fainted():
		hp_l.text = I18n.t("battle.hp_bar.fainted")
	elif unit.is_play_dead():
		hp_l.text = I18n.t("battle.hp_bar.play_dead")
	else:
		hp_l.text = "%d/%d" % [unit.hp, unit.max_hp]
	bar.max_value = maxi(unit.max_hp, 1)
	bar.value = target_ratio * float(maxi(unit.max_hp, 1))
	var bar_fx := HpBarFx.of(panel)
	if bar_fx != null:
		var flash_left := float(hp_st.get("flash_left", 0.0))
		var flash_alpha := 0.0
		if flash_left > 0.0:
			var flash_total := maxf(float(hp_st.get("flash_total", 0.001)), 0.001)
			flash_alpha = (
				float(hp_cfg["bar_flash_alpha"]) * clampf(flash_left / flash_total, 0.0, 1.0)
			)
		bar_fx.visible = true
		bar_fx.apply(target_ratio, float(hp_st.get("trail", target_ratio)), flash_alpha)
	_apply_hp_pop(hp_l, hp_st, hp_cfg, arena)
	var marks: PackedStringArray = []
	if status_overlay.has(key):
		for lab in status_overlay[key]:
			marks.append(str(lab))
	if not unit.is_fainted() and highlight.has(key):
		marks.append(str(highlight[key]))
	var pose := str(pose_tag.get(key, ""))
	if pose != "" and pose != "faint" and not unit.is_fainted():
		marks.append(pose_label(pose))
	if unit.is_fainted():
		st.text = I18n.t("battle.hp_bar.fainted")
	elif marks.size() > 2:
		var extra := marks.size() - 2
		var head: PackedStringArray = []
		head.append(marks[0])
		head.append(marks[1])
		head.append("+%d" % extra)
		st.text = " ".join(head)
	else:
		st.text = " ".join(marks)
	_apply_decal_node(decal, str(decal_ids.get(key, "")))
	bubble.text = str(bubble_text.get(key, ""))
	flo.text = str(float_text.get(key, ""))
	## 跳字体量按「伤害占目标最大生命的比例」取（上下限在 data/vfx/float_number.json），
	## 绝不按绝对值线性放大：我方血少挨得重，按绝对值放大会比敌方数字大一圈。
	flo.add_theme_font_size_override(
		"font_size", FloatNumberStyle.font_size_for_text(flo.text, unit.max_hp)
	)
	if flo.text.begins_with("+"):
		flo.add_theme_color_override("font_color", Color("7DAF5A"))
	elif flo.text != "":
		flo.add_theme_color_override("font_color", col_pink)
	name_l.visible = not arena
	hp_l.visible = true
	bar.visible = true
	st.visible = st.text != ""
	bubble.visible = bubble.text != ""
	flo.visible = flo.text != ""
	var spark: TextureRect = panel.get_node_or_null("VBoxContainer/Sprite/Spark")
	if spark != null:
		if spark_left.has(key):
			var left := float(spark_left[key])
			var t := clampf(left / 0.28, 0.0, 1.0)
			spark.visible = true
			spark.modulate = Color(1, 1, 1, t)
			spark.pivot_offset = spark.size * 0.5
			spark.scale = Vector2.ONE * (0.75 + 0.7 * (1.0 - t))
		else:
			spark.visible = false
	var flashing := flash_left.has(key)
	var is_hit: bool = str(flash_kind.get(key, "skill")) == "hit"
	## 像素风无描边：名单卡换底毡色块；竞技场棋盘不套卡片壳，只切脚下椭圆圈
	var state := "occupied"
	if is_hit and flashing:
		state = "hit"
	elif highlight.has(key) or flashing:
		state = "selected"
	if UnitCard.is_arena(panel):
		UnitCard.set_arena_ring(
			panel, "hit" if state == "hit" else ("selected" if state == "selected" else "")
		)
		UnitCard.apply_arena_scale(panel)
	else:
		panel.add_theme_stylebox_override("panel", UiArt.wood_pad_state_style(state))
	panel.self_modulate = Color(1, 1, 1, 1)


func clear_card_fx(panel: PanelContainer) -> void:
	var key := str(panel.get_meta("battle_key", ""))
	if key != "":
		hp_states.erase(key)
		rigs.erase(key)
	reset_hp_card(panel)
	var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
	reset_sprite(sprite)
	var spark: TextureRect = panel.get_node_or_null("VBoxContainer/Sprite/Spark")
	if spark != null:
		spark.visible = false
	var decal: Control = panel.find_child("Decal", true, false)
	if decal != null:
		_apply_decal_node(decal, "")


func _hp_state_for(key: String, unit: Combatant, cfg: Dictionary) -> Dictionary:
	## 取本格的血条反馈状态：首次出现 / 换棋子 / 换最大生命 → 直接以当前血量为准（不动画）；
	## 掉血 → 起拖尾 + 闪白 + 数字跳动；回血 → 残影直接归位 + 数字跳动。
	var denom := float(maxi(unit.max_hp, 1))
	var st: Variant = hp_states.get(key, null)
	var dict: Dictionary = st if typeof(st) == TYPE_DICTIONARY else {}
	var fresh := (
		dict.is_empty()
		or str(dict.get("unit_id", "")) != unit.unit_id
		or int(dict.get("max_hp", 0)) != maxi(unit.max_hp, 1)
	)
	if fresh:
		dict = {
			"unit_id": unit.unit_id,
			"max_hp": maxi(unit.max_hp, 1),
			"hp": unit.hp,
			"trail": float(unit.hp) / denom,
			"target": float(unit.hp) / denom,
			"lag_active": false,
			"lag_age": 0.0,
			"lag_from": 0.0,
			"lag_delay": 0.0,
			"lag_catch": 0.0,
			"flash_total": 1.0,
			"flash_left": 0.0,
			"pop_total": 1.0,
			"pop_left": 0.0,
			"pop_kind": "",
		}
		hp_states[key] = dict
		return dict
	var old_hp := int(dict.get("hp", unit.hp))
	if unit.hp < old_hp:
		var old_ratio := float(old_hp) / denom
		dict["lag_from"] = maxf(float(dict.get("trail", old_ratio)), old_ratio)
		dict["lag_age"] = 0.0
		dict["lag_delay"] = float(cfg["damage_lag_sec"])
		dict["lag_catch"] = float(cfg["catchup_sec"])
		dict["lag_active"] = true
		dict["trail"] = float(dict["lag_from"])
		var flash_total := maxf(float(int(cfg["bar_flash_ms"])) / 1000.0, 0.001)
		dict["flash_total"] = flash_total
		dict["flash_left"] = flash_total
		var pop_total := maxf(float(int(cfg["hp_pop_ms"])) / 1000.0, 0.001)
		dict["pop_total"] = pop_total
		dict["pop_left"] = pop_total
		dict["pop_kind"] = "damage"
		dict["hp"] = unit.hp
	elif unit.hp > old_hp:
		dict["hp"] = unit.hp
		dict["lag_active"] = false
		dict["trail"] = float(unit.hp) / denom
		var pop_total := maxf(float(int(cfg["hp_pop_ms"])) / 1000.0, 0.001)
		dict["pop_total"] = pop_total
		dict["pop_left"] = pop_total
		dict["pop_kind"] = "heal"
	return dict


func _apply_hp_pop(hp_l: Label, st: Dictionary, cfg: Dictionary, arena: bool) -> void:
	## Hp 文本短暂放大 + 闪色一次，结束精确回到 1.0 与原色；字号本身仍归 FloatNumberStyle 管。
	var base_color := Color(UiArt.COL_PAPER_HI, 0.95) if arena else Color(UiArt.COL_INK, 0.72)
	var pop_left := float(st.get("pop_left", 0.0))
	if pop_left > 0.0:
		var pop_total := maxf(float(st.get("pop_total", 0.001)), 0.001)
		var t := clampf(1.0 - pop_left / pop_total, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - t, 2.0)
		hp_l.pivot_offset = hp_l.size * 0.5
		hp_l.scale = Vector2.ONE * lerpf(float(cfg["hp_pop_scale"]), 1.0, eased)
		var pop_color: Color = (
			cfg["hp_pop_damage_color"]
			if str(st.get("pop_kind", "damage")) == "damage"
			else cfg["hp_pop_heal_color"]
		)
		hp_l.add_theme_color_override("font_color", base_color.lerp(pop_color, 1.0 - eased))
		return
	hp_l.pivot_offset = Vector2.ZERO
	hp_l.scale = Vector2.ONE
	hp_l.add_theme_color_override("font_color", base_color)


static func reset_hp_card(panel: Control) -> void:
	## 清空一张卡上的血条反馈残留（残影 / 闪白 / 数字缩放与闪色）：换相位、空格、重画待机卡都走这里。
	if panel == null or not is_instance_valid(panel):
		return
	var hp_l := panel.find_child("Hp", true, false) as Label
	if hp_l != null:
		hp_l.scale = Vector2.ONE
		hp_l.pivot_offset = Vector2.ZERO
		hp_l.add_theme_color_override(
			"font_color",
			(
				Color(UiArt.COL_PAPER_HI, 0.95)
				if UnitCard.is_arena(panel)
				else Color(UiArt.COL_INK, 0.72)
			)
		)
	var bar_fx := HpBarFx.of(panel)
	if bar_fx != null:
		bar_fx.visible = false
		bar_fx.clear_state()


static func hide_card_overlays(panel: PanelContainer) -> void:
	for child_name in ["Star", "Hp", "Status", "Bubble", "Float"]:
		var lab: Label = panel.find_child(child_name, true, false)
		if lab == null:
			continue
		lab.text = ""
		lab.visible = false
	reset_hp_card(panel)
	var decal: Control = panel.find_child("Decal", true, false)
	_apply_decal_node(decal, "")
	var bar: ProgressBar = panel.get_node_or_null("VBoxContainer/Bar")
	if bar != null:
		bar.value = 0
		bar.visible = false


static func _apply_decal_node(node: Control, decal_id: String) -> void:
	if node == null:
		return
	var tex_node := node as TextureRect
	if tex_node == null:
		## 旧 Label 占位：清空文字并隐藏，避免「水洼」字再冒出来
		if node is Label:
			(node as Label).text = ""
		node.visible = false
		return
	if decal_id == "" or not DecalArt.has_art(decal_id):
		tex_node.texture = null
		tex_node.visible = false
		return
	tex_node.texture = DecalArt.texture_for(decal_id)
	tex_node.visible = true
