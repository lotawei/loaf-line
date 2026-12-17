extends GutTest

## 分件签名动作解释器（UnitRig / unit_anim/1）：
##   数据加载与坏数据回退、t=0 静帧=静止值、idle 循环、one-shot 回 idle、faint hold、
##   层级变换与 alpha 连乘、10 种 ease、4 只五态关键时间点 pose、bleed 预算、
##   BattleFx / UnitCard 接入（4 只走 rig，其余走 UnitMotion，互不双动）。

const RIG_UNITS := ["otter_towel", "corgi_wiggle", "snore_cotton", "whale_float"]
const RUN_DEMO := preload("res://view/run_demo.tscn")
const BLEED_LIMITS := {
	"idle": [12.0, 6.0, 12.0, 4.0],
	"faint": [40.0, 24.0, 40.0, 16.0],
	"attack": [40.0, 24.0, 40.0, 16.0],
	"skill": [40.0, 24.0, 40.0, 16.0],
	"hit": [40.0, 24.0, 40.0, 16.0],
}
const TOL := 0.002


func _sprite(unit_id: String) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.size = Vector2(104, 104)
	sprite.texture = UnitArtFlat.load_composite(unit_id)
	add_child_autofree(sprite)
	return sprite


func _part(unit_id: String, state: String, t_ms: float, part: String) -> Dictionary:
	var ev := UnitRig.evaluate(unit_id, state, t_ms)
	if ev.is_empty():
		return {}
	var parts: Dictionary = ev.get("parts", {})
	return parts.get(part, {})


func _assert_rot(unit_id: String, state: String, t_ms: float, part: String, deg: float) -> void:
	var p := _part(unit_id, state, t_ms, part)
	assert_almost_eq(
		float(p.get("rot", 999.0)), deg, 0.05, "%s/%s@%d %s.rot" % [unit_id, state, int(t_ms), part]
	)


func _assert_scale(
	unit_id: String, state: String, t_ms: float, part: String, sx: float, sy: float
) -> void:
	var p := _part(unit_id, state, t_ms, part)
	var sc: Vector2 = p.get("scale", Vector2(999, 999))
	assert_almost_eq(sc.x, sx, 0.005, "%s/%s@%d %s.scale.x" % [unit_id, state, int(t_ms), part])
	assert_almost_eq(sc.y, sy, 0.005, "%s/%s@%d %s.scale.y" % [unit_id, state, int(t_ms), part])


func test_four_anim_files_load_and_bad_or_missing_data_falls_back() -> void:
	for unit_id in RIG_UNITS:
		assert_true(UnitRig.has_anim(unit_id), "%s 应能加载 unit_anim/1" % unit_id)
		var data := UnitRig.anim_data(unit_id)
		assert_eq(str(data.get("schema", "")), "unit_anim/1", "%s schema" % unit_id)
		assert_true(UnitRig.is_valid_anim(unit_id, data), "%s 数据通过运行期校验" % unit_id)
		var sprite := _sprite(unit_id)
		var rig := UnitRig.attach(sprite, unit_id)
		assert_not_null(rig, "%s 挂 rig" % unit_id)
		if rig != null:
			assert_eq(rig.name, UnitRig.NODE_NAME, "rig 挂在 Sprite 子节点路径")
			assert_true(rig.get_parent() == sprite)
			assert_false(rig.clip_contents, "rig 容器绝不裁切")
			assert_false(rig.is_processing(), "rig 不走 _process（由 BattleFx.advance 推进）")
			assert_true(UnitRig.attach(sprite, unit_id) == rig, "重复挂载幂等复用")
	# 缺失 / 未知 / schema 不对 / 未知部件 → 回退（不报错）
	assert_false(UnitRig.has_anim("alpaca_scarf"), "没有 anim 数据的单位回退 UnitMotion")
	assert_null(UnitRig.attach(_sprite("alpaca_scarf"), "alpaca_scarf"))
	assert_null(UnitRig.attach(null, "otter_towel"))
	assert_false(UnitRig.is_valid_anim("otter_towel", {}), "空数据拒收")
	var bad_schema: Dictionary = UnitRig.anim_data("otter_towel")
	bad_schema["schema"] = "unit_anim/2"
	assert_false(UnitRig.is_valid_anim("otter_towel", bad_schema), "schema 不符拒收")
	var bad_part: Dictionary = UnitRig.anim_data("otter_towel")
	(bad_part["rig"]["parts"] as Dictionary)["no_such_part"] = {
		"parent": "root", "pivot": [1, 1], "z": 99
	}
	assert_false(UnitRig.is_valid_anim("otter_towel", bad_part), "未知部件拒收")
	var bad_track: Dictionary = UnitRig.anim_data("otter_towel")
	(bad_track["states"]["idle"]["tracks"] as Dictionary)["ghost"] = [{"t": 0, "rot": 0}]
	assert_false(UnitRig.is_valid_anim("otter_towel", bad_track), "轨道引用未知部件拒收")
	var bad_ease: Dictionary = UnitRig.anim_data("corgi_wiggle")
	bad_ease["states"]["idle"]["tracks"]["tail"][1]["ease"] = "wobble"
	assert_false(UnitRig.is_valid_anim("corgi_wiggle", bad_ease), "未知 ease 拒收")
	# 回退路径上旧 UnitMotion 仍可用
	var plain := _sprite("hamster_cheek")
	var motion := UnitMotion.attach(plain)
	assert_not_null(motion)
	assert_true(motion.play(UnitMotion.STATE_ATTACK))
	motion.advance(0.0)
	assert_almost_eq(plain.scale.x, 1.12, 0.001, "无 anim 的棋子继续走旧 UnitMotion 挤压")


func test_t0_is_rest_and_matches_static_composite() -> void:
	for unit_id in RIG_UNITS:
		var ev := UnitRig.evaluate(unit_id, "idle", 0.0)
		assert_false(ev.is_empty())
		var parts: Dictionary = ev["parts"]
		for name in parts.keys():
			if name == "root":
				continue
			var p: Dictionary = parts[name]
			var expect_alpha := 0.0 if (unit_id == "corgi_wiggle" and name == "mouth_open") else 1.0
			assert_almost_eq(float(p["rot"]), 0.0, TOL, "%s/%s t=0 rot=0" % [unit_id, name])
			assert_almost_eq(float(p["dx"]), 0.0, TOL, "%s/%s t=0 dx=0" % [unit_id, name])
			assert_almost_eq(float(p["dy"]), 0.0, TOL, "%s/%s t=0 dy=0" % [unit_id, name])
			var sc: Vector2 = p["scale"]
			assert_almost_eq(sc.x, 1.0, TOL, "%s/%s t=0 scale.x=1" % [unit_id, name])
			assert_almost_eq(sc.y, 1.0, TOL, "%s/%s t=0 scale.y=1" % [unit_id, name])
			assert_almost_eq(
				float(p["alpha"]), expect_alpha, TOL, "%s/%s t=0 alpha=default" % [unit_id, name]
			)
			var xf: Transform2D = p["transform"]
			assert_almost_eq(xf.origin.x, 0.0, TOL, "%s/%s t=0 合成图位置 x" % [unit_id, name])
			assert_almost_eq(xf.origin.y, 0.0, TOL, "%s/%s t=0 合成图位置 y" % [unit_id, name])
			assert_almost_eq(xf.x.x, 1.0, TOL, "%s/%s t=0 矩阵单位阵" % [unit_id, name])
			assert_almost_eq(xf.y.y, 1.0, TOL, "%s/%s t=0 矩阵单位阵" % [unit_id, name])
		# 节点 reset 后当前帧即 rest
		var sprite := _sprite(unit_id)
		var rig := UnitRig.attach(sprite, unit_id)
		assert_not_null(rig)
		if rig == null:
			continue
		rig.reset()
		var snap: Dictionary = rig.snapshot()
		assert_false(snap.is_empty(), "reset 必须立刻写 rest 帧（暂停/截屏可采）")
		assert_eq(rig.state(), UnitRig.STATE_IDLE)
		assert_almost_eq(rig.elapsed_ms(), 0.0, 0.001)


func test_idle_loops_and_one_shot_returns_to_idle() -> void:
	for spec in [
		["otter_towel", 2600.0],
		["corgi_wiggle", 1200.0],
		["snore_cotton", 3000.0],
		["whale_float", 3600.0]
	]:
		var unit_id: String = spec[0]
		var period: float = spec[1]
		var p1 := _part(unit_id, "idle", 0.25 * period, "root")
		var p2 := _part(unit_id, "idle", 0.25 * period + period, "root")
		var s1: Vector2 = p1["scale"] as Vector2
		var s2: Vector2 = p2["scale"] as Vector2
		assert_almost_eq(s1.x, s2.x, 0.0001, "%s idle 取模回绕 (x)" % unit_id)
		assert_almost_eq(s1.y, s2.y, 0.0001, "%s idle 取模回绕 (y)" % unit_id)
	var sprite := _sprite("otter_towel")
	var rig := UnitRig.attach(sprite, "otter_towel")
	assert_not_null(rig)
	rig.reset()
	rig.advance(1300.0)
	assert_almost_eq(rig.elapsed_ms(), 1300.0, 0.01)
	rig.advance(2600.0)
	assert_almost_eq(rig.elapsed_ms(), 1300.0, 0.01, "idle 循环取模")
	assert_true(rig.play(UnitRig.STATE_ATTACK), "attack 可播")
	assert_false(rig.play(UnitRig.STATE_ATTACK), "同状态重复喊不重启")
	assert_true(rig.play(UnitRig.STATE_ATTACK, true), "force 才重启")
	rig.advance(459.0)
	assert_eq(rig.state(), UnitRig.STATE_ATTACK, "未到时长仍在 attack")
	rig.advance(1.0)
	assert_eq(rig.state(), UnitRig.STATE_IDLE, "one-shot 播完回 idle")
	assert_almost_eq(rig.elapsed_ms(), 0.0, 0.001, "回 idle t=0")
	var snap := rig.snapshot()
	var body: Dictionary = (snap["parts"] as Dictionary)["body"]
	assert_almost_eq(float(body["rot"]), 0.0, TOL, "回 idle t=0 无残留姿态")
	assert_false(rig.play(&"unknown"), "未知状态不接收")
	assert_false(rig.settled(), "one-shot 回 idle 不算 hold settled")
	## 任意状态可直接打断：从新状态 t=0（rest 抬头）起播，不残留半空姿势
	assert_true(rig.play(UnitRig.STATE_SKILL, true))
	rig.advance(200.0)
	assert_almost_eq(rig.elapsed_ms(), 200.0, 0.01)
	assert_true(rig.play(UnitRig.STATE_HIT))
	assert_eq(rig.state(), UnitRig.STATE_HIT, "skill 中可被 hit 打断")
	assert_almost_eq(rig.elapsed_ms(), 0.0, 0.001, "打断从新状态 t=0 起播")


func test_faint_holds_last_frame_and_releases() -> void:
	var sprite := _sprite("otter_towel")
	var rig := UnitRig.attach(sprite, "otter_towel")
	assert_not_null(rig)
	rig.play(UnitRig.STATE_FAINT)
	rig.advance(519.0)
	assert_false(rig.is_holding(), "未到 520ms 不 hold")
	rig.advance(1.0)
	assert_eq(rig.state(), UnitRig.STATE_FAINT, "faint 停末帧不回 idle")
	assert_true(rig.is_holding())
	assert_true(rig.settled())
	assert_almost_eq(rig.elapsed_ms(), 520.0, 0.001)
	var held := rig.snapshot()
	var root: Dictionary = (held["parts"] as Dictionary)["root"]
	assert_almost_eq(float(root["alpha"]), 0.58, TOL, "faint 末帧根 alpha 0.58")
	assert_almost_eq(float(root["global_alpha"]), 0.58, TOL)
	assert_almost_eq(float(root["rot"]), -8.0, 0.05, "faint 末帧根旋转 -8°")
	rig.advance(2000.0)
	assert_true(rig.is_holding())
	assert_almost_eq(rig.elapsed_ms(), 520.0, 0.001, "hold 后不再前进")
	var held2 := rig.snapshot()
	var root2: Dictionary = (held2["parts"] as Dictionary)["root"]
	assert_almost_eq(float(root2["rot"]), -8.0, 0.05, "hold 末帧保持")
	assert_true(rig.play(UnitRig.STATE_IDLE), "faint hold 后可切回 idle")
	rig.reset()
	assert_eq(rig.state(), UnitRig.STATE_IDLE)
	assert_false(rig.is_holding())
	var root3: Dictionary = (rig.snapshot()["parts"] as Dictionary)["root"]
	assert_almost_eq(float(root3["alpha"]), 1.0, TOL, "reset 收回 rest")
	assert_almost_eq(float(root3["rot"]), 0.0, TOL)


func test_hierarchy_parent_rotation_and_alpha_multiply() -> void:
	## parent 旋转带动子件：head 的 global = body_global · head_local；alpha 沿链相乘。
	var ev := UnitRig.evaluate("corgi_wiggle", "skill", 340.0)
	var parts: Dictionary = ev["parts"]
	var body: Dictionary = parts["body"]
	var head: Dictionary = parts["head"]
	var head_xf: Transform2D = head["transform"]
	var body_xf: Transform2D = body["transform"]
	var meta := UnitArtFlat.unit_meta("corgi_wiggle")
	var head_pivot := Vector2.ZERO
	for pv in meta["parts"]:
		if str(pv["name"]) == "head":
			head_pivot = Vector2(float(pv["pivot"][0]), float(pv["pivot"][1]))
	var local_expected := (
		Transform2D(deg_to_rad(-13.0), Vector2.ONE, 0.0, head_pivot + Vector2(-9.0, 0.0))
		* Transform2D(0.0, Vector2.ONE, 0.0, -head_pivot)
	)
	var expected: Transform2D = body_xf * local_expected
	assert_almost_eq(head_xf.origin.x, expected.origin.x, 0.01, "子件受 parent 旋转/位移带动 x")
	assert_almost_eq(head_xf.origin.y, expected.origin.y, 0.01, "子件受 parent 旋转/位移带动 y")
	assert_almost_eq(head_xf.x.x, expected.x.x, 0.005, "子件全局矩阵 = parent · local")
	assert_almost_eq(head_xf.y.y, expected.y.y, 0.005, "子件全局矩阵 = parent · local")
	assert_almost_eq(
		rad_to_deg(head_xf.get_rotation()),
		rad_to_deg(expected.get_rotation()),
		0.05,
		"body 旋转 + 局部旋转 + 非均匀缩放合成 = 预期 global 旋转"
	)
	## alpha 连乘：faint root 0.58 × mouth_open 0.85
	var faint := UnitRig.evaluate("corgi_wiggle", "faint", 560.0)
	var fp: Dictionary = faint["parts"]
	assert_almost_eq(float(fp["root"]["global_alpha"]), 0.58, TOL)
	assert_almost_eq(float(fp["mouth_open"]["global_alpha"]), 0.58 * 0.85, 0.005, "alpha 沿链相乘")
	assert_almost_eq(float(fp["head"]["global_alpha"]), 0.58, TOL, "中间件 alpha 1 × root 0.58")
	var idle := UnitRig.evaluate("corgi_wiggle", "idle", 0.0)
	assert_almost_eq(
		float(idle["parts"]["mouth_open"]["global_alpha"]), 0.0, TOL, "default_alpha=0 永不显示"
	)
	var atk := UnitRig.evaluate("corgi_wiggle", "attack", 160.0)
	assert_almost_eq(float(atk["parts"]["mouth_open"]["global_alpha"]), 1.0, TOL, "attack 张嘴到 1")


func test_easing_closed_set_and_arrival_segment() -> void:
	var cases := {
		"linear": [[0.0, 0.0], [0.5, 0.5], [1.0, 1.0]],
		"in_quad": [[0.5, 0.25]],
		"out_quad": [[0.5, 0.75]],
		"in_out_quad": [[0.25, 0.125], [0.75, 0.875]],
		"in_cubic": [[0.5, 0.125]],
		"out_cubic": [[0.5, 0.875]],
		"in_out_cubic": [[0.25, 0.0625], [0.75, 0.9375]],
		"in_out_sine": [[0.5, 0.5], [0.25, 0.1464466]],
		"hold": [[0.0, 0.0], [0.5, 0.0], [0.99, 0.0]],
	}
	for ez in cases.keys():
		assert_true(UnitRig.EASE_NAMES.has(ez), "ease 闭集包含 %s" % ez)
		for pair in cases[ez]:
			var got := UnitRig.ease_value(str(ez), float(pair[0]))
			assert_almost_eq(got, float(pair[1]), 0.001, "%s(%s)" % [ez, str(pair[0])])
	var bo := UnitRig.ease_value("back_out", 0.5)
	assert_almost_eq(
		bo, 1.0 + 2.70158 * pow(-0.5, 3.0) + 1.70158 * pow(-0.5, 2.0), 0.0001, "back_out 公式"
	)
	assert_almost_eq(UnitRig.ease_value("back_out", 1.0), 1.0, 0.0001)
	## ease 只作用于到达该关键帧的段：otter attack root.dy 0→90 (out_quad) → 4（Phase 1.5：2→4）
	var p0 := _part("otter_towel", "attack", 0.0, "root")
	var p45 := _part("otter_towel", "attack", 45.0, "root")
	var p90 := _part("otter_towel", "attack", 90.0, "root")
	assert_almost_eq(float(p0["dy"]), 0.0, TOL)
	assert_almost_eq(float(p45["dy"]), 4.0 * 0.75, 0.01, "out_quad 半程 = 0.75×目标")
	assert_almost_eq(float(p90["dy"]), 4.0, 0.01, "到关键帧命中目标值")
	## 稀疏通道：某帧只写 dy 时，rot/scale 沿各自上一关键帧值
	var arm := _part("otter_towel", "attack", 170.0, "arm_r")
	assert_almost_eq(float(arm["rot"]), -90.0, 0.05)
	var prop := _part("otter_towel", "attack", 170.0, "prop")
	assert_almost_eq(float(prop["rot"]), 8.0, 0.05)
	assert_almost_eq(float(prop["dx"]), -10.0, 0.05)
	_assert_scale("otter_towel", "attack", 170.0, "prop", 1.0, 1.06)


func test_key_pose_targets_otter_and_corgi() -> void:
	# otter attack / skill / hit / faint
	_assert_rot("otter_towel", "attack", 170.0, "body", 11.0)
	_assert_rot("otter_towel", "attack", 170.0, "arm_r", -90.0)
	_assert_rot("otter_towel", "attack", 90.0, "arm_r", -34.0)
	_assert_rot("otter_towel", "attack", 300.0, "arm_r", -40.0)
	_assert_rot("otter_towel", "skill", 280.0, "body", -9.0)
	_assert_scale("otter_towel", "skill", 280.0, "body", 1.03, 0.96)
	_assert_rot("otter_towel", "skill", 280.0, "arm_r", -34.0)
	_assert_rot("otter_towel", "skill", 400.0, "arm_r", -90.0)
	_assert_rot("otter_towel", "skill", 520.0, "arm_r", -70.0)
	var prop400 := _part("otter_towel", "skill", 400.0, "prop")
	assert_almost_eq(float(prop400["dx"]), 10.0, 0.05, "skill 第一甩毛巾右移")
	var prop520 := _part("otter_towel", "skill", 520.0, "prop")
	assert_almost_eq(float(prop520["dx"]), -8.0, 0.05, "skill 第二甩毛巾回左")
	_assert_rot("otter_towel", "hit", 70.0, "head", -20.0)
	_assert_rot("otter_towel", "hit", 70.0, "arm_l", 56.0)
	_assert_rot("otter_towel", "hit", 70.0, "arm_r", -68.0)
	_assert_scale("otter_towel", "hit", 70.0, "body", 1.18, 0.84)
	var otter_root_atk := _part("otter_towel", "attack", 170.0, "root")
	assert_almost_eq(float(otter_root_atk["dx"]), 9.0, 0.05, "Phase 1.5：普攻根位前推 dx+9")
	var otter_root_hit := _part("otter_towel", "hit", 70.0, "root")
	assert_almost_eq(float(otter_root_hit["dx"]), 10.0, 0.05, "Phase 1.5：受击根位后挫 dx+10")
	_assert_rot("otter_towel", "faint", 520.0, "root", -8.0)
	_assert_scale("otter_towel", "faint", 520.0, "root", 1.04, 0.88)
	_assert_rot("otter_towel", "faint", 520.0, "head", -26.0)
	# corgi idle / attack / skill / hit / faint
	_assert_rot("corgi_wiggle", "idle", 150.0, "tail", -34.0)
	_assert_rot("corgi_wiggle", "idle", 450.0, "tail", 20.0)
	_assert_rot("corgi_wiggle", "idle", 150.0, "body", -5.0)
	_assert_rot("corgi_wiggle", "idle", 150.0, "head", 3.0)
	_assert_rot("corgi_wiggle", "attack", 80.0, "ear_l", 6.0)
	_assert_rot("corgi_wiggle", "attack", 160.0, "head", -11.0)
	var head160 := _part("corgi_wiggle", "attack", 160.0, "head")
	assert_almost_eq(float(head160["dy"]), -7.0, 0.05, "corgi attack 头前顶（Phase 1.5：−5→−7）")
	var corgi_root_atk := _part("corgi_wiggle", "attack", 160.0, "root")
	assert_almost_eq(float(corgi_root_atk["dx"]), 6.0, 0.05, "corgi attack 根前推 dx+6")
	_assert_scale("corgi_wiggle", "attack", 80.0, "body", 1.10, 0.82)
	_assert_scale("corgi_wiggle", "attack", 160.0, "body", 0.90, 1.04)
	var mouth := _part("corgi_wiggle", "attack", 160.0, "mouth_open")
	assert_almost_eq(float(mouth["alpha"]), 1.0, TOL, "attack 张嘴")
	_assert_rot("corgi_wiggle", "skill", 180.0, "head", -16.0)
	var head_skill := _part("corgi_wiggle", "skill", 180.0, "head")
	assert_almost_eq(float(head_skill["dx"]), -11.0, 0.05, "corgi skill 头左移 11")
	_assert_scale("corgi_wiggle", "skill", 180.0, "ear_l", 1.0, 1.2)
	_assert_rot("corgi_wiggle", "skill", 260.0, "tail", -42.0)
	_assert_rot("corgi_wiggle", "skill", 340.0, "tail", -14.0)
	_assert_scale("corgi_wiggle", "skill", 180.0, "tail", 1.18, 1.18)
	_assert_scale("corgi_wiggle", "hit", 60.0, "body", 1.18, 0.84)
	var corgi_root_hit := _part("corgi_wiggle", "hit", 60.0, "root")
	assert_almost_eq(absf(float(corgi_root_hit["dx"])), 10.0, 0.05, "Phase 1.5：受击根位后挫 |dx| 10")
	var mouth_hit := _part("corgi_wiggle", "hit", 100.0, "mouth_open")
	assert_almost_eq(float(mouth_hit["alpha"]), 0.9, 0.01, "hit 叫一声 mouth_open 0.9")
	_assert_scale("corgi_wiggle", "faint", 560.0, "root", 1.06, 0.86)
	var mouth_faint := _part("corgi_wiggle", "faint", 560.0, "mouth_open")
	assert_almost_eq(float(mouth_faint["alpha"]), 0.85, 0.01, "faint 吐舌保持")


func test_key_pose_targets_snore_and_whale_and_attack_skill_distinct() -> void:
	# snore attack / skill / hit / faint
	var arm17 := _part("snore_cotton", "attack", 170.0, "arm_r")
	assert_almost_eq(float(arm17["rot"]), -32.0, 0.05, "snore 抬爪 rot")
	assert_almost_eq(float(arm17["dx"]), 20.0, 0.05, "snore 抬爪 dx（Phase 1.5：14→20）")
	assert_almost_eq(float(arm17["dy"]), -24.0, 0.05, "snore 抬爪 dy（Phase 1.5：−16→−24）")
	var arm25 := _part("snore_cotton", "attack", 250.0, "arm_r")
	assert_almost_eq(float(arm25["dx"]), 22.0, 0.05)
	assert_almost_eq(float(arm25["dy"]), -26.0, 0.05)
	var arm34 := _part("snore_cotton", "attack", 340.0, "arm_r")
	assert_almost_eq(float(arm34["rot"]), 34.0, 0.05, "snore 拍下 rot")
	assert_almost_eq(float(arm34["dx"]), -16.0, 0.05, "snore 拍下 dx")
	_assert_scale("snore_cotton", "attack", 340.0, "arm_r", 1.25, 1.25)
	_assert_scale("snore_cotton", "skill", 340.0, "body", 0.84, 1.15)
	_assert_scale("snore_cotton", "skill", 340.0, "face", 1.10, 1.32)
	_assert_rot("snore_cotton", "skill", 340.0, "face", -20.0)
	_assert_rot("snore_cotton", "skill", 340.0, "ear_l", -46.0)
	_assert_rot("snore_cotton", "skill", 340.0, "ear_r", 46.0)
	var sn_arm_l := _part("snore_cotton", "skill", 340.0, "arm_l")
	assert_almost_eq(float(sn_arm_l["rot"]), 46.0, 0.05, "snore 双爪高举")
	assert_almost_eq(float(sn_arm_l["dy"]), -28.0, 0.05)
	assert_almost_eq(float(sn_arm_l["dx"]), -14.0, 0.05)
	var sn_arm_r := _part("snore_cotton", "skill", 340.0, "arm_r")
	assert_almost_eq(float(sn_arm_r["rot"]), -46.0, 0.05)
	assert_almost_eq(float(sn_arm_r["dy"]), -28.0, 0.05)
	assert_almost_eq(float(sn_arm_r["dx"]), 14.0, 0.05)
	var zz460 := _part("snore_cotton", "skill", 460.0, "fx_zz")
	assert_almost_eq(float(zz460["alpha"]), 0.45, 0.01, "Zz 460ms 被吹斜淡出中")
	assert_almost_eq((zz460["scale"] as Vector2).x, 1.18, 0.005)
	var zz := _part("snore_cotton", "skill", 560.0, "fx_zz")
	assert_almost_eq(float(zz["alpha"]), 0.0, TOL, "Zz 被吹飞淡到 0")
	assert_almost_eq((zz["scale"] as Vector2).x, 1.30, 0.005, "Zz 吹飞放大")
	assert_almost_eq(float(zz["dx"]), 14.0, 0.05, "Zz 向右吹飞")
	_assert_scale("snore_cotton", "hit", 70.0, "body", 1.18, 0.84)
	var snore_root_hit := _part("snore_cotton", "hit", 70.0, "root")
	assert_almost_eq(float(snore_root_hit["dx"]), 11.0, 0.05, "Phase 1.5：受击根位后挫 dx+11")
	_assert_rot("snore_cotton", "faint", 680.0, "root", 8.0)
	var zz_faint := _part("snore_cotton", "faint", 300.0, "fx_zz")
	assert_almost_eq(float(zz_faint["alpha"]), 0.0, TOL, "faint Zz 熄灭")
	# whale attack vs skill
	_assert_scale("whale_float", "attack", 170.0, "body", 0.96, 1.06)
	_assert_scale("whale_float", "attack", 300.0, "body", 1.16, 0.74)
	_assert_scale("whale_float", "attack", 300.0, "cushion", 1.20, 0.52)
	_assert_scale("whale_float", "attack", 400.0, "body", 0.93, 1.08)
	_assert_rot("whale_float", "attack", 170.0, "arm_l", 42.0)
	_assert_rot("whale_float", "attack", 300.0, "arm_l", 0.0)
	var spout_atk := _part("whale_float", "attack", 300.0, "spout")
	assert_almost_eq((spout_atk["scale"] as Vector2).y, 0.66, 0.005)
	var whale_root_atk := _part("whale_float", "attack", 300.0, "root")
	assert_almost_eq(float(whale_root_atk["dy"]), 8.0, 0.05, "Phase 1.5：鲸鱼下砸根 dy +8")
	_assert_scale("whale_float", "skill", 420.0, "body", 1.20, 0.68)
	_assert_scale("whale_float", "skill", 420.0, "cushion", 1.22, 0.60)
	var sk_arm := _part("whale_float", "skill", 420.0, "arm_l")
	assert_almost_eq(float(sk_arm["rot"]), 38.0, 0.05, "skill 鳍摊开")
	assert_almost_eq(float(sk_arm["dy"]), 7.0, 0.05)
	var spout_skill := _part("whale_float", "skill", 420.0, "spout")
	assert_almost_eq((spout_skill["scale"] as Vector2).y, 0.52, 0.005, "skill 喷水更低")
	assert_almost_eq(float(spout_skill["alpha"]), 0.7, 0.01)
	_assert_scale("whale_float", "skill", 900.0, "body", 1.20, 0.68)
	assert_almost_eq(float(_part("whale_float", "skill", 900.0, "body")["dy"]), 8.0, 0.05)
	## 攻击与技能静帧必须拉开：skill 更扁更长、鳍摊更开、喷水更低
	var atk_body: Vector2 = _part("whale_float", "attack", 300.0, "body")["scale"]
	var sk_body: Vector2 = _part("whale_float", "skill", 420.0, "body")["scale"]
	assert_gt(sk_body.x, atk_body.x, "skill 更宽")
	assert_lt(sk_body.y, atk_body.y, "skill 更扁")
	assert_gt(
		float(_part("whale_float", "skill", 420.0, "arm_l")["rot"]),
		float(_part("whale_float", "attack", 300.0, "arm_l")["rot"]),
		"skill 鳍比 attack 砸落时摊得更开"
	)
	assert_lt(
		float((spout_skill["scale"] as Vector2).y),
		float((spout_atk["scale"] as Vector2).y),
		"skill 喷水比 attack 更低"
	)
	# whale hit / faint
	var wh_root := _part("whale_float", "hit", 70.0, "root")
	assert_almost_eq(float(wh_root["dx"]), 12.0, 0.05, "Phase 1.5：受击根位后挫 3→12")
	assert_almost_eq(float(wh_root["dy"]), 4.0, 0.05)
	_assert_scale("whale_float", "hit", 70.0, "body", 1.18, 0.84)
	_assert_rot("whale_float", "faint", 760.0, "root", -4.0)
	_assert_scale("whale_float", "faint", 500.0, "body", 1.14, 0.78)


func test_phases_cues_are_read_only_hooks() -> void:
	var sprite := _sprite("otter_towel")
	var rig := UnitRig.attach(sprite, "otter_towel")
	assert_not_null(rig)
	assert_true(rig.phases().is_empty(), "idle 没有 phases")
	rig.play(UnitRig.STATE_SKILL)
	assert_eq(rig.phases().size(), 4, "otter skill 四段 phases")
	assert_eq(str(rig.phases()[0]["name"]), "windup")
	assert_eq(rig.cues().size(), 2, "otter skill 两个 cues")
	assert_eq(str(rig.cues()[0]["id"]), "release")
	rig.play(UnitRig.STATE_ATTACK)
	assert_eq(rig.cues().size(), 1)
	assert_eq(str(rig.cues()[0]["id"]), "swing")


func test_speed_scale_and_paused_determinism() -> void:
	var sprite := _sprite("otter_towel")
	var rig := UnitRig.attach(sprite, "otter_towel")
	assert_not_null(rig)
	rig.play(UnitRig.STATE_ATTACK)
	rig.set_speed(2.0)
	rig.advance(100.0)
	assert_almost_eq(rig.elapsed_ms(), 200.0, 0.01, "set_speed 倍率作用在毫秒时间轴")
	var snap_rig := rig.snapshot()
	var snap_eval := UnitRig.evaluate("otter_towel", "attack", 200.0)
	var arm_a: Dictionary = (snap_rig["parts"] as Dictionary)["arm_r"]
	var arm_b: Dictionary = (snap_eval["parts"] as Dictionary)["arm_r"]
	assert_almost_eq(float(arm_a["rot"]), float(arm_b["rot"]), 0.01, "实例 pose 与纯函数一致")
	get_tree().paused = true
	rig.advance(500.0)
	assert_almost_eq(rig.elapsed_ms(), 200.0, 0.001, "SceneTree.paused 时不推进（截屏定格）")
	var snap_paused := rig.snapshot()
	var arm_c: Dictionary = (snap_paused["parts"] as Dictionary)["arm_r"]
	assert_almost_eq(float(arm_c["rot"]), float(arm_a["rot"]), 0.001)
	get_tree().paused = false
	rig.reset()
	assert_almost_eq(rig.elapsed_ms(), 0.0, 0.001)
	var root: Dictionary = (rig.snapshot()["parts"] as Dictionary)["root"]
	assert_almost_eq(float(root["rot"]), 0.0, TOL, "reset 立即回 rest")


func _sample_times(unit_id: String, state: String) -> Array:
	var data := UnitRig.anim_data(unit_id)
	var st: Dictionary = data["states"][state]
	var dur := float(st.get("period_ms" if bool(st.get("loop", false)) else "duration_ms", 0.0))
	var times := {}
	var t := 0.0
	while t <= dur:
		times[int(round(t))] = true
		t += 20.0
	for kfs in (st["tracks"] as Dictionary).values():
		for kf in kfs:
			times[int(round(float(kf["t"])))] = true
	var out: Array = times.keys()
	out.sort()
	return out


func test_bleed_stays_within_budget_for_all_four_units() -> void:
	for unit_id in RIG_UNITS:
		var meta := UnitArtFlat.unit_meta(unit_id)
		var rects := {}
		for pv in meta["parts"]:
			rects[str(pv["name"])] = Vector4(
				float(pv["x"]), float(pv["y"]), float(pv["w"]), float(pv["h"])
			)
		for state in ["idle", "attack", "skill", "hit", "faint"]:
			var limits: Array = BLEED_LIMITS[state]
			var worst := [-1e9, -1e9, -1e9, -1e9]
			var who := ["", "", "", ""]
			for time_ms in _sample_times(unit_id, state):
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
						"%s/%s bleed %s %.1f ≤ %.0f (%s)"
						% [unit_id, state, dirs[i], worst[i], limits[i], who[i]]
					)
				)


func _boot_battle() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	var lineup := [
		["otter_towel", Board.Slot.FRONT_LEFT],
		["corgi_wiggle", Board.Slot.FRONT_RIGHT],
		["snore_cotton", Board.Slot.BACK_LEFT],
		["whale_float", Board.Slot.BACK_MIDDLE],
		["hamster_cheek", Board.Slot.BACK_RIGHT],
	]
	for entry in lineup:
		run.debug("add_bench", {"unit_id": str(entry[0]), "star": 1})
	for i in lineup.size():
		run.place_from_bench(0, int(lineup[i][1]))
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	demo._playing = false
	return demo


func test_battle_fx_routes_four_to_rig_and_keeps_motion_for_others() -> void:
	var demo := _boot_battle()
	await get_tree().process_frame
	var slots := [
		Board.Slot.FRONT_LEFT,
		Board.Slot.FRONT_RIGHT,
		Board.Slot.BACK_LEFT,
		Board.Slot.BACK_MIDDLE,
		Board.Slot.BACK_RIGHT,
	]
	for slot in slots:
		var panel: PanelContainer = demo._player_slots[slot]
		var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
		var key := "%d:%d" % [Battle.Side.PLAYER, slot]
		var rig: UnitRig = demo._fx.rigs.get(key, null)
		assert_not_null(rig, "slot %d 应挂 rig（%s）" % [slot, key])
		assert_true(UnitRig.of(sprite) == rig, "rig 节点路径 VBoxContainer/Sprite/Rig")
		var motion := UnitMotion.of(sprite)
		assert_not_null(motion, "旧 Motion 节点保留（兼容路径）")
		if motion != null:
			assert_true(motion._suspended, "有 rig 时旧 UnitMotion 挂起，不双动")
		assert_almost_eq(sprite.self_modulate.a, 0.0, 0.001, "底图合成图隐藏，由 rig 分件自绘")
		assert_eq(sprite.scale, Vector2.ONE, "rig 不写 Sprite 缩放")
		assert_eq(sprite.rotation_degrees, 0.0, "rig 不写 Sprite 旋转")
	# pool_24 全量接入后：第五格（hamster_cheek）也走 rig；无 anim 单位的 UnitMotion 回退
	# 路径由 test_four_anim_files_load_and_bad_or_missing_data_falls_back 用 alpaca_scarf 覆盖。
	var plain_slot: int = Board.Slot.BACK_RIGHT
	var plain_panel: PanelContainer = demo._player_slots[plain_slot]
	var plain_sprite := plain_panel.get_node("VBoxContainer/Sprite") as TextureRect
	var plain_key := "%d:%d" % [Battle.Side.PLAYER, plain_slot]
	assert_not_null(demo._fx.rigs.get(plain_key, null), "hamster_cheek 有 anim 后也挂 rig")
	assert_almost_eq(plain_sprite.self_modulate.a, 0.0, 0.001, "rig 单位底图隐藏")
	assert_false(UnitRig.has_anim("alpaca_scarf"), "reserve 单位仍走 UnitMotion")
	assert_null(UnitRig.attach(_sprite("alpaca_scarf"), "alpaca_scarf"))
	# rig 单位：play / play_skill / advance / pause
	var otter_slot: int = Board.Slot.FRONT_LEFT
	var otter_panel: PanelContainer = demo._player_slots[otter_slot]
	var otter_sprite := otter_panel.get_node("VBoxContainer/Sprite") as TextureRect
	var otter_rig: UnitRig = demo._fx.rigs["%d:%d" % [Battle.Side.PLAYER, otter_slot]]
	assert_almost_eq(
		demo._fx.rigs["%d:%d" % [Battle.Side.PLAYER, otter_slot]].get_global_rect().size.x,
		otter_sprite.get_global_rect().size.x,
		0.5,
		"rig 与立绘框同尺寸"
	)
	demo._fx.play(Battle.Side.PLAYER, otter_slot, &"attack")
	assert_eq(otter_rig.state(), UnitRig.STATE_ATTACK)
	demo._fx.advance(0.1, 1.0)
	assert_almost_eq(otter_rig.elapsed_ms(), 100.0, 0.5, "advance(dt, speed) 按 ms 推进 rig")
	assert_eq(otter_sprite.scale, Vector2.ONE, "推进后 Sprite 变换仍不被 rig 写")
	demo._fx.play_skill(Battle.Side.PLAYER, otter_slot)
	assert_eq(otter_rig.state(), UnitRig.STATE_SKILL, "play_skill → rig skill")
	assert_almost_eq(otter_rig.elapsed_ms(), 0.0, 0.001)
	demo._fx.advance(0.05, 2.0)
	assert_almost_eq(otter_rig.elapsed_ms(), 100.0, 0.5, "速度倍率作用于 rig 时间轴")
	get_tree().paused = true
	demo._fx.advance(0.3, 1.0)
	assert_almost_eq(otter_rig.elapsed_ms(), 100.0, 0.001, "paused 不推进 rig")
	get_tree().paused = false
	# 战后姿态归零路径：reset_sprite 收 rig、恢复底图与 UnitMotion
	BattleFx.reset_card(otter_panel)
	assert_null(UnitRig.of(otter_sprite), "reset_card 释放 rig")
	assert_almost_eq(otter_sprite.self_modulate.a, 1.0, 0.001, "reset 后底图恢复显示")
	assert_eq(otter_sprite.scale, Vector2.ONE)
	var otter_motion := UnitMotion.of(otter_sprite)
	assert_not_null(otter_motion)
	if otter_motion != null:
		assert_false(otter_motion._suspended, "reset 后 UnitMotion 恢复")
		assert_eq(otter_motion.state(), UnitMotion.STATE_IDLE)
	demo.queue_free()
	await get_tree().process_frame
