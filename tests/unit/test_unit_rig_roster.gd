extends GutTest

## pool_24 全量分件签名动作数据盘点（data/anim/<id>.json，unit_anim/1）：
##   24 只都有 anim 文件并能挂 UnitRig；五态齐备、关键帧 t 递增、部件全部来自该只 parts.json；
##   t=0 静止、idle 循环、faint hold、一次性状态收势回 rest、skill phases/cues 在时长内；
##   动作幅度落在 Phase 1.5 样板的时长区间；bleed 不越预算；4 只样板 JSON 逐字节未改。

const SAMPLE_UNITS := ["otter_towel", "corgi_wiggle", "snore_cotton", "whale_float"]
const STATES := ["idle", "attack", "skill", "hit", "faint"]
const ONE_SHOTS := ["attack", "skill", "hit"]
const ANIM_DIR := "res://data/anim"
const POOL_PATH := "res://data/roster/pool_24.json"
const TOL := 0.002
const BLEED_LIMITS := {
	"idle": [12.0, 6.0, 12.0, 4.0],
	"faint": [40.0, 24.0, 40.0, 16.0],
	"attack": [40.0, 24.0, 40.0, 16.0],
	"skill": [40.0, 24.0, 40.0, 16.0],
	"hit": [40.0, 24.0, 40.0, 16.0],
}
## 20 只新棋子的时长区间（对齐 4 只样板 / Phase 1.5 幅度基准）
const DUR_RANGES := {
	"idle": [2200.0, 3800.0],
	"attack": [420.0, 600.0],
	"skill": [700.0, 1200.0],
	"hit": [360.0, 440.0],
	"faint": [520.0, 780.0],
}
## 4 只样板 JSON 的 sha256：本轮只新增 20 份，样板必须逐字节不变
const SAMPLE_SHA := {
	"otter_towel": "252e3a3ad7a151cdb26227fa179e94d3f80dc7f121f30ecabef8e3ffe5f82e01",
	"corgi_wiggle": "57ddddafee455b2a70f76b92bd12bf7b96e26193ffb6a25dc931fc737dee7687",
	"snore_cotton": "b47d767f68e2fdc93d1506cf452a5c6b5dfba8ba81dc3e7eff1711a1ff52e55c",
	"whale_float": "85d2b4b5b693565bd97aca541a2391c97d074378669a0558157ef356399a3c66",
}


func _pool() -> Array:
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(POOL_PATH))
	assert_true(doc is Dictionary, "pool_24.json 可解析")
	if not (doc is Dictionary):
		return []
	return (doc as Dictionary).get("units", [])


func _new_units() -> Array:
	var out: Array = []
	for uid in _pool():
		if not SAMPLE_UNITS.has(str(uid)):
			out.append(str(uid))
	return out


func _sprite(unit_id: String) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.size = Vector2(104, 104)
	sprite.texture = UnitArtFlat.load_composite(unit_id)
	add_child_autofree(sprite)
	return sprite


func _rest_equal(unit_id: String, state: String, t_ms: float, tag: String) -> void:
	var ev := UnitRig.evaluate(unit_id, state, t_ms)
	assert_false(ev.is_empty(), "%s/%s@%d 可求值" % [unit_id, state, int(t_ms)])
	var parts: Dictionary = ev.get("parts", {})
	for name in parts.keys():
		if name == "root":
			continue
		var p: Dictionary = parts[name]
		assert_almost_eq(float(p["rot"]), 0.0, TOL, "%s %s %s rot" % [tag, unit_id, name])
		assert_almost_eq(float(p["dx"]), 0.0, TOL, "%s %s %s dx" % [tag, unit_id, name])
		assert_almost_eq(float(p["dy"]), 0.0, TOL, "%s %s %s dy" % [tag, unit_id, name])
		var sc: Vector2 = p["scale"]
		assert_almost_eq(sc.x, 1.0, TOL, "%s %s %s scale.x" % [tag, unit_id, name])
		assert_almost_eq(sc.y, 1.0, TOL, "%s %s %s scale.y" % [tag, unit_id, name])
		assert_almost_eq(float(p["alpha"]), 1.0, TOL, "%s %s %s alpha" % [tag, unit_id, name])


func test_pool24_every_unit_has_anim_and_attaches() -> void:
	var pool := _pool()
	assert_eq(pool.size(), 24, "pool_24 应有 24 只")
	var seen := 0
	for uid in pool:
		var unit_id := str(uid)
		assert_true(
			FileAccess.file_exists("%s/%s.json" % [ANIM_DIR, unit_id]), "%s 应有 anim 文件" % unit_id
		)
		assert_true(UnitRig.has_anim(unit_id), "%s has_anim" % unit_id)
		var data := UnitRig.anim_data(unit_id)
		assert_eq(str(data.get("schema", "")), "unit_anim/1", "%s schema" % unit_id)
		assert_eq(str(data.get("id", "")), unit_id, "%s id 与文件名一致" % unit_id)
		assert_true(UnitRig.is_valid_anim(unit_id, data), "%s 通过运行期校验" % unit_id)
		assert_true(data.get("family", "") != "", "%s 有 family" % unit_id)
		assert_true(data.get("signature", "") != "", "%s 有 signature" % unit_id)
		var sprite := _sprite(unit_id)
		var rig := UnitRig.attach(sprite, unit_id)
		assert_not_null(rig, "%s 能挂 UnitRig" % unit_id)
		if rig != null:
			assert_eq(rig.name, UnitRig.NODE_NAME, "%s rig 节点名" % unit_id)
			assert_true(rig.get_parent() == sprite, "%s rig 挂在 Sprite 下" % unit_id)
			assert_false(rig.clip_contents, "%s rig 不裁切" % unit_id)
			assert_true(rig.is_processing() == false, "%s rig 不自行 _process" % unit_id)
			seen += 1
	assert_eq(seen, 24, "24 只全部挂载成功")


func test_pool24_rig_parts_match_parts_json() -> void:
	for uid in _pool():
		var unit_id := str(uid)
		var meta := UnitArtFlat.unit_meta(unit_id)
		assert_false(meta.is_empty(), "%s 有 parts 元数据" % unit_id)
		if meta.is_empty():
			continue
		var expect := {}
		var expect_pivot := {}
		var z_order: Array = meta.get("z", [])
		for pv in meta["parts"]:
			var nm := str(pv["name"])
			expect[nm] = true
			expect_pivot[nm] = pv["pivot"]
		var rig_parts: Dictionary = UnitRig.anim_data(unit_id)["rig"]["parts"]
		assert_eq(rig_parts.size(), expect.size(), "%s rig 部件数" % unit_id)
		for nm in expect.keys():
			assert_true(rig_parts.has(nm), "%s rig 含部件 %s" % [unit_id, nm])
			if not rig_parts.has(nm):
				continue
			var info: Dictionary = rig_parts[nm]
			var parent := str(info.get("parent", ""))
			assert_true(
				parent == "root" or expect.has(parent),
				"%s/%s parent 合法（%s）" % [unit_id, nm, parent]
			)
			assert_eq(
				info.get("pivot", []), expect_pivot[nm], "%s/%s pivot 对齐 parts.json" % [unit_id, nm]
			)
			var zi := z_order.find(nm)
			assert_true(zi >= 0, "%s/%s 在 z 序中" % [unit_id, nm])
			assert_eq(int(info.get("z", -1)), zi, "%s/%s z 对齐 parts.json" % [unit_id, nm])
		for nm in rig_parts.keys():
			assert_true(expect.has(nm), "%s rig 不引用未知部件 %s" % [unit_id, nm])


func test_pool24_states_keys_times_and_ranges() -> void:
	for uid in _pool():
		var unit_id := str(uid)
		var data := UnitRig.anim_data(unit_id)
		var states: Dictionary = data.get("states", {})
		var is_sample := SAMPLE_UNITS.has(unit_id)
		for st in STATES:
			assert_true(states.has(st), "%s 缺状态 %s" % [unit_id, st])
			if not states.has(st):
				continue
			var s: Dictionary = states[st]
			var loop := bool(s.get("loop", false))
			var hold := bool(s.get("hold", false))
			var dur := float(s.get("period_ms" if loop else "duration_ms", 0.0))
			assert_true(dur > 0.0, "%s/%s 有时长" % [unit_id, st])
			if st == "idle":
				assert_true(loop, "%s idle 必须 loop" % unit_id)
			else:
				assert_false(loop, "%s/%s 不能 loop" % [unit_id, st])
			if st == "faint":
				assert_true(hold, "%s faint 必须 hold" % unit_id)
			if is_sample:
				continue
			var rng: Array = DUR_RANGES[st]
			assert_true(
				dur >= float(rng[0]) and dur <= float(rng[1]),
				"%s/%s 时长 %d 在 %d~%d" % [unit_id, st, int(dur), int(rng[0]), int(rng[1])]
			)
			var tracks: Dictionary = s.get("tracks", {})
			assert_true(tracks.size() >= 2, "%s/%s 至少 2 条轨道" % [unit_id, st])
			for tn in tracks.keys():
				var kfs: Array = tracks[tn]
				assert_true(kfs.size() >= 2, "%s/%s/%s 至少 2 帧" % [unit_id, st, tn])
				var prev := -1.0
				for kf in kfs:
					var t := float(kf.get("t", -1.0))
					assert_true(t > prev, "%s/%s/%s t 递增（%s）" % [unit_id, st, tn, str(t)])
					assert_true(t <= dur + TOL, "%s/%s/%s t 不超时长" % [unit_id, st, tn])
					prev = t
				assert_almost_eq(
					float(kfs[0]["t"]), 0.0, TOL, "%s/%s/%s 首帧 t=0" % [unit_id, st, tn]
				)
				if hold:
					assert_true(
						float(kfs[-1]["t"]) <= dur + TOL, "%s/%s/%s hold 末帧在时长内" % [unit_id, st, tn]
					)
				else:
					assert_almost_eq(
						float(kfs[-1]["t"]), dur, TOL, "%s/%s/%s 末帧 t=时长" % [unit_id, st, tn]
					)


func test_pool24_t0_is_rest_idle_loops_oneshots_return_and_faint_holds() -> void:
	for uid in _new_units():
		var unit_id := str(uid)
		var data := UnitRig.anim_data(unit_id)
		var states: Dictionary = data["states"]
		for st in STATES:
			_rest_equal(unit_id, st, 0.0, "t=0 rest")
		# idle：period 末帧回 rest（可无缝循环）
		var period := float(states["idle"]["period_ms"])
		_rest_equal(unit_id, "idle", period, "idle 末帧")
		for st in ONE_SHOTS:
			var dur := float(states[st]["duration_ms"])
			_rest_equal(unit_id, st, dur, "%s 收势回 rest" % st)
		# faint：到达终值后保持
		var fdur := float(states["faint"]["duration_ms"])
		var a := UnitRig.evaluate(unit_id, "faint", fdur)
		var b := UnitRig.evaluate(unit_id, "faint", fdur + 600.0)
		var c := UnitRig.evaluate(unit_id, "faint", fdur * 0.5)
		var pa: Dictionary = a["parts"]
		var pb: Dictionary = b["parts"]
		var moved := false
		for name in pa.keys():
			var ta: Transform2D = pa[name]["transform"]
			var tb: Transform2D = pb[name]["transform"]
			assert_almost_eq(ta.origin.x, tb.origin.x, TOL, "%s faint hold %s x" % [unit_id, name])
			assert_almost_eq(ta.origin.y, tb.origin.y, TOL, "%s faint hold %s y" % [unit_id, name])
			assert_almost_eq(
				float(pa[name]["alpha"]), float(pb[name]["alpha"]), TOL, "faint hold alpha"
			)
			if name != "root":
				if absf(ta.origin.x) > 0.5 or absf(ta.origin.y) > 0.5:
					moved = true
		assert_true(moved, "%s faint 终值确实离开 rest（有倒地姿态）" % unit_id)
		assert_false((c["parts"] as Dictionary).is_empty(), "%s faint 中途可求值" % unit_id)


func test_pool24_skill_phases_and_cues_within_duration() -> void:
	for uid in _new_units():
		var unit_id := str(uid)
		var skill: Dictionary = UnitRig.anim_data(unit_id)["states"]["skill"]
		var dur := float(skill["duration_ms"])
		var phases: Array = skill.get("phases", [])
		assert_true(phases.size() >= 2, "%s skill 有 phases（签名动作分段）" % unit_id)
		var prev_to := 0.0
		var names := {}
		for ph in phases:
			var nm := str(ph.get("name", ""))
			assert_true(nm != "", "%s phase 有 name" % unit_id)
			assert_false(names.has(nm), "%s phase 名不重复 %s" % [unit_id, nm])
			names[nm] = true
			var f := float(ph.get("from_ms", -1.0))
			var t := float(ph.get("to_ms", -1.0))
			assert_almost_eq(f, prev_to, TOL, "%s phase %s 接上一段" % [unit_id, nm])
			assert_true(t > f, "%s phase %s 时长 > 0" % [unit_id, nm])
			assert_true(t <= dur + TOL, "%s phase %s 不超 skill 时长" % [unit_id, nm])
			prev_to = t
		assert_almost_eq(prev_to, dur, TOL, "%s skill phases 覆盖到时长末端" % unit_id)
		var cues: Array = skill.get("cues", [])
		assert_true(cues.size() >= 1, "%s skill 有 cues" % unit_id)
		for cue in cues:
			var ct := float(cue.get("t_ms", -1.0))
			assert_true(
				ct >= 0.0 and ct <= dur + TOL, "%s cue %s 在时长内" % [unit_id, str(cue.get("id", ""))]
			)
			assert_true(str(cue.get("id", "")) != "", "%s cue 有 id" % unit_id)
		# 其余一次性状态不应带 phases（保持简单）
		for st in ["attack", "hit", "faint"]:
			var s: Dictionary = UnitRig.anim_data(unit_id)["states"][st]
			assert_false(
				s.has("phases") and not (s.get("phases", []) as Array).is_empty(),
				"%s/%s 不带 phases" % [unit_id, st]
			)


func test_pool24_idle_has_signature_secondary_motion() -> void:
	for uid in _new_units():
		var unit_id := str(uid)
		var st: Dictionary = UnitRig.anim_data(unit_id)["states"]["idle"]
		var mv := 0
		for tn in (st["tracks"] as Dictionary).keys():
			if tn == "root":
				continue
			for kf in st["tracks"][tn]:
				if (
					absf(float(kf.get("rot", 0.0))) > 0.05
					or absf(float(kf.get("dx", 0.0))) > 0.05
					or absf(float(kf.get("dy", 0.0))) > 0.05
				):
					mv += 1
					break
		assert_true(mv >= 3, "%s idle 至少 3 条非静止轨（呼吸 + 标志小动作），实际 %d" % [unit_id, mv])


func test_pool24_bleed_within_budget() -> void:
	for uid in _new_units():
		var unit_id := str(uid)
		var meta := UnitArtFlat.unit_meta(unit_id)
		var rects := {}
		for pv in meta["parts"]:
			rects[str(pv["name"])] = Vector4(
				float(pv["x"]), float(pv["y"]), float(pv["w"]), float(pv["h"])
			)
		var data := UnitRig.anim_data(unit_id)
		for state in STATES:
			var limits: Array = BLEED_LIMITS[state]
			var worst := [-1e9, -1e9, -1e9, -1e9]
			var who := ["", "", "", ""]
			var st: Dictionary = data["states"][state]
			var dur := float(
				st.get("period_ms" if bool(st.get("loop", false)) else "duration_ms", 0.0)
			)
			var times := {}
			var t := 0.0
			while t <= dur:
				times[int(round(t))] = true
				t += 10.0
			for kfs in (st["tracks"] as Dictionary).values():
				for kf in kfs:
					times[int(round(float(kf["t"])))] = true
			for time_ms in times.keys():
				var ev := UnitRig.evaluate(unit_id, state, float(time_ms))
				var parts: Dictionary = ev["parts"]
				for name in rects.keys():
					var r: Vector4 = rects[name]
					var xf: Transform2D = parts[name]["transform"]
					for corner in [
						Vector2(r.x, r.y),
						Vector2(r.x + r.z, r.y),
						Vector2(r.x, r.y + r.w),
						Vector2(r.x + r.z, r.y + r.w),
					]:
						var v: Vector2 = xf * (corner as Vector2)
						var cand := [-v.x, -v.y, v.x - 256.0, v.y - 256.0]
						for i in 4:
							if cand[i] > worst[i]:
								worst[i] = cand[i]
								who[i] = "%s@%d" % [name, time_ms]
			var dirs := ["L", "T", "R", "B"]
			for i in 4:
				assert_true(
					worst[i] <= float(limits[i]) + 0.05,
					(
						"%s/%s bleed %s %.1f <= %.0f (%s)"
						% [unit_id, state, dirs[i], worst[i], limits[i], who[i]]
					)
				)


func test_sample_four_anim_json_unchanged() -> void:
	for unit_id in SAMPLE_UNITS:
		var path := "%s/%s.json" % [ANIM_DIR, unit_id]
		assert_true(FileAccess.file_exists(path), "%s 样板文件仍在" % unit_id)
		assert_eq(FileAccess.get_sha256(path), SAMPLE_SHA[unit_id], "%s 样板 JSON 未被改动" % unit_id)
	assert_eq(_new_units().size(), 20, "新棋子的数量为 20")
