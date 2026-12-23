extends GutTest

## vfx-shape-geom-extract 契约：VfxShapeDraw 的纯几何 / 采样 helper 原样迁到 VfxShapeGeom
## （全 static 纯函数，不碰 canvas、不反向引用 VfxShapeDraw），VfxShapeDraw 只留同名薄委托。
## 采样输出与拆分前逐值一致（下方期望值来自拆分前 VfxShapeDraw 的实测基线）。

const DRAW_SCRIPT := "res://view/vfx_shape_draw.gd"
const GEOM_SCRIPT := "res://view/vfx_shape_geom.gd"
const HELPER_MAP := {
	"_ribbon_points": "ribbon_points",
	"_puff": "puff_draws",
	"_splash_pos": "splash_pos",
	"_tongue_points": "tongue_points",
	"_ellipse_points": "ellipse_points",
	"_blob_points": "blob_points",
	"_star_points": "star_points",
	"_fpos": "fpos",
	"_ease": "ease",
}
const KINDS := [
	"flame",
	"ember",
	"shard",
	"frost_ring",
	"ripple",
	"splash",
	"smoke",
	"miasma",
	"bubble",
	"dizzy",
	"mist",
]


class DrawSpy:
	extends RefCounted

	var cmds: Array = []

	func draw_circle(
		pos: Vector2,
		radius: float,
		color: Color,
		_filled: bool = true,
		_width: float = -1.0,
		_antialiased: bool = false
	) -> void:
		cmds.append(["circle", pos, radius, color])

	func draw_colored_polygon(points: PackedVector2Array, color: Color) -> void:
		cmds.append(["poly", points, color])

	func draw_polyline(
		points: PackedVector2Array, color: Color, width: float = -1.0, _antialiased: bool = false
	) -> void:
		cmds.append(["polyline", points, color, width])

	func draw_line(
		from: Vector2, to: Vector2, color: Color, width: float = -1.0, _antialiased: bool = false
	) -> void:
		cmds.append(["line", from, to, color, width])


func _assert_points(actual: PackedVector2Array, expected: Array, label: String) -> void:
	assert_eq(actual.size(), expected.size() / 2, "%s 点数与基线一致" % label)
	for i in actual.size():
		assert_almost_eq(actual[i].x, float(expected[i * 2]), 0.0001, "%s[%d].x" % [label, i])
		assert_almost_eq(actual[i].y, float(expected[i * 2 + 1]), 0.0001, "%s[%d].y" % [label, i])


func _puff_params() -> Dictionary:
	return {
		"color": Color(1.0, 0.5, 0.2),
		"core_color": Color(1.0, 0.95, 0.8),
		"lobes": 3,
		"core_alpha": 0.9,
	}


func test_sampling_matches_pre_split_baseline() -> void:
	_assert_points(
		VfxShapeGeom.ribbon_points(Vector2(10, 20), 8.0, 3.0, 2.0, 0.4),
		[
			2.0,
			20.541143,
			4.0,
			20.262915,
			6.0,
			19.581808,
			8.0,
			18.685827,
			10.0,
			17.958857,
			12.0,
			17.777243,
			14.0,
			18.296873,
			16.0,
			19.354328,
			18.0,
			20.541143,
			18.0,
			20.541143,
			16.0,
			20.502378,
			14.0,
			20.418192,
			12.0,
			20.54888,
			10.0,
			20.958857,
			8.0,
			21.457466,
			6.0,
			21.703127,
			4.0,
			21.410965,
			2.0,
			20.541143,
		],
		"ribbon_points(默认 8 段)"
	)
	_assert_points(
		VfxShapeGeom.ribbon_points(Vector2.ZERO, 6.0, 2.0, 1.0, 0.0, 2),
		[
			-6.0,
			0.08368535,
			0.0,
			-1.0836854,
			6.0,
			0.08368535,
			6.0,
			0.08368535,
			0.0,
			0.91631466,
			-6.0,
			0.08368535
		],
		"ribbon_points(segs=2)"
	)
	var s1 := VfxShapeGeom.splash_pos(Vector2(5, 6), 0.4, 12.0, 20.0, 0.5)
	assert_almost_eq(s1.x, 8.0, 0.0001, "splash_pos x 基线")
	assert_almost_eq(s1.y, -7.5, 0.0001, "splash_pos y 基线")
	var s0 := VfxShapeGeom.splash_pos(Vector2.ZERO, 0.0, 10.0, 18.0, 0.0)
	assert_almost_eq(s0.x, 0.0, 0.0001, "splash_pos 起点 x")
	assert_almost_eq(s0.y, 4.0, 0.0001, "splash_pos 起点 y")
	_assert_points(
		VfxShapeGeom.tongue_points(Vector2(2, 3), 4.0, 10.0, 0.2),
		[
			-2.0,
			3.0,
			-1.6800001,
			-0.20000005,
			-0.07999992,
			-3.8000002,
			4.0,
			-7.0,
			4.08,
			-3.8000002,
			5.6800003,
			-0.20000005,
			6.0,
			3.0,
			2.0,
			4.4,
		],
		"tongue_points"
	)
	_assert_points(
		VfxShapeGeom.ellipse_points(Vector2(1, 2), 5.0, 3.0, 4),
		[6.0, 2.0, 1.0, 5.0, -4.0, 2.0, 1.0, -1.0],
		"ellipse_points"
	)
	_assert_points(
		VfxShapeGeom.blob_points(Vector2(1, 2), 5.0, 3.0, 0.1, 0.3),
		[
			6.0126185,
			2.0,
			5.947379,
			3.4295192,
			4.0432854,
			4.2896957,
			2.0530586,
			4.7682514,
			-0.10814774,
			4.9130673,
			-2.121791,
			4.3487616,
			-3.8264031,
			3.394564,
			-3.9873815,
			2.0,
			-3.0623097,
			0.8262168,
			-2.1916125,
			-0.40129328,
			-0.17215061,
			-1.0813162,
			2.1170616,
			-0.9365001,
			4.1131067,
			-0.3422277,
			5.1832857,
			0.79126155,
		],
		"blob_points"
	)
	_assert_points(
		VfxShapeGeom.star_points(Vector2(1, 2), 6.0, 2.5, 5, 0.2),
		[
			2.1920161,
			-3.8803997,
			2.841989,
			0.30971098,
			6.9609456,
			1.3165312,
			3.1767662,
			3.2295074,
			3.492051,
			7.4579926,
			0.50332665,
			4.4501667,
			-3.4207735,
			6.0566936,
			-1.4837272,
			2.2847786,
			-4.224239,
			-0.9508178,
			-0.038354516,
			-0.27416348,
		],
		"star_points"
	)


func test_puff_draws_geometry_order_and_colors() -> void:
	var p := _puff_params()
	var draws: Array = VfxShapeGeom.puff_draws(p, Vector2(100, 200), 20.0, 0.8, 0.3)
	assert_eq(draws.size(), 7, "lobes=3 + core_alpha>0：底团 1 + 3×(主瓣 + k<4 高光)")
	assert_eq((draws[0][0] as PackedVector2Array).size(), 14, "底团是 14 段不规则软团")
	var shade := Color(p.color).darkened(0.26)
	assert_almost_eq(draws[0][1].a, 0.8 * 0.46, 0.0001, "底团 alpha = a*0.46")
	assert_almost_eq(draws[0][1].r, shade.r, 0.0001, "底团颜色 darkened(0.26)")
	assert_almost_eq(draws[1][1].a, 0.8 * 0.58, 0.0001, "k=0 主瓣 alpha = a*0.58")
	assert_almost_eq(draws[2][1].a, 0.8 * 0.9 * 0.68, 0.0001, "高光 alpha = a*core_alpha*0.68")
	var hi := Color(p.core_color).lerp(Color(p.color), 0.06)
	assert_almost_eq(draws[2][1].r, hi.r, 0.0001, "高光颜色 core.lerp(color, 0.06)")
	assert_eq(VfxShapeGeom.puff_draws(p, Vector2.ZERO, 0.3, 0.8, 0.0), [], "radius<=0.3 不产生绘制")
	assert_eq(VfxShapeGeom.puff_draws(p, Vector2.ZERO, 20.0, 0.01, 0.0), [], "a<=0.01 不产生绘制")
	var no_core := _puff_params()
	no_core["core_alpha"] = 0.0
	assert_eq(
		VfxShapeGeom.puff_draws(no_core, Vector2.ZERO, 20.0, 0.8, 0.0).size(),
		4,
		"core_alpha=0 只画底团+3 主瓣"
	)
	var spy := DrawSpy.new()
	VfxShapeDraw._puff(spy, p, Vector2(100, 200), 20.0, 0.8, 0.3)
	assert_eq(spy.cmds.size(), 7, "VfxShapeDraw._puff 按 geom 命令表逐条落画布")
	for i in 7:
		assert_eq(str(spy.cmds[i][1]), str(draws[i][0]), "第 %d 条命令点集同源" % i)
		assert_eq(str(spy.cmds[i][2]), str(draws[i][1]), "第 %d 条命令颜色同源" % i)


func test_fpos_determinism_and_range() -> void:
	assert_almost_eq(VfxShapeGeom.fpos(1, 0.3), 0.441063, 0.000001, "fpos(1, 0.3) 基线")
	assert_almost_eq(VfxShapeGeom.fpos(7, 0.9), 0.923041, 0.000001, "fpos(7, 0.9) 基线")
	for i in 40:
		var v := VfxShapeGeom.fpos(i, float(i) * 0.37)
		assert_true(v >= 0.0 and v < 1.0, "fpos 落在 [0,1)")
		assert_eq(v, VfxShapeGeom.fpos(i, float(i) * 0.37), "fpos 同参数确定性")
	assert_almost_eq(VfxShapeGeom.fpos(1, 0.3), VfxShapeDraw._fpos(1, 0.3), 0.0000001, "薄委托同源")


func test_ease_endpoints_and_monotonic() -> void:
	for mode in ["linear", "out_quad", "out_cubic", "in_out_quad", "zzz"]:
		assert_almost_eq(VfxShapeGeom.ease(0.0, mode), 0.0, 0.000001, "%s t=0 为 0" % mode)
		assert_almost_eq(VfxShapeGeom.ease(1.0, mode), 1.0, 0.000001, "%s t=1 为 1" % mode)
		var prev := -1.0
		for i in 21:
			var v := VfxShapeGeom.ease(float(i) / 20.0, mode)
			assert_true(v >= prev, "%s 单调不减" % mode)
			prev = v
	assert_almost_eq(VfxShapeGeom.ease(0.25, "linear"), 0.25, 0.000001, "linear 基线")
	assert_almost_eq(VfxShapeGeom.ease(0.25, "out_cubic"), 0.578125, 0.000001, "out_cubic 基线")
	assert_almost_eq(VfxShapeGeom.ease(0.25, "in_out_quad"), 0.15625, 0.000001, "in_out_quad 基线")
	assert_almost_eq(VfxShapeGeom.ease(0.25, "out_quad"), 0.4375, 0.000001, "out_quad 基线")
	assert_almost_eq(VfxShapeGeom.ease(0.25, "zzz"), 0.4375, 0.000001, "未知 mode 回退 out_quad")


func test_edge_cases_do_not_crash() -> void:
	assert_eq(VfxShapeGeom.ellipse_points(Vector2.ZERO, 5.0, 3.0, 0).size(), 0, "椭圆 segs=0 返回空点集")
	assert_eq(VfxShapeGeom.ellipse_points(Vector2.ZERO, 5.0, 3.0, -3).size(), 0, "椭圆负段数返回空点集")
	assert_eq(
		VfxShapeGeom.blob_points(Vector2.ZERO, 5.0, 3.0, 0.1, 0.0, 0).size(), 0, "软团 segs=0 返回空"
	)
	assert_eq(
		VfxShapeGeom.ribbon_points(Vector2.ZERO, 5.0, 3.0, 1.0, 0.0, 0).size(), 0, "丝带 segs=0 返回空"
	)
	assert_eq(
		VfxShapeGeom.ribbon_points(Vector2.ZERO, 0.0, 0.0, 0.0, 0.0, 1).size(), 4, "退化尺寸丝带仍按点数返回"
	)
	assert_eq(VfxShapeGeom.star_points(Vector2.ZERO, 10.0, 4.0, 0, 0.0).size(), 4, "星角数 0 夹到 2")
	assert_eq(VfxShapeGeom.star_points(Vector2.ZERO, 0.0, 0.0, 5, 0.0).size(), 10, "零半径星形仅有点数")
	var tongue := VfxShapeGeom.tongue_points(Vector2.ZERO, 0.0, 0.0, 0.0)
	assert_eq(tongue.size(), 8, "零尺寸火舌仍有 8 个闭合轮廓点")
	var zero := VfxShapeGeom.splash_pos(Vector2.ZERO, 0.0, 0.0, 0.0, 1.0)
	assert_almost_eq(zero.y, 14.0, 0.0001, "splash_pos own=1 落回地面 +14")
	var tiny: Array = VfxShapeGeom.puff_draws(_puff_params(), Vector2.ZERO, -5.0, 0.8, 0.0)
	assert_eq(tiny.size(), 0, "负半径不产生绘制")
	var no_lobes := VfxShapeGeom.puff_draws(_puff_params(), Vector2.ZERO, 20.0, 0.8, 0.0)
	assert_eq(no_lobes.size(), 7, "正常参数产出 7 条命令")


func test_thin_delegates_same_source_and_source_contract() -> void:
	assert_eq(
		VfxShapeDraw._ribbon_points(Vector2(1, 2), 5.0, 2.0, 1.0, 0.2).size(),
		18,
		"薄委托 _ribbon_points 18 点"
	)
	assert_eq(
		VfxShapeDraw._ribbon_points(Vector2(1, 2), 5.0, 2.0, 1.0, 0.2),
		VfxShapeGeom.ribbon_points(Vector2(1, 2), 5.0, 2.0, 1.0, 0.2),
		"_ribbon_points 与 geom 同源"
	)
	assert_almost_eq(
		VfxShapeDraw._splash_pos(Vector2(1, 2), 0.3, 9.0, 15.0, 0.4).x,
		VfxShapeGeom.splash_pos(Vector2(1, 2), 0.3, 9.0, 15.0, 0.4).x,
		0.000001,
		"_splash_pos 与 geom 同源"
	)
	assert_eq(
		VfxShapeDraw._tongue_points(Vector2.ONE, 3.0, 7.0, 0.1),
		VfxShapeGeom.tongue_points(Vector2.ONE, 3.0, 7.0, 0.1),
		"_tongue_points 与 geom 同源"
	)
	assert_eq(
		VfxShapeDraw._ellipse_points(Vector2.ONE, 4.0, 2.0),
		VfxShapeGeom.ellipse_points(Vector2.ONE, 4.0, 2.0),
		"_ellipse_points 与 geom 同源"
	)
	assert_eq(
		VfxShapeDraw._blob_points(Vector2.ONE, 4.0, 2.0, 0.1, 0.5),
		VfxShapeGeom.blob_points(Vector2.ONE, 4.0, 2.0, 0.1, 0.5),
		"_blob_points 与 geom 同源"
	)
	assert_eq(
		VfxShapeDraw._star_points(Vector2.ONE, 5.0, 2.0, 5, 0.3),
		VfxShapeGeom.star_points(Vector2.ONE, 5.0, 2.0, 5, 0.3),
		"_star_points 与 geom 同源"
	)
	assert_eq(VfxShapeDraw._fpos(7, 0.9), VfxShapeGeom.fpos(7, 0.9), "_fpos 与 geom 同源")
	assert_eq(
		VfxShapeDraw._ease(0.25, "out_cubic"),
		VfxShapeGeom.ease(0.25, "out_cubic"),
		"_ease 与 geom 同源"
	)
	assert_eq(VfxShapeDraw.GOLDEN, VfxShapeGeom.GOLDEN, "GOLDEN 别名同源")
	assert_eq(VfxShapeDraw.SEGS, VfxShapeGeom.SEGS, "SEGS 别名同源")
	var draw_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(DRAW_SCRIPT))
	var geom_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(GEOM_SCRIPT))
	assert_ne(draw_src, "", "读到 vfx_shape_draw.gd 源码")
	assert_ne(geom_src, "", "读到 vfx_shape_geom.gd 源码")
	assert_true(
		draw_src.split("\n").size() <= 620,
		"vfx_shape_draw.gd 应 ≤620 行（现 %d）" % draw_src.split("\n").size()
	)
	assert_true(
		geom_src.contains("class_name VfxShapeGeom"), "vfx_shape_geom.gd 声明 class_name VfxShapeGeom"
	)
	assert_true(geom_src.contains("extends RefCounted"), "VfxShapeGeom 是纯 RefCounted")
	assert_false(geom_src.contains("VfxShapeDraw."), "VfxShapeGeom 不反向引用 VfxShapeDraw")
	assert_false(geom_src.contains("VfxShapes"), "VfxShapeGeom 不引用 VfxShapes")
	for token in [
		"canvas.draw", "draw_circle(", "draw_colored_polygon(", "draw_polyline(", "draw_line("
	]:
		assert_false(geom_src.contains(token), "VfxShapeGeom 不碰 canvas（无 %s）" % token)
	assert_false(draw_src.contains("VfxShapes."), "vfx_shape_draw.gd 不反向引用 VfxShapes")
	for kind in KINDS:
		assert_true(
			draw_src.contains("static func draw_%s(" % kind), "VfxShapeDraw 保留 draw_%s" % kind
		)
	for helper in HELPER_MAP:
		assert_true(draw_src.contains("static func %s(" % helper), "VfxShapeDraw 保留薄委托 %s" % helper)
		assert_true(
			draw_src.contains("VfxShapeGeom.%s(" % HELPER_MAP[helper]),
			"%s 薄委托转调 VfxShapeGeom.%s" % [helper, HELPER_MAP[helper]]
		)
