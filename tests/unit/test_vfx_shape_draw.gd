extends GutTest

## vfx-shapes-extract 契约：11 种元素形状绘制与几何 helper 原样迁到 VfxShapeDraw，
## VfxShapes 只留 kind 名单 / draw_kind 分派 / 常量别名 + 同名 static 薄委托。
## 画法是确定性纯函数：同参数两次绘制命令一致、逐 kind 命令数固定。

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
const EXPECT_COUNTS := {
	"flame": 9,
	"ember": 25,
	"shard": 15,
	"frost_ring": 13,
	"ripple": 20,
	"splash": 25,
	"smoke": 35,
	"miasma": 25,
	"bubble": 25,
	"dizzy": 60,
	"mist": 35,
}
const EXPECT_FIRST_OP := {
	"flame": "poly",
	"ember": "circle",
	"shard": "poly",
	"frost_ring": "polyline",
	"ripple": "poly",
	"splash": "line",
	"smoke": "poly",
	"miasma": "poly",
	"bubble": "circle",
	"dizzy": "circle",
	"mist": "poly",
}
const OLD_KINDS := ["blade", "flash", "residue", "burst", "mote", "ring", "pool", "link", "ghost"]
const SHAPES_SCRIPT := "res://view/vfx_shapes.gd"
const DRAW_SCRIPT := "res://view/vfx_shape_draw.gd"


## 记录绘制命令的假画布：VfxShapeDraw 只调用这四个方法，headless 下也能比命令。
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


func _params(overrides: Dictionary = {}) -> Dictionary:
	var p := {
		"t": 0.35,
		"alpha": 0.8,
		"color": Color(1.0, 0.5, 0.2),
		"core_color": Color(1.0, 0.95, 0.8),
		"origin": Vector2(100, 200),
		"motes": 5,
		"lobes": 3,
		"stagger": 0.4,
		"spread_px": 18.0,
		"rise_px": 30.0,
		"drift_x": 6.0,
		"flatten": 0.45,
		"radius_from": 4.0,
		"radius_to": 20.0,
		"width_from": 5.0,
		"width_to": 1.0,
		"phase": 0.3,
		"ease": "out_quad",
		"turns": 1.2,
		"glow_alpha": 0.28,
		"core_alpha": 0.9,
	}
	for key in overrides:
		p[key] = overrides[key]
	return p


func _drawers() -> Dictionary:
	return {
		"flame": VfxShapeDraw.draw_flame,
		"ember": VfxShapeDraw.draw_ember,
		"shard": VfxShapeDraw.draw_shard,
		"frost_ring": VfxShapeDraw.draw_frost_ring,
		"ripple": VfxShapeDraw.draw_ripple,
		"splash": VfxShapeDraw.draw_splash,
		"smoke": VfxShapeDraw.draw_smoke,
		"miasma": VfxShapeDraw.draw_miasma,
		"bubble": VfxShapeDraw.draw_bubble,
		"dizzy": VfxShapeDraw.draw_dizzy,
		"mist": VfxShapeDraw.draw_mist,
	}


func _delegates() -> Dictionary:
	return {
		"flame": VfxShapes.draw_flame,
		"ember": VfxShapes.draw_ember,
		"shard": VfxShapes.draw_shard,
		"frost_ring": VfxShapes.draw_frost_ring,
		"ripple": VfxShapes.draw_ripple,
		"splash": VfxShapes.draw_splash,
		"smoke": VfxShapes.draw_smoke,
		"miasma": VfxShapes.draw_miasma,
		"bubble": VfxShapes.draw_bubble,
		"dizzy": VfxShapes.draw_dizzy,
		"mist": VfxShapes.draw_mist,
	}


func _has_method(script: Script, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


func test_every_kind_draws_fixed_command_counts_and_first_op() -> void:
	var drawers := _drawers()
	for kind in KINDS:
		var spy := DrawSpy.new()
		drawers[kind].call(spy, _params())
		assert_eq(spy.cmds.size(), EXPECT_COUNTS[kind], "%s 命令数固定（实测 %d）" % [kind, spy.cmds.size()])
		assert_true(spy.cmds.size() > 0, "%s 应实际绘制" % kind)
		assert_eq(spy.cmds[0][0], EXPECT_FIRST_OP[kind], "%s 首条绘制命令固定" % kind)


func test_same_params_draw_identical_commands() -> void:
	var drawers := _drawers()
	for kind in KINDS:
		var spy_a := DrawSpy.new()
		var spy_b := DrawSpy.new()
		drawers[kind].call(spy_a, _params())
		drawers[kind].call(spy_b, _params())
		assert_eq(str(spy_a.cmds), str(spy_b.cmds), "%s 同参数两次绘制逐字节一致" % kind)


func test_draw_kind_dispatch_and_thin_delegates_are_same_source() -> void:
	var drawers := _drawers()
	var delegates := _delegates()
	for kind in KINDS:
		var via_dispatch := DrawSpy.new()
		VfxShapes.draw_kind(kind, via_dispatch, _params())
		var via_delegate := DrawSpy.new()
		delegates[kind].call(via_delegate, _params())
		var via_helper := DrawSpy.new()
		drawers[kind].call(via_helper, _params())
		assert_eq(
			str(via_dispatch.cmds), str(via_helper.cmds), "%s draw_kind 分派直通 VfxShapeDraw" % kind
		)
		assert_eq(str(via_delegate.cmds), str(via_helper.cmds), "%s 薄委托直通 VfxShapeDraw" % kind)
	assert_eq(VfxShapes.GOLDEN, VfxShapeDraw.GOLDEN, "GOLDEN 常量别名同源")
	assert_eq(VfxShapes.SEGS, VfxShapeDraw.SEGS, "SEGS 常量别名同源")
	assert_eq(VfxShapes.SEGS, 24, "SEGS 仍为 24")
	assert_almost_eq(VfxShapes.GOLDEN, 2.399963, 0.0000001, "GOLDEN 仍为 2.399963")
	assert_eq(VfxShapes.ELEMENT_KINDS, KINDS, "ELEMENT_KINDS 名单与顺序不变")
	assert_ne(VfxShapeDraw.new(), null, "VfxShapeDraw 可作为 class_name 实例化")


func test_is_element_kind_list_and_unknown_kind_guard() -> void:
	for kind in KINDS:
		assert_true(VfxShapes.is_element_kind(kind), "VfxShapes 认 %s" % kind)
	for old in OLD_KINDS:
		assert_false(VfxShapes.is_element_kind(old), "旧 kind %s 不归元素画法" % old)
	for bogus in ["", "nope", "flame2"]:
		assert_false(VfxShapes.is_element_kind(bogus), "未知 kind %s 不是元素形状" % bogus)
		var spy := DrawSpy.new()
		VfxShapes.draw_kind(bogus, spy, _params())
		assert_eq(spy.cmds.size(), 0, "draw_kind(%s) 无绘制且不崩" % bogus)
	var zero := DrawSpy.new()
	VfxShapes.draw_kind("flame", zero, _params({"alpha": 0.0}))
	assert_eq(zero.cmds.size(), 0, "alpha<=0.01 时火焰不画任何命令")


func test_geometry_helpers_and_param_clamps() -> void:
	assert_eq(
		VfxShapeDraw._ellipse_points(Vector2.ZERO, 5.0, 3.0).size(), VfxShapeDraw.SEGS, "椭圆默认 24 段"
	)
	assert_eq(VfxShapeDraw._ellipse_points(Vector2.ZERO, 5.0, 3.0, 4).size(), 4, "椭圆段数可指定")
	var flat_pts := VfxShapeDraw._ellipse_points(Vector2.ZERO, 5.0, 0.0, 4)
	for pt in flat_pts:
		assert_almost_eq(pt.y, 0.0, 0.000001, "ry=0 压扁成水平线")
	assert_almost_eq(flat_pts[0].x, 5.0, 0.000001, "ry=0 时 x 仍按 rx 取样")
	assert_eq(VfxShapeDraw._blob_points(Vector2.ZERO, 5.0, 3.0, 0.1, 0.0).size(), 14, "软团默认 14 段")
	assert_eq(
		VfxShapeDraw._ribbon_points(Vector2.ZERO, 10.0, 4.0, 2.0, 0.0).size(), 18, "丝带默认 8 段→18 点"
	)
	assert_eq(
		VfxShapeDraw._ribbon_points(Vector2.ZERO, 10.0, 4.0, 2.0, 0.0, 4).size(), 10, "丝带段数可指定"
	)
	assert_eq(
		VfxShapeDraw._star_points(Vector2.ZERO, 10.0, 4.0, 1, 0.0).size(), 4, "星角数下限夹到 2（4 点）"
	)
	assert_eq(VfxShapeDraw._star_points(Vector2.ZERO, 10.0, 4.0, 5, 0.0).size(), 10, "五角星 10 点")
	var r1: float = VfxShapeDraw._fpos(1, 0.3)
	var r2: float = VfxShapeDraw._fpos(7, 0.9)
	assert_true(r1 >= 0.0 and r1 < 1.0, "fpos 落在 [0,1)")
	assert_true(r2 >= 0.0 and r2 < 1.0, "fpos 落在 [0,1)")
	assert_eq(r1, VfxShapeDraw._fpos(1, 0.3), "fpos 同参数确定性")
	assert_almost_eq(r1, 0.441063, 0.000001, "fpos 序列与迁移前一致")
	assert_almost_eq(VfxShapeDraw._ease(0.5, "linear"), 0.5, 0.000001, "ease linear")
	assert_almost_eq(VfxShapeDraw._ease(0.5, "out_cubic"), 0.875, 0.000001, "ease out_cubic")
	assert_almost_eq(VfxShapeDraw._ease(0.5, "in_out_quad"), 0.5, 0.000001, "ease in_out_quad")
	assert_almost_eq(VfxShapeDraw._ease(0.5, "zzz"), 0.75, 0.000001, "未知 ease 回退 out_quad")
	var low := DrawSpy.new()
	var one := DrawSpy.new()
	VfxShapeDraw.draw_flame(low, _params({"lobes": 0}))
	VfxShapeDraw.draw_flame(one, _params({"lobes": 1}))
	assert_eq(str(low.cmds), str(one.cmds), "lobes=0 夹到 1")
	var high := DrawSpy.new()
	var capped := DrawSpy.new()
	VfxShapeDraw.draw_flame(high, _params({"lobes": 99}))
	VfxShapeDraw.draw_flame(capped, _params({"lobes": 6}))
	assert_eq(str(high.cmds), str(capped.cmds), "lobes=99 夹到 6")
	var flat_zero := DrawSpy.new()
	VfxShapeDraw.draw_flame(flat_zero, _params({"radius_to": 0.1, "radius_from": 0.1}))
	assert_eq(flat_zero.cmds.size(), 0, "width<=0.2 时火焰早退不画")
	assert_eq(VfxShapes._ellipse_points(Vector2.ZERO, 5.0, 3.0).size(), 24, "VfxShapes 椭圆薄委托同源")
	assert_almost_eq(VfxShapes._fpos(1, 0.3), r1, 0.0000001, "VfxShapes fpos 薄委托同源")
	assert_almost_eq(VfxShapes._ease(0.5, "out_cubic"), 0.875, 0.000001, "VfxShapes ease 薄委托同源")


func test_source_contract() -> void:
	var src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(SHAPES_SCRIPT))
	var draw_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(DRAW_SCRIPT))
	assert_ne(src, "", "读到 view/vfx_shapes.gd 源码")
	assert_ne(draw_src, "", "读到 view/vfx_shape_draw.gd 源码")
	assert_true(
		src.split("\n").size() <= 220, "vfx_shapes.gd 应 ≤220 行（现 %d）" % src.split("\n").size()
	)
	assert_true(src.contains("class_name VfxShapes"), "vfx_shapes.gd 仍声明 class_name VfxShapes")
	assert_true(draw_src.contains("class_name VfxShapeDraw"), "vfx_shape_draw.gd 声明 class_name")
	assert_true(draw_src.contains("static func draw_flame"), "形状实现落在 VfxShapeDraw")
	assert_true(draw_src.contains("static func _ribbon_points"), "几何 helper 落在 VfxShapeDraw")
	assert_false(draw_src.contains("VfxShapes."), "vfx_shape_draw.gd 不反向引用 VfxShapes")
	assert_false(draw_src.contains("extends VfxShapes"), "vfx_shape_draw.gd 不继承 VfxShapes")
	assert_false(src.contains("canvas.draw_colored_polygon"), "绘制命令不再留在 vfx_shapes.gd")
	for kind in KINDS:
		assert_true(
			draw_src.contains("static func draw_%s(" % kind), "VfxShapeDraw 有 draw_%s" % kind
		)
		assert_true(
			src.contains("VfxShapeDraw.draw_%s(canvas, p)" % kind),
			"vfx_shapes.gd 薄委托 draw_%s" % kind
		)
	for helper in [
		"_ribbon_points",
		"_puff",
		"_splash_pos",
		"_tongue_points",
		"_ellipse_points",
		"_blob_points",
		"_star_points",
		"_fpos",
		"_ease",
	]:
		assert_true(src.contains("VfxShapeDraw.%s(" % helper), "vfx_shapes.gd 薄委托 %s" % helper)
	var shapes_script: Script = load(SHAPES_SCRIPT)
	var draw_script: Script = load(DRAW_SCRIPT)
	assert_ne(shapes_script, null, "load 到 VfxShapes 脚本")
	assert_ne(draw_script, null, "load 到 VfxShapeDraw 脚本")
	for method_name in [
		"is_element_kind",
		"draw_kind",
		"draw_flame",
		"draw_ember",
		"draw_shard",
		"draw_frost_ring",
		"draw_ripple",
		"draw_splash",
		"draw_smoke",
		"draw_miasma",
		"draw_bubble",
		"draw_dizzy",
		"draw_mist",
	]:
		assert_true(_has_method(shapes_script, method_name), "VfxShapes.%s 保留" % method_name)
		if method_name.begins_with("draw_") and method_name != "draw_kind":
			assert_true(_has_method(draw_script, method_name), "VfxShapeDraw.%s 存在" % method_name)
	for helper in [
		"_ribbon_points",
		"_puff",
		"_splash_pos",
		"_tongue_points",
		"_ellipse_points",
		"_blob_points",
		"_star_points",
		"_fpos",
		"_ease",
	]:
		assert_true(_has_method(draw_script, helper), "VfxShapeDraw.%s 存在" % helper)
		assert_true(_has_method(shapes_script, helper), "VfxShapes.%s 薄委托保留" % helper)
