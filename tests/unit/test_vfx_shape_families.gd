extends GutTest

## vfx-shape-draw-families-extract 契约：11 种元素形状画法按家族拆到
## VfxShapeFire（火焰 / 火星 / 烟团 / 毒雾 / 眩晕 / 薄雾）与 VfxShapeWater（冰晶 / 霜环 / 涟漪 / 水花 / 气泡），
## VfxShapeDraw 只留 11 个同名 static 薄委托 + 几何 helper 薄委托。
## 命令流 sha256 基线取自拆分前 VfxShapeDraw 的实测输出（3 组参数 × 11 kind，逐字节一致）。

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
const FIRE_KINDS := ["flame", "ember", "smoke", "miasma", "dizzy", "mist"]
const WATER_KINDS := ["shard", "frost_ring", "ripple", "splash", "bubble"]
const STREAM_SHA256 := {
	"flame": "11a5f5945c9e7da4df5acb923e793020697c1a1d61b78742e46c5335381437ff",
	"ember": "e1b628425f22fcf47f95d9903af96fdffdc77d87891b98171e573c6d4bbb9277",
	"shard": "e4a9911ac56fef4b6f522b10392ea82d1654a9d3d7ad5e036bfaf603b3379e55",
	"frost_ring": "3e48225840a4c5498eaa754394fa2850929584a7c5efd5ccc43d358759ba6dfa",
	"ripple": "a670906d9e7543669470a50fc4ebe2a7fbb50513883a98f98c2984541e433654",
	"splash": "fa7b7bd74ff8a0e63338f35d23f1b62bc9aaf3eae6f4800259174b90de6908b4",
	"smoke": "8552f8c1bc761d7c89b58e789d0efbb4b98eb91568de9e995457b8f8fef55640",
	"miasma": "92f25eca6ff0baca5042df1ecf093bf5189beed84ed09d116f88f4bf0119f504",
	"bubble": "df7b002c523fdacbe03d4f074e94c8030011f42bbd1b96c0ffe649c5c1c65804",
	"dizzy": "5aeba91860198c345b7e8783f6435b0c0e7b7872f3fc9a6937e1dfc81027137e",
	"mist": "10e38714ce923cc641d5d586dd0b6bb5e2a47bb80899c08abfd9313e734d030e",
}
const DRAW_SCRIPT := "res://view/vfx_shape_draw.gd"
const FIRE_SCRIPT := "res://view/vfx_shape_fire.gd"
const WATER_SCRIPT := "res://view/vfx_shape_water.gd"
const ALLOWED_CANVAS := ["draw_circle", "draw_colored_polygon", "draw_polyline", "draw_line"]
const ALLOWED_GEOM := [
	"GOLDEN",
	"SEGS",
	"ribbon_points",
	"puff_draws",
	"splash_pos",
	"tongue_points",
	"ellipse_points",
	"blob_points",
	"star_points",
	"fpos",
	"ease",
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


func _param_sets() -> Array:
	return [
		_params(),
		_params(
			{
				"t": 0.9,
				"color": Color(0.3, 0.7, 1.0),
				"core_color": Color(0.9, 1.0, 1.0),
				"ease": "out_cubic",
			}
		),
		_params({"t": 0.05, "motes": 2, "lobes": 5, "flatten": 0.3, "turns": -1.4, "alpha": 0.5}),
	]


func _host_drawers() -> Dictionary:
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


func _family_drawers() -> Dictionary:
	return {
		"flame": VfxShapeFire.draw_flame,
		"ember": VfxShapeFire.draw_ember,
		"shard": VfxShapeWater.draw_shard,
		"frost_ring": VfxShapeWater.draw_frost_ring,
		"ripple": VfxShapeWater.draw_ripple,
		"splash": VfxShapeWater.draw_splash,
		"smoke": VfxShapeFire.draw_smoke,
		"miasma": VfxShapeFire.draw_miasma,
		"bubble": VfxShapeWater.draw_bubble,
		"dizzy": VfxShapeFire.draw_dizzy,
		"mist": VfxShapeFire.draw_mist,
	}


func test_command_stream_sha256_baseline() -> void:
	var host := _host_drawers()
	for kind in KINDS:
		var lines: Array = []
		for idx in _param_sets().size():
			var spy := DrawSpy.new()
			host[kind].call(spy, _param_sets()[idx])
			lines.append("%d|%d|%s" % [idx, spy.cmds.size(), str(spy.cmds)])
		var digest: String = "\n".join(lines).sha256_text()
		assert_eq(digest, STREAM_SHA256[kind], "%s 命令流 sha256 与拆分前一致" % kind)


func test_family_dispatch_and_thin_delegates_are_same_source() -> void:
	var host := _host_drawers()
	var family := _family_drawers()
	for kind in KINDS:
		assert_ne(family.get(kind), null, "%s 有家族实现" % kind)
		var via_host := DrawSpy.new()
		host[kind].call(via_host, _params())
		var via_family := DrawSpy.new()
		family[kind].call(via_family, _params())
		var via_shapes := DrawSpy.new()
		VfxShapes.draw_kind(kind, via_shapes, _params())
		assert_true(via_host.cmds.size() > 0, "%s 经宿主绘制出命令" % kind)
		assert_eq(str(via_host.cmds), str(via_family.cmds), "%s 宿主薄委托直通家族实现" % kind)
		assert_eq(str(via_shapes.cmds), str(via_family.cmds), "%s VfxShapes 分派同源" % kind)
	assert_eq(VfxShapeFire.GOLDEN, VfxShapeDraw.GOLDEN, "VfxShapeFire GOLDEN 同源")
	assert_eq(VfxShapeWater.SEGS, VfxShapeDraw.SEGS, "VfxShapeWater SEGS 同源")
	assert_eq(VfxShapeFire.SEGS, 24, "SEGS 仍为 24")
	assert_eq(VfxShapeWater.GOLDEN, VfxShapeDraw.GOLDEN, "VfxShapeWater GOLDEN 同源")


func test_family_ownership_split() -> void:
	var fire_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(FIRE_SCRIPT))
	var water_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(WATER_SCRIPT))
	assert_true(fire_src.contains("class_name VfxShapeFire"), "fire 声明 class_name VfxShapeFire")
	assert_true(water_src.contains("class_name VfxShapeWater"), "water 声明 class_name VfxShapeWater")
	assert_true(fire_src.contains("extends RefCounted"), "VfxShapeFire 是纯 RefCounted")
	assert_true(water_src.contains("extends RefCounted"), "VfxShapeWater 是纯 RefCounted")
	for kind in FIRE_KINDS:
		assert_true(fire_src.contains("static func draw_%s(" % kind), "fire 有 draw_%s" % kind)
		assert_false(water_src.contains("static func draw_%s(" % kind), "water 不携带 %s" % kind)
	for kind in WATER_KINDS:
		assert_true(water_src.contains("static func draw_%s(" % kind), "water 有 draw_%s" % kind)
		assert_false(fire_src.contains("static func draw_%s(" % kind), "fire 不携带 %s" % kind)


func test_family_alpha_guard_and_source_contract() -> void:
	var fire_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(FIRE_SCRIPT))
	var water_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(WATER_SCRIPT))
	var draw_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(DRAW_SCRIPT))
	assert_true(
		draw_src.split("\n").size() <= 200,
		"vfx_shape_draw.gd 应 ≤200 行（现 %d）" % draw_src.split("\n").size()
	)
	assert_true(draw_src.contains("class_name VfxShapeDraw"), "宿主仍声明 class_name VfxShapeDraw")
	for src in [fire_src, water_src]:
		assert_false(src.contains("VfxShapeDraw"), "家族脚本不反向引用 VfxShapeDraw")
		assert_false(src.contains("VfxShapes"), "家族脚本不反向引用 VfxShapes")
		for token in _canvas_tokens(src):
			assert_true(ALLOWED_CANVAS.has(token), "家族只走允许的 canvas 调用（发现 %s）" % token)
		for token in _geom_tokens(src):
			assert_true(ALLOWED_GEOM.has(token), "家族只用 VfxShapeGeom 纯几何入口（发现 %s）" % token)
	var family := _family_drawers()
	for kind in KINDS:
		var spy := DrawSpy.new()
		family[kind].call(spy, _params({"alpha": 0.0}))
		assert_eq(spy.cmds.size(), 0, "%s alpha=0 早退不画任何命令" % kind)


func test_family_geom_helpers_forward_to_geom() -> void:
	assert_almost_eq(VfxShapeFire._ease(0.5, "out_cubic"), 0.875, 0.000001, "fire ease 转调 geom")
	assert_almost_eq(VfxShapeWater._ease(0.5, "out_cubic"), 0.875, 0.000001, "water ease 转调 geom")
	assert_eq(VfxShapeFire._fpos(1, 0.3), VfxShapeGeom.fpos(1, 0.3), "fire fpos 与 geom 同源")
	assert_eq(VfxShapeWater._fpos(1, 0.3), VfxShapeGeom.fpos(1, 0.3), "water fpos 与 geom 同源")
	assert_eq(
		VfxShapeFire._tongue_points(Vector2.ONE, 3.0, 7.0, 0.1),
		VfxShapeGeom.tongue_points(Vector2.ONE, 3.0, 7.0, 0.1),
		"fire tongue_points 与 geom 同源"
	)
	assert_eq(
		VfxShapeFire._blob_points(Vector2.ONE, 4.0, 2.0, 0.1, 0.5),
		VfxShapeGeom.blob_points(Vector2.ONE, 4.0, 2.0, 0.1, 0.5),
		"fire blob_points 与 geom 同源"
	)
	assert_eq(
		VfxShapeFire._ribbon_points(Vector2.ZERO, 10.0, 4.0, 2.0, 0.0),
		VfxShapeGeom.ribbon_points(Vector2.ZERO, 10.0, 4.0, 2.0, 0.0),
		"fire ribbon_points 与 geom 同源"
	)
	assert_eq(
		VfxShapeWater._ellipse_points(Vector2.ZERO, 5.0, 3.0),
		VfxShapeGeom.ellipse_points(Vector2.ZERO, 5.0, 3.0),
		"water ellipse_points 与 geom 同源"
	)
	assert_eq(
		VfxShapeWater._star_points(Vector2.ZERO, 10.0, 4.0, 5, 0.0),
		VfxShapeGeom.star_points(Vector2.ZERO, 10.0, 4.0, 5, 0.0),
		"water star_points 与 geom 同源"
	)
	assert_eq(
		VfxShapeWater._splash_pos(Vector2.ONE, 0.2, 8.0, 12.0, 0.3).x,
		VfxShapeGeom.splash_pos(Vector2.ONE, 0.2, 8.0, 12.0, 0.3).x,
		"water splash_pos 与 geom 同源"
	)
	var fire_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(FIRE_SCRIPT))
	var water_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(WATER_SCRIPT))
	for helper in ["_puff", "_tongue_points", "_blob_points", "_ribbon_points"]:
		assert_true(fire_src.contains("static func %s(" % helper), "fire 携带 helper %s" % helper)
		assert_false(water_src.contains("static func %s(" % helper), "water 不携带 helper %s" % helper)
	for helper in ["_splash_pos"]:
		assert_true(water_src.contains("static func %s(" % helper), "water 携带 helper %s" % helper)
		assert_false(fire_src.contains("static func %s(" % helper), "fire 不携带 helper %s" % helper)
	assert_true(fire_src.contains("static func _star_points("), "fire 携带 _star_points")
	assert_true(water_src.contains("static func _star_points("), "water 携带 _star_points")
	var draw_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(DRAW_SCRIPT))
	assert_true(draw_src.contains("static func _puff("), "宿主 _puff 薄委托保留")


func _canvas_tokens(src: String) -> Array:
	var out: Array = []
	var re := RegEx.new()
	re.compile("canvas\\.([a-zA-Z_]+)")
	for m in re.search_all(src):
		if not out.has(m.get_string(1)):
			out.append(m.get_string(1))
	return out


func _geom_tokens(src: String) -> Array:
	var out: Array = []
	var re := RegEx.new()
	re.compile("VfxShapeGeom\\.([a-zA-Z_]+)")
	for m in re.search_all(src):
		if not out.has(m.get_string(1)):
			out.append(m.get_string(1))
	return out
