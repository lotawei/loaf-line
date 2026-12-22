extends SceneTree

## 战斗打击感 Phase 1.5 实机抽帧（改前 / 改后 各跑一遍，产物给 scripts/combat_impact_report.py 量化）：
##   ① 普攻一拍：idle → 冲刺中 → 命中瞬间（impact_burst 峰值）→ 受击回弹 4 帧（真 RunLoop + RunDemo 回放）
##   ② 技能：鲸鱼躺平 / 水獭甩巾 中间帧（rig 真姿态）
##   ③ 对局 5 拍连续战况条（每拍固定相位截图，看整屏是否糊白 / 遮挡血条数字）
## 用法：godot --path . -s scripts/capture_combat_impact.gd -- --out=DIR
## 真渲染路径（不能 --headless）：同一份 seed + 同一套阵容，改前改后逐帧可直接比像素。
## 冻结方式：关掉 demo._process / VfxEffect._process，手动按 1/60s 步进；
## AttackLunge 的 tween 先 pause() 再用 custom_step() 精确推进，时间不走真实帧率。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const RUN_DEMO := preload("res://view/run_demo.tscn")
const OUT_DEFAULT := "/Users/work/loaf-line-artifacts/combat-impact"
const STEP_SEC := 1.0 / 120.0
const CROP_MARGIN := 34.0
const SEED := 7
## 普攻抽帧时间（ms，相对「这一拍开演」= 事件呈现那一刻）
const ATTACK_TIMES := [55, 85, 115, 145, 170, 210, 270, 350, 470]
## 对局条：每拍取 300ms 相位，拍间 900ms
const STRIP_PHASE_MS := 300.0
const STRIP_BEATS := 5
const BEAT_MS := 900.0

var _out_dir := OUT_DEFAULT
var _frames: Array = []
var _meta: Dictionary = {}
var _lunge_px: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(_out_dir)
	CaptureWindow.configure(root, Vector2i(720, 1560))
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	run.start_run(SEED)
	demo._refresh_phase()
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	var lineup := [
		["otter_towel", Board.Slot.FRONT_LEFT],
		["corgi_wiggle", Board.Slot.FRONT_RIGHT],
		["snore_cotton", Board.Slot.BACK_LEFT],
		["whale_float", Board.Slot.BACK_MIDDLE],
	]
	for entry in lineup:
		run.debug("add_bench", {"unit_id": str(entry[0]), "star": 2})
	for i in lineup.size():
		run.place_from_bench(0, int(lineup[i][1]))
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	await process_frame
	demo._playing = false
	demo.set_process(false)
	var battle: Battle = run.battle()
	_meta = {"seed": SEED, "frames": []}
	if battle == null:
		push_error("没有战斗：无法抽帧")
		quit(1)
		return
	_stage_meat_shield_enemies(demo, battle)
	demo._event_cursor = battle.events().size()
	var pick := _find_player_basic_attack(run, battle, demo)
	if pick.is_empty():
		push_error("这一局没找到普攻事件")
		quit(1)
		return
	var attack_idx := int(pick["attack_idx"])
	var attacker := Vector2i(int(pick["attacker"].x), int(pick["attacker"].y))
	var victim := Vector2i(int(pick["victim"].x), int(pick["victim"].y))
	_meta["attacker"] = "%d:%d" % [attacker.x, attacker.y]
	_meta["victim"] = "%d:%d" % [victim.x, victim.y]
	_meta["attack_event"] = battle.events()[attack_idx]
	_reset_visuals(demo)
	demo._playback.refresh_cards()
	await process_frame
	await process_frame
	var attacker_sprite := _sprite_of(demo, Battle.Side.PLAYER, attacker.y)
	var victim_panel := _panel_of(demo, Battle.Side.ENEMY, victim.y)
	var crop_box := _box_of([attacker_sprite, victim_panel], Vector2i(720, 1560))
	await _shot(demo, "01-idle-before-attack", 0.0, "idle", crop_box)
	_meta["beat_events"] = []
	for j in range(attack_idx, battle.events().size()):
		_meta["beat_events"].append(str((battle.events()[j] as Dictionary).get("type", "")))
	demo._event_cursor = attack_idx
	## 真回放路径：present_event（rig / AttackLunge / VfxEffect / 反馈调度 / 浮字）一次全走
	_lunge_px.clear()
	demo._playback.drain_events()
	_freeze_dynamic(demo)
	var last_ms := 0.0
	for t_ms in ATTACK_TIMES:
		_advance_by(demo, float(t_ms) - last_ms)
		last_ms = float(t_ms)
		await _shot(demo, "02-attack-%03dms" % int(t_ms), float(t_ms), "attack", crop_box)
	_meta["lunge_px"] = _lunge_px.duplicate()
	VfxImpact.release()
	## ② 技能中间帧：清场 → rig 真姿态（与 capture_unit_rig 同法）
	_reset_visuals(demo)
	demo._playback.refresh_cards()
	await process_frame
	await _skill_shot(demo, "otter_towel", Board.Slot.FRONT_LEFT, 400.0, "03-skill-otter-wet")
	await _skill_shot(demo, "whale_float", Board.Slot.BACK_MIDDLE, 420.0, "04-skill-whale-layflat")
	## ③ 对局连续战况条：接着真打 5 拍，每拍 300ms 相位截整屏
	_reset_visuals(demo)
	demo._playback.refresh_cards()
	await process_frame
	for beat in STRIP_BEATS:
		if int(run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
			break
		demo._playback.step_once()
		_freeze_dynamic(demo)
		_advance_by(demo, STRIP_PHASE_MS)
		var still_battle := int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE
		await _shot(
			demo, "05-strip-beat%d-%03dms" % [beat + 1, int(STRIP_PHASE_MS)], STRIP_PHASE_MS, "strip", Rect2i()
		)
		if not still_battle:
			break
		_advance_by(demo, BEAT_MS - STRIP_PHASE_MS)
		VfxImpact.release()
	VfxImpact.release()
	_write_meta()
	demo.queue_free()
	await process_frame
	quit(0)


## 敌方换肉盾（3★ 绵羊云 / 存钱罐 / 水豚）：一记普攻打不死，才能拍到「受击回弹」而不是倒地。
func _stage_meat_shield_enemies(demo: Control, battle: Battle) -> void:
	var roster := [
		["snail_wait", Board.Slot.FRONT_LEFT],
		["pig_fortune", Board.Slot.FRONT_RIGHT],
		["squirrel_hoard", Board.Slot.BACK_LEFT],
	]
	for entry in roster:
		var unit_id := str(entry[0])
		var slot := int(entry[1])
		var def: Dictionary = demo._catalog.get_unit(unit_id)
		var skill: Dictionary = demo._catalog.get_skill_for_star(
			str(def.get("skill_id", "")), 3
		)
		battle.place_with_skill(Battle.Side.ENEMY, slot, unit_id, -1, skill)
		var unit: Combatant = battle.get_combatant(Battle.Side.ENEMY, slot)
		if unit == null:
			continue
		unit.star = 3
		unit.max_hp = SkillInfoCopy.scaled_stat(int(def.get("hp", 1)), 3, str(def.get("rarity", "common")))
		unit.hp = unit.max_hp
		## 攻击力压到 1：这一段只为「抽帧」，不让敌方把镜头里的我方棋子两拍打死
		unit.atk = 1


## 往后步进模拟，直到出现「我方 rig 单位普攻、目标还活着、本拍没有 faint」的一拍。
func _find_player_basic_attack(run: RunLoop, battle: Battle, demo: Control) -> Dictionary:
	var rig_slots := [
		Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE
	]
	for step in 24:
		var before: int = battle.events().size()
		var more: bool = run.step_battle()
		var evs: Array = battle.events()
		for j in range(before, evs.size()):
			var ev: Dictionary = evs[j]
			if str(ev.get("type", "")) != "basic_attack":
				continue
			if int(ev.get("side", -1)) != Battle.Side.PLAYER:
				continue
			var slot := int(ev.get("slot", -1))
			if not rig_slots.has(slot):
				continue
			var tside := int(ev.get("target_side", -1))
			var tslot := int(ev.get("target_slot", -1))
			if tside != Battle.Side.ENEMY or tslot < 0 or tslot >= Board.SLOT_COUNT:
				continue
			var victim: Combatant = battle.get_combatant(tside, tslot)
			if victim == null or victim.hp <= 0:
				continue
			var hit_idx := -1
			var fainted := false
			for k in range(j + 1, evs.size()):
				var other: Dictionary = evs[k]
				var otype := str(other.get("type", ""))
				if otype == "faint" and int(other.get("side", -1)) == tside and int(other.get("slot", -1)) == tslot:
					fainted = true
				if hit_idx < 0 and otype == "hit" and int(other.get("side", -1)) == tside and int(other.get("slot", -1)) == tslot:
					hit_idx = k
			if fainted or hit_idx < 0:
				continue
			return {
				"attack_idx": j,
				"attacker": Vector2i(Battle.Side.PLAYER, slot),
				"victim": Vector2i(tside, tslot),
			}
		if not more:
			break
	return {}


func _reset_visuals(demo: Control) -> void:
	demo._lunge.cancel_all()
	demo._vfx.clear_live()
	demo._vfx.stop_shake()
	VfxImpact.release()
	for key in demo._fx.rigs.keys():
		var rig: UnitRig = demo._fx.rigs[key]
		if rig != null and is_instance_valid(rig):
			rig.reset()
			rig.set_speed(1.0)


## 冻结动态节点：VfxEffect 改手动 _process；AttackLunge 的 tween 先 pause()（之后用 custom_step 推）。
func _freeze_dynamic(demo: Control) -> void:
	for child in demo._vfx.get_children():
		if child is VfxEffect:
			(child as VfxEffect).set_process(false)
	for tween in _lunge_tweens(demo).values():
		var t: Tween = tween
		if t != null and t.is_valid():
			t.pause()


func _lunge_tweens(demo: Control) -> Dictionary:
	return demo._lunge._tweens


func _advance_by(demo: Control, dt_ms: float) -> void:
	var left := dt_ms
	while left > 0.0001:
		var step := minf(left, STEP_SEC * 1000.0)
		_step(demo, step / 1000.0)
		left -= step


func _step(demo: Control, dt_sec: float) -> void:
	## Phase 2：技能拍先前摇再 strike；手动步进也要推进播放层，否则主特效永远不落地。
	demo._playback.advance(dt_sec, 1.0)
	demo._fx.advance(dt_sec, 1.0)
	for tween in _lunge_tweens(demo).values():
		var t: Tween = tween
		if t != null and t.is_valid():
			t.custom_step(dt_sec)
	_track_lunge_px(demo)
	for child in demo._vfx.get_children():
		if child is VfxEffect:
			var effect := child as VfxEffect
			if not effect.is_queued_for_deletion():
				effect._process(dt_sec)


## 记下每个 key 的冲刺/后仰最大位移（读 sprite 实际位置，不另算）。
func _track_lunge_px(demo: Control) -> void:
	for id in demo._lunge._sprites.keys():
		var sprite: Variant = demo._lunge._sprites[id]
		var base: Variant = demo._lunge._bases.get(id, null)
		if sprite == null or base == null or not is_instance_valid(sprite):
			continue
		var px := (sprite as TextureRect).position.distance_to(base as Vector2)
		_lunge_px[id] = maxf(float(_lunge_px.get(id, 0.0)), px)


func _skill_shot(demo: Control, unit_id: String, slot: int, t_ms: float, name: String) -> void:
	var panel := _panel_of(demo, Battle.Side.PLAYER, slot)
	var sprite := _sprite_of(demo, Battle.Side.PLAYER, slot)
	if panel == null or sprite == null:
		return
	var rig := UnitRig.of(sprite)
	if rig == null:
		return
	rig.play(StringName("skill"), true)
	rig.advance(t_ms)
	await process_frame
	await process_frame
	await _shot(demo, name, t_ms, "skill", _box_of([panel], Vector2i(720, 1560)))
	rig.reset()


func _shot(demo: Control, name: String, t_ms: float, phase: String, crop_box: Rect2i) -> void:
	await process_frame
	await process_frame
	var img: Image = demo.get_viewport().get_texture().get_image()
	if img == null:
		return
	var full_path := "%s/%s.png" % [_out_dir, name]
	img.save_png(full_path)
	var entry := {"name": name, "time_ms": t_ms, "phase": phase, "file": full_path}
	if crop_box.size.x > 0 and crop_box.size.y > 0:
		var box := crop_box.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
		if box.size.x > 0 and box.size.y > 0:
			var crop := img.get_region(box)
			var crop_path := "%s/%s-crop.png" % [_out_dir, name]
			crop.save_png(crop_path)
			entry["crop"] = crop_path
			entry["crop_box"] = [box.position.x, box.position.y, box.size.x, box.size.y]
	_frames.append(entry)
	print("saved ", name, " t=", t_ms, " phase=", phase)


func _panel_of(demo: Control, side: int, slot: int) -> PanelContainer:
	var slots: Dictionary = demo._enemy_slots if side == Battle.Side.ENEMY else demo._player_slots
	return slots.get(slot, null)


func _sprite_of(demo: Control, side: int, slot: int) -> TextureRect:
	var panel := _panel_of(demo, side, slot)
	if panel == null:
		return null
	return panel.get_node_or_null("VBoxContainer/Sprite") as TextureRect


## 固定裁切框：按 idle 时两侧卡片的包围盒一次算好，之后每帧用同一个框（像素差才可比）。
func _box_of(nodes: Array, view: Vector2i) -> Rect2i:
	var r := Rect2()
	var first := true
	for node in nodes:
		var ctrl := node as Control
		if ctrl == null or not is_instance_valid(ctrl):
			continue
		var xf := ctrl.get_global_transform_with_canvas()
		var box := Rect2(xf * Vector2.ZERO, Vector2.ZERO)
		for corner in [Vector2(ctrl.size.x, 0.0), ctrl.size, Vector2(0.0, ctrl.size.y)]:
			box = box.expand(xf * (corner as Vector2))
		if first:
			r = box
			first = false
		else:
			r = r.merge(box)
	if first:
		return Rect2i()
	var rect := Rect2i(
		int(floor(r.position.x - CROP_MARGIN)),
		int(floor(r.position.y - CROP_MARGIN)),
		int(ceil(r.size.x + CROP_MARGIN * 2.0)),
		int(ceil(r.size.y + CROP_MARGIN * 2.0))
	)
	return rect.intersection(Rect2i(0, 0, view.x, view.y))


func _write_meta() -> void:
	_meta["frames"] = _frames
	var f := FileAccess.open("%s/manifest.json" % _out_dir, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_meta, "  "))
	f.close()
