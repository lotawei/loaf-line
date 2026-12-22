extends SceneTree

## 技能施法 Phase 2 真渲染抽帧：战前 / 前摇中 / strike 瞬间 / 余韵 四个时间点，
## 用真实 run_demo 战斗 + 真实播放层（前摇延迟 → strike 落地）拍帧。
##   · 湿毛巾 otter_towel / 打哈欠 snore_cotton / 躺平 whale_float
## 用法：godot --path . -s scripts/capture_phase2_cast.gd -- --out=/Users/work/loaf-line-artifacts/phase2-cast
## 真渲染路径（不能 --headless）。冻结方式同 capture_combat_impact：关掉 demo._process /
## VfxEffect._process，手动按 1/120s 步进；AttackLunge 的 tween 先 pause() 再 custom_step()。
## 前摇推进走 demo._playback.advance(dt, 1.0)（strike 到点才 spawn 主特效 / 前探 / 受击）。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const RUN_DEMO := preload("res://view/run_demo.tscn")
const OUT_DEFAULT := "/Users/work/loaf-line-artifacts/phase2-cast"
const STEP_SEC := 1.0 / 120.0
const CROP_MARGIN := 46.0
const ARENA_VIEW := Vector2i(720, 1560)
const SKILLS := [
	{"unit_id": "otter_towel", "skill_id": "wet_towel", "kind": "as_action"},
	{"unit_id": "snore_cotton", "skill_id": "yawn", "kind": "after_basic_attack"},
	{"unit_id": "whale_float", "skill_id": "lay_flat", "kind": "as_action"},
]

var _out_dir := OUT_DEFAULT
var _meta: Dictionary = {"skills": []}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(_out_dir)
	CaptureWindow.configure(root, ARENA_VIEW)
	for entry in SKILLS:
		await _capture_skill(entry)
	var f := FileAccess.open("%s/manifest.json" % _out_dir, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_meta, "  "))
		f.close()
	quit(0)


func _capture_skill(entry: Dictionary) -> void:
	var unit_id := str(entry["unit_id"])
	var skill_id := str(entry["skill_id"])
	var demo := await _stage(unit_id)
	if demo == null:
		return
	var battle: Battle = demo._run.battle()
	var caster: Combatant = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy_front: Combatant = battle.get_combatant(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT
	)
	assert(caster != null)
	var caster_panel: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	var enemy_panel: PanelContainer = demo._enemy_slots[Board.Slot.FRONT_LEFT]
	var crop_box := _box_of([caster_panel, enemy_panel])
	var tag := "%s-%s" % [unit_id, skill_id]
	var frames: Array = []
	## ① 战前（静止待机）
	await _shot(demo, "%s-0-pre" % tag, 0.0, "pre", crop_box)
	frames.append({"phase": "pre", "t_ms": 0.0, "file": "%s-0-pre.png" % tag})
	## 真技能事件：按技能的 trigger 走真实 sim 入口，再交给播放层（会进入前摇 pending）
	_trigger_skill(battle, caster, enemy_front)
	demo._playback.drain_events()
	var windup := int(demo._playback.pending_windup_ms())
	var recipe := VfxRecipe.load_recipe("skill_%s" % skill_id)
	var total_ms := VfxRecipe.total_ms(recipe)
	var main_end := VfxRecipe.main_end_ms(recipe)
	## strike 取「最早命中锚层 start_ms + 45ms」：让 hit 锚的主层真的已经起播（打哈欠的雾/眩晕 70/90ms 才起）。
	var hit_starts: Array = []
	for layer in recipe.get("layers", []):
		if str((layer as Dictionary).get("anchor", "start")) == "hit":
			hit_starts.append(int((layer as Dictionary).get("start_ms", 0)))
	var min_hit_start := 0
	if not hit_starts.is_empty():
		hit_starts.sort()
		min_hit_start = int(hit_starts[0])
	var strike_offset := clampi(min_hit_start + 45, 45, 130)
	## 余韵取 strike 后 480ms（任务给的余韵窗 300~600ms 中段），同时夹在总时长 - 60ms 内。
	var residue_t := mini(total_ms - 60, 480)
	var times := [
		{"phase": "windup", "t_ms": round(windup * 0.55)},
		{"phase": "strike", "t_ms": windup + strike_offset},
		{"phase": "residue", "t_ms": windup + residue_t},
	]
	assert(demo._playback.cast_pending())
	_freeze_dynamic(demo)
	var last_ms := 0.0
	for item in times:
		var t_ms := float(item["t_ms"])
		_advance_by(demo, t_ms - last_ms)
		last_ms = t_ms
		var name := "%s-%d-%s" % [tag, times.find(item) + 1, str(item["phase"])]
		await _shot(
			demo, name, t_ms, str(item["phase"]), crop_box, {"windup_ms": windup}
		)
		frames.append({"phase": str(item["phase"]), "t_ms": t_ms, "file": "%s.png" % name})
	var rec := {
		"unit_id": unit_id,
		"skill_id": skill_id,
		"windup_ms": windup,
		"strike_offset_ms": strike_offset,
		"recipe_total_ms": total_ms,
		"main_end_ms": main_end,
		"residue_after_strike_ms": residue_t,
		"frames": frames,
	}
	_meta["skills"].append(rec)
	_cleanup(demo)


## 与 capture_combat_impact 同法：真 RunDemo，我方前排一只，敌方换成撑得住的蜗牛。
func _stage(unit_id: String) -> Node:
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	run.debug("add_bench", {"unit_id": unit_id, "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	await process_frame
	demo._playing = false
	demo.set_process(false)
	demo._playback.cancel_cast()
	var battle: Battle = run.battle()
	if battle == null:
		return null
	var def: Dictionary = demo._catalog.get_unit("snail_wait")
	var skill: Dictionary = demo._catalog.get_skill(str(def.get("skill_id", "")))
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		battle.place_with_skill(Battle.Side.ENEMY, int(slot), "snail_wait", -1, skill)
		var enemy: Combatant = battle.get_combatant(Battle.Side.ENEMY, int(slot))
		if enemy != null:
			enemy.max_hp = 99
			enemy.hp = 99
	demo._playback.refresh_cards()
	await process_frame
	await process_frame
	demo._event_cursor = battle.events().size()
	return demo


func _trigger_skill(battle: Battle, caster: Combatant, target: Combatant) -> void:
	if str(caster.skill.get("trigger", "")) == "after_basic_attack":
		battle._skills.after_basic_attack(caster, target)
		return
	battle._skills.perform_as_action(caster)


func _cleanup(demo: Node) -> void:
	if demo == null or not is_instance_valid(demo):
		return
	demo._playback.cancel_cast()
	demo._vfx.clear_live()
	demo._lunge.cancel_all()
	VfxImpact.release()
	demo.queue_free()
	await process_frame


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
	## 前摇计时：到 strike 才 spawn 主特效 / 前探 / 受击（真实播放层逻辑）。
	demo._playback.advance(dt_sec, 1.0)
	_freeze_dynamic(demo)
	demo._fx.advance(dt_sec, 1.0)
	for tween in _lunge_tweens(demo).values():
		var t: Tween = tween
		if t != null and t.is_valid():
			t.custom_step(dt_sec)
	for child in demo._vfx.get_children():
		if child is VfxEffect:
			var effect := child as VfxEffect
			if not effect.is_queued_for_deletion():
				effect._process(dt_sec)


func _shot(
	demo: Control,
	name: String,
	t_ms: float,
	phase: String,
	crop_box: Rect2i,
	extra: Dictionary = {}
) -> void:
	await process_frame
	await process_frame
	var img: Image = demo.get_viewport().get_texture().get_image()
	if img == null:
		return
	var full_path := "%s/%s.png" % [_out_dir, name]
	img.save_png(full_path)
	print("saved ", name, " t=", t_ms, " phase=", phase, " ", extra)
	if crop_box.size.x > 0 and crop_box.size.y > 0:
		var box := crop_box.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
		if box.size.x > 0 and box.size.y > 0:
			var crop := img.get_region(box)
			crop.save_png("%s/%s-crop.png" % [_out_dir, name])


func _box_of(nodes: Array) -> Rect2i:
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
	return rect.intersection(Rect2i(0, 0, ARENA_VIEW.x, ARENA_VIEW.y))
