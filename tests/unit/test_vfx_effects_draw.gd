extends GutTest

## vfx-effects-draw-extract 契约：VfxEffect 的旧硬编码绘制块（_draw_slash_arc / _draw_impact_burst /
## _draw_heal_rise / _draw_shield_ping / _draw_yawn_puff / _draw_belly_flop + _arc_points / _quad_point）
## 原样迁到 VfxEffectsDraw（view/vfx_effects_draw.gd），vfx_effects.gd 只留 _draw 分派 / 生命周期 /
## 配方驱动 / 受击反馈链与 8 个同名薄委托 + 常量别名。
## 画法是确定性命令流：同参数两次绘制命令逐项一致、逐 kind 命令数与命令种类固定、
## 几何 helper（_arc_points / _quad_point）给出固定基线点。

const EFFECT_SRC := "res://view/vfx_effects.gd"
const DRAW_SRC := "res://view/vfx_effects_draw.gd"
const FROM := Vector2(40, 60)
const TO := Vector2(300, 220)


## 假 VfxEffect 宿主：同名字段 + 记录型画布方法，headless 下也能比绘制命令。
class HostSpy:
	extends RefCounted

	var kind := "impact_burst"
	var from_pos := Vector2.ZERO
	var to_pos := Vector2.ZERO
	var cmds: Array = []
	var _phase := 0.0
	var _bits: Array[Vector3] = []

	func dir_to_target() -> Vector2:
		var delta := to_pos - from_pos
		if delta.length_squared() <= 0.0001:
			return Vector2.RIGHT.rotated(-PI * 0.25)
		return delta.normalized()

	func draw_line(
		a: Vector2, b: Vector2, color: Color, width: float = -1.0, aa: bool = false
	) -> void:
		cmds.append(["line", a, b, color, width, aa])

	func draw_arc(
		center: Vector2,
		radius: float,
		a0: float,
		a1: float,
		pts: int,
		color: Color,
		width: float = -1.0,
		aa: bool = false
	) -> void:
		cmds.append(["arc", center, radius, a0, a1, pts, color, width, aa])

	func draw_polyline(
		points: PackedVector2Array, color: Color, width: float = -1.0, aa: bool = false
	) -> void:
		cmds.append(["polyline", points, color, width, aa])

	func draw_circle(pos: Vector2, radius: float, color: Color) -> void:
		cmds.append(["circle", pos, radius, color])


func _spy(from: Vector2 = FROM, to: Vector2 = TO, phase: float = 1.234) -> HostSpy:
	var host := HostSpy.new()
	host.from_pos = from
	host.to_pos = to
	host._phase = phase
	for i in 8:
		host._bits.append(Vector3(-15.0 + i * 4.3, -5.0 + i * 1.7, 0.1 + i * 0.11))
	return host


func _draw(host: HostSpy, kind: String, t: float) -> Array:
	host.cmds.clear()
	match kind:
		"slash_arc":
			VfxEffectsDraw._draw_slash_arc(host, t)
		"impact_burst":
			VfxEffectsDraw._draw_impact_burst(host, t)
		"heal_rise":
			VfxEffectsDraw._draw_heal_rise(host, t)
		"shield_ping":
			VfxEffectsDraw._draw_shield_ping(host, t)
		"yawn_puff":
			VfxEffectsDraw._draw_yawn_puff(host, t)
		"belly_flop":
			VfxEffectsDraw._draw_belly_flop(host, t)
		_:
			fail_test("未知绘制函数 %s" % kind)
	return host.cmds


func _ops(cmds: Array) -> Array:
	var out: Array = []
	for cmd in cmds:
		out.append((cmd as Array)[0])
	return out


func test_draw_command_baseline_per_kind() -> void:
	var slash := _draw(_spy(), "slash_arc", 0.35)
	assert_eq(_ops(slash), ["polyline", "polyline", "polyline"], "刀弧 = 深底 + 暖橙 + 白高光三道折线")
	assert_eq(slash[0][2], Color(VfxEffectsDraw.COL_INK, 0.65 * 0.8), "第一道深底用 COL_INK × alpha*0.8")
	assert_eq(slash[0][3], 10.0, "深底宽 10")
	assert_eq(slash[1][2], Color(VfxEffectsDraw.COL_SPARK, 0.65), "第二道暖橙用 COL_SPARK × alpha")
	assert_eq(slash[2][2], Color(VfxEffectsDraw.COL_SLASH, 0.65 * 0.95), "第三道白高光 alpha*0.95")
	assert_eq(_ops(_draw(_spy(), "slash_arc", 0.0)), [], "t=0 时 head/tail 重合，不画")
	var impact := _draw(_spy(), "impact_burst", 0.35)
	assert_eq(impact.size(), 28, "星爆 = 12 射线×2 + 2 圈弧 + 2 个芯圆")
	assert_eq(_ops(impact).count("line"), 24, "射线 24 条")
	assert_eq(_ops(impact)[26], "circle", "倒数第二笔是深底芯圆")
	var first_line: Array = impact[0]
	assert_eq(
		[first_line[3], first_line[4], first_line[5]],
		[Color(VfxEffectsDraw.COL_INK, 0.65 * 0.8), 4.0, true],
		"射线深底 4px 抗锯齿"
	)
	var heal := _draw(_spy(), "heal_rise", 0.35)
	assert_eq(heal.size(), 26, "治疗 = 8 光点×3 圆 + 2 圈柔光弧")
	assert_eq(_ops(heal)[24], "arc", "最后两笔是柔光弧")
	assert_eq(heal[25][6], Color(VfxEffectsDraw.COL_HEAL, 0.65 * 0.8), "外圈柔光 COL_HEAL × alpha*0.8")
	var shield := _draw(_spy(), "shield_ping", 0.35)
	assert_eq(_ops(shield), ["arc", "arc", "arc"], "护盾 = 3 道半环")
	assert_eq([shield[0][5], shield[0][7]], [24, 7.5], "外深底半环 24 段 / 7.5px")
	assert_eq(_ops(_draw(_spy(), "yawn_puff", 0.0)), [], "t=0 气点还没冒出来")
	assert_eq(_draw(_spy(), "yawn_puff", 0.1).size(), 3, "t=0.10 只第一团气点（错拍）")
	assert_eq(_draw(_spy(), "yawn_puff", 0.35).size(), 9, "t=0.35 三团气点各 3 圆")
	assert_eq(
		_ops(_draw(_spy(), "belly_flop", 0.35)),
		_ops(_draw(_spy(), "belly_flop", 0.9)),
		"翻肚皮命令种类不随时间变"
	)
	var belly := _draw(_spy(), "belly_flop", 0.35)
	assert_eq(belly.size(), 10, "翻肚皮 = 2 道椭圆折线 + 4 颗桃气×2 圆")
	assert_eq(belly[0][2], Color(VfxEffectsDraw.COL_INK, (1.0 - 0.35) * 0.95 * 0.8), "软椭圆环深底")


func test_all_kinds_life_table_and_colors() -> void:
	assert_eq(VfxEffectsDraw.LIFE.keys().size(), 6, "LIFE 六套特效")
	assert_eq(VfxEffectsDraw.LIFE["slash_arc"], 0.34, "刀弧寿命 0.34s")
	assert_eq(VfxEffectsDraw.LIFE["belly_flop"], 0.68, "翻肚皮寿命 0.68s")
	assert_eq(VfxEffectsDraw.COL_INK, Color("3B2A28"), "深底色不变")
	assert_eq(VfxEffectsDraw.ARC_SAMPLES, 18, "弧采样 18 段")
	assert_eq(VfxEffectsDraw.BURST_RAYS, 12, "星爆 12 射线")
	assert_eq(VfxEffectsDraw.HEAL_BITS, 8, "治疗光点 8 颗")
	for kind in VfxEffectsDraw.LIFE.keys():
		assert_gt(_draw(_spy(), kind, 0.3).size(), 0, "%s 在 t=0.3 有可画命令" % kind)


func test_same_params_draw_identical_commands() -> void:
	for kind in [
		"slash_arc", "impact_burst", "heal_rise", "shield_ping", "yawn_puff", "belly_flop"
	]:
		var a := _draw(_spy(), kind, 0.42)
		var b := _draw(_spy(), kind, 0.42)
		assert_gt(a.size(), 0, "%s 在 t=0.42 有可画命令" % kind)
		assert_eq(str(a).hash(), str(b).hash(), "%s 同参数两次绘制命令逐项一致" % kind)
		var later := _draw(_spy(), kind, 0.6)
		assert_ne(str(a).hash(), str(later).hash(), "%s 换 t 后命令跟着变" % kind)
	for kind in ["impact_burst", "belly_flop"]:
		var p1 := _draw(_spy(FROM, TO, 1.234), kind, 0.42)
		var p2 := _draw(_spy(FROM, TO, 2.5), kind, 0.42)
		assert_ne(str(p1).hash(), str(p2).hash(), "%s 换 _phase 后星芒/椭圆角度跟着变" % kind)


func test_arc_points_and_quad_point_geometry_baseline() -> void:
	var host := _spy()
	var pts: PackedVector2Array = VfxEffectsDraw._arc_points(host)
	assert_eq(pts.size(), VfxEffectsDraw.ARC_SAMPLES + 1, "刀弧采样 = ARC_SAMPLES+1 点")
	assert_eq(pts[0], FROM, "弧起点 = from_pos")
	assert_eq(pts[pts.size() - 1], TO, "弧终点 = to_pos")
	assert_almost_eq(pts[9].x, 184.6747, 0.001, "弧中点 x 基线（控制点在中垂方向偏 clamp(gap*0.32,16,56)）")
	assert_almost_eq(pts[9].y, 116.1536, 0.001, "弧中点 y 基线")
	assert_eq(pts, VfxEffectsDraw._arc_points(_spy()), "同参确定性")
	var z: PackedVector2Array = VfxEffectsDraw._arc_points(_spy(FROM, FROM))
	assert_eq(z.size(), 19, "两点重合仍出满采样")
	assert_eq(z[0], FROM, "重合弧起点")
	assert_almost_eq(z[9].x, 34.34315, 0.001, "重合弧中点 x 基线（dir_to_target 退到右上）")
	assert_almost_eq(z[9].y, 54.34315, 0.001, "重合弧中点 y 基线")
	assert_eq(
		VfxEffectsDraw._quad_point(Vector2(0, 0), Vector2(10, 10), Vector2(20, 0), 0.5),
		Vector2(10, 5),
		"二次贝塞尔中点 = 0.25a+0.5b+0.25c"
	)
	assert_eq(
		VfxEffectsDraw._quad_point(Vector2(3, 4), Vector2(9, 9), Vector2(1, 2), 0.0),
		Vector2(3, 4),
		"s=0 落在起点"
	)
	assert_eq(
		VfxEffectsDraw._quad_point(Vector2(3, 4), Vector2(9, 9), Vector2(1, 2), 1.0),
		Vector2(1, 2),
		"s=1 落在终点"
	)


func test_thin_delegates_and_source_contract() -> void:
	var effect_src := FileAccess.get_file_as_string(EFFECT_SRC)
	var draw_src := FileAccess.get_file_as_string(DRAW_SRC)
	assert_ne(effect_src, "", "读到 vfx_effects.gd")
	assert_ne(draw_src, "", "读到 vfx_effects_draw.gd")
	assert_ne(draw_src.find("class_name VfxEffectsDraw"), -1, "helper 声明 class_name")
	var draw_code: Array[String] = []
	for line in draw_src.split("\n"):
		if (line as String).strip_edges().begins_with("#"):
			continue
		draw_code.append(line)
	var re := RegEx.new()
	re.compile("(\\bVfxEffect\\b|:\\s*VfxEffect\\b|->\\s*VfxEffect\\b)")
	assert_null(re.search("\n".join(draw_code)), "helper 不反向引用 VfxEffect（避免 class_name 循环）")
	for needle in [
		"VfxEffectsDraw._draw_slash_arc(self, t)",
		"VfxEffectsDraw._draw_impact_burst(self, t)",
		"VfxEffectsDraw._draw_heal_rise(self, t)",
		"VfxEffectsDraw._draw_shield_ping(self, t)",
		"VfxEffectsDraw._draw_yawn_puff(self, t)",
		"VfxEffectsDraw._draw_belly_flop(self, t)",
		"return VfxEffectsDraw._arc_points(self)",
		"return VfxEffectsDraw._quad_point(a, b, c, s)",
		"const KIND_SLASH_ARC := VfxEffectsDraw.KIND_SLASH_ARC",
		"const LIFE := VfxEffectsDraw.LIFE",
		"const ARC_SAMPLES := VfxEffectsDraw.ARC_SAMPLES",
		"const BURST_OUTER := VfxEffectsDraw.BURST_OUTER",
		"const HEAL_BITS := VfxEffectsDraw.HEAL_BITS",
		"const EPSILON := VfxEffectsDraw.EPSILON",
	]:
		assert_ne(effect_src.find(needle), -1, "VfxEffect 保留薄委托/常量别名：%s" % needle)
	for kept in [
		"func _draw() -> void:",
		"func setup(",
		"func _process(",
		"func cancel()",
		"func _exit_tree()",
		"func dir_to_target()",
		"func life_sec()",
		"func _tick_recipe("
	]:
		assert_ne(effect_src.find(kept), -1, "生命周期/分派留在 vfx_effects.gd：%s" % kept)
	var code_lines: Array[String] = []
	for line in effect_src.split("\n"):
		if (line as String).strip_edges().begins_with("#"):
			continue
		code_lines.append(line)
	var code := "\n".join(code_lines)
	for gone in ["draw_line(", "draw_arc(", "draw_polyline(", "draw_circle(", "lerpf("]:
		assert_eq(code.find(gone), -1, "已迁出的绘制实现不再留在 VfxEffect：%s" % gone)
	# 行数预算按 gdformat 实况：顶层函数间强制 2 空行，27 个 func → 约 50 空行；
	# 21 条常量别名 + 8 个薄委托 + 原注释，理论下限 ≈296，实收 ≤340。
	var effect_lines := effect_src.split("\n").size()
	assert_true(effect_lines <= 340, "vfx_effects.gd 降到 ≤340 行（实际 %d）" % effect_lines)
	var draw_lines := draw_src.split("\n").size()
	assert_true(draw_lines > 150, "helper 承接了绘制块（实际 %d 行）" % draw_lines)
	assert_true(draw_lines <= 260, "helper 只装绘制块（实际 %d 行）" % draw_lines)


func test_node_delegates_match_helper() -> void:
	var node := VfxEffect.new()
	assert_eq(
		node._quad_point(Vector2(0, 0), Vector2(10, 10), Vector2(20, 0), 0.5),
		VfxEffectsDraw._quad_point(Vector2(0, 0), Vector2(10, 10), Vector2(20, 0), 0.5),
		"_quad_point 薄委托与 helper 同值"
	)
	node.from_pos = FROM
	node.to_pos = TO
	assert_eq(node._arc_points(), VfxEffectsDraw._arc_points(_spy()), "_arc_points 薄委托与 helper 同点集")
	assert_eq(VfxEffect.ARC_SAMPLES, VfxEffectsDraw.ARC_SAMPLES, "ARC_SAMPLES 别名同源")
	assert_eq(VfxEffect.EPSILON, VfxEffectsDraw.EPSILON, "EPSILON 别名同源")
	assert_eq(VfxEffect.LIFE, VfxEffectsDraw.LIFE, "LIFE 别名同源")
	assert_eq(node.life_sec(), 0.42, "未 setup 时按默认 impact_burst 寿命 0.42s")
	node.free()
