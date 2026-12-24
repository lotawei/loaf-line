extends GutTest

## star-aura-draw-extract 契约：StarAura 的绘制块（_draw_glow / _draw_single_glow / _draw_ground /
## _draw_base_glow / _draw_halo / _draw_sparkles / _four_point_star / _draw_motes / _pulse）
## 原样迁到 StarAuraDraw（view/star_aura_draw.gd），star_aura.gd 只留 _draw 分派 / 生命周期 /
## sync·clear·of·apply 与同名薄委托。
## 画法是确定性命令流：同参数两次绘制命令逐项一致、逐函数命令数固定、_pulse 只由 _age 决定。

const AURA_SRC := "res://view/star_aura.gd"
const DRAW_SRC := "res://view/star_aura_draw.gd"
const CENTER := Vector2(100, 110)


## 假 StarAura 宿主：同名字段 + 记录型画布方法，headless 下也能比绘制命令。
class HostSpy:
	extends RefCounted

	var cmds: Array = []
	var size := Vector2(200, 220)
	var _spec: Dictionary = {}
	var _age := 0.0

	func soft_texture() -> String:
		return "soft"

	func pool_texture() -> String:
		return "pool"

	func ring_texture() -> String:
		return "ring"

	func dot_texture() -> String:
		return "dot"

	func soft_layers_of(glow: Dictionary) -> Array:
		return StarAuraTable.soft_layers_of(glow)

	func ground_layers_of(ground: Dictionary) -> Array:
		return StarAuraTable.ground_layers_of(ground)

	func draw_texture_rect(tex, rect: Rect2, tile: bool, modulate: Color) -> void:
		cmds.append(["tex", tex, rect, tile, modulate])

	func draw_arc(
		center: Vector2,
		radius: float,
		_a0: float,
		_a1: float,
		pts: int,
		color: Color,
		width: float,
		aa: bool
	) -> void:
		cmds.append(["arc", center, radius, pts, color, width, aa])

	func draw_colored_polygon(points: PackedVector2Array, color: Color) -> void:
		cmds.append(["poly", points, color])


func _spy(star: int, age: float) -> HostSpy:
	var host := HostSpy.new()
	host._spec = StarAura.spec_for(star)
	host._age = age
	return host


func _draw(host: HostSpy, fn: String) -> Array:
	host.cmds.clear()
	match fn:
		"_draw_glow":
			StarAuraDraw._draw_glow(host, CENTER)
		"_draw_base_glow":
			StarAuraDraw._draw_base_glow(host, CENTER)
		"_draw_ground":
			StarAuraDraw._draw_ground(host, CENTER)
		"_draw_halo":
			StarAuraDraw._draw_halo(host, CENTER)
		"_draw_motes":
			StarAuraDraw._draw_motes(host, CENTER)
		"_draw_sparkles":
			StarAuraDraw._draw_sparkles(host, CENTER)
		_:
			fail_test("未知绘制函数 %s" % fn)
	return host.cmds


func _ops(cmds: Array) -> Array:
	var out: Array = []
	for cmd in cmds:
		out.append((cmd as Array)[0])
	return out


func _counts(host: HostSpy, fns: Array) -> Array:
	var out: Array = []
	for fn in fns:
		out.append(_draw(host, fn).size())
	return out


func test_two_star_draw_command_baseline() -> void:
	var fns := [
		"_draw_glow",
		"_draw_base_glow",
		"_draw_ground",
		"_draw_halo",
		"_draw_motes",
		"_draw_sparkles"
	]
	var host := _spy(2, 0.37)
	assert_eq(_counts(host, fns), [1, 1, 0, 0, 4, 0], "2★ 命令数基线（外光 1 / 底座光晕 1 / 2 颗光点各 2 张）")
	assert_eq(_ops(_draw(host, "_draw_glow")), ["tex"], "2★ 外光只有一张柔光贴图")
	assert_eq(_draw(host, "_draw_glow")[0][1], "soft", "2★ 外光用 soft_texture")
	assert_eq(_draw(host, "_draw_base_glow")[0][1], "pool", "2★ 底座光晕用 pool_texture")
	assert_eq(_ops(_draw(host, "_draw_motes")), ["tex", "tex", "tex", "tex"], "2★ 光点 = 外层光晕 + 亮芯")
	var calm := _spy(2, 0.0)
	assert_eq(_draw(calm, "_draw_motes").size(), 2, "age=0 时只有一颗光点在亮（错拍）")


func test_three_star_draw_command_baseline() -> void:
	var fns := [
		"_draw_glow",
		"_draw_base_glow",
		"_draw_ground",
		"_draw_halo",
		"_draw_motes",
		"_draw_sparkles"
	]
	var host := _spy(3, 0.0)
	assert_eq(
		_counts(host, fns),
		[6, 0, 8, 7, 8, 3],
		"3★ 命令数基线（6 层柔光 / 8 层光池 / 柔环 1 + 3 彗尾×2 / 星花 1+2 多边形）"
	)
	assert_eq(
		_ops(_draw(host, "_draw_halo")),
		["tex", "tex", "tex", "tex", "tex", "tex", "tex"],
		"3★ 光环全是贴图（柔环 + 彗尾，无描边 arc）"
	)
	assert_eq(_ops(_draw(host, "_draw_sparkles")), ["tex", "poly", "poly"], "星花 = 光点贴图 + 外/内两枚四角星")
	var late := _spy(3, 1.31)
	assert_eq(_draw(late, "_draw_sparkles").size(), 0, "星花过了 duty 窗口就消失")
	assert_eq(_draw(late, "_draw_glow").size(), 6, "外光层数不随时间变")
	var rim_spec: Dictionary = {
		"glow": {"alpha": 0.2, "radius": 40.0, "rim_alpha": 0.25, "rim_width": 3.0}
	}
	var rim_host := HostSpy.new()
	rim_host._spec = rim_spec
	assert_eq(
		_ops(_draw(rim_host, "_draw_glow")),
		["tex", "arc", "arc"],
		"轮廓光（仅旧数据 rim_alpha>0）先一层柔光再两圈 arc"
	)


func test_same_params_draw_identical_commands() -> void:
	for fn in ["_draw_glow", "_draw_ground", "_draw_halo", "_draw_motes", "_draw_sparkles"]:
		var a := _spy(3, 0.63)
		var b := _spy(3, 0.63)
		var first := _draw(a, fn)
		var second := _draw(b, fn)
		assert_eq(str(first), str(second), "%s 同参数两次绘制命令逐项一致" % fn)
		assert_gt(first.size(), 0, "%s 有可比较的命令" % fn)
		var moved := _spy(3, 0.9)
		assert_ne(str(first), str(_draw(moved, fn)), "%s 换 _age 后画面跟着变" % fn)


func test_pulse_is_deterministic_and_clamped() -> void:
	var host := _spy(2, 0.0)
	assert_almost_eq(StarAuraDraw._pulse(host, 2.0, 0.3), 0.85, 0.0001, "age=0：sin=0 → 1-0.3×0.5")
	host._age = 0.5
	assert_almost_eq(StarAuraDraw._pulse(host, 2.0, 0.3), 1.0, 0.0001, "age=半周期：最亮 1.0")
	host._age = 1.0
	assert_almost_eq(StarAuraDraw._pulse(host, 2.0, 0.3), 0.85, 0.0001, "整周期回到同值")
	assert_eq(StarAuraDraw._pulse(host, 2.0, 0.3), StarAuraDraw._pulse(host, 2.0, 0.3), "同参确定性")
	assert_eq(StarAuraDraw._pulse(host, 2.0, 0.0), 1.0, "depth=0 恒亮")
	host._age = 0.0
	var shallow := StarAuraDraw._pulse(host, 2.0, 0.3)
	var deep := StarAuraDraw._pulse(host, 2.0, 0.9)
	assert_almost_eq(deep, 0.55, 0.0001, "depth 上限 0.9 生效")
	assert_lt(StarAuraDraw._pulse(host, 2.0, 5.0), shallow + 0.0001, "depth > 0.9 被夹到 0.9")
	var slow := StarAuraDraw._pulse(_spy(2, 0.7), 0.01, 0.3)
	var slow_at_min := StarAuraDraw._pulse(_spy(2, 0.7), StarAuraTable.MIN_PULSE_SEC, 0.3)
	assert_eq(slow, slow_at_min, "周期小于下限被夹到 MIN_PULSE_SEC")
	var fast := StarAuraDraw._pulse(_spy(2, 0.7), 99.0, 0.3)
	var fast_at_max := StarAuraDraw._pulse(_spy(2, 0.7), StarAuraTable.MAX_PULSE_SEC, 0.3)
	assert_eq(fast, fast_at_max, "周期大于上限被夹到 MAX_PULSE_SEC")
	for age in [0.0, 0.13, 0.7, 1.9]:
		var v := StarAuraDraw._pulse(_spy(3, age), 1.7, 0.35)
		assert_between(v, 0.0, 1.0, "包络恒落在 0~1")


func test_four_point_star_geometry_baseline() -> void:
	var pts := StarAuraDraw._four_point_star(Vector2(10, 20), 8.0, 0.22)
	assert_eq(pts.size(), 8, "四角星 = 8 个顶点")
	assert_eq(pts[0], Vector2(10, 12), "第一点是上尖角（-radius）")
	assert_eq(pts[2], Vector2(18, 20), "第三点是右尖角（+radius）")
	assert_eq(pts[4], Vector2(10, 28), "第五点是下尖角")
	assert_eq(pts[6], Vector2(2, 20), "第七点是左尖角")
	var w := 8.0 * 0.22
	assert_almost_eq(pts[1].y, 20.0 - w, 0.0001, "内凹点按 waist 收")
	assert_eq(pts, StarAuraDraw._four_point_star(Vector2(10, 20), 8.0, 0.22), "同参确定性")
	assert_eq(pts.size(), 8, "形状大小不改变顶点数")


func test_thin_delegates_and_source_contract() -> void:
	var aura_src := FileAccess.get_file_as_string(AURA_SRC)
	var draw_src := FileAccess.get_file_as_string(DRAW_SRC)
	assert_ne(aura_src, "", "读到 star_aura.gd")
	assert_ne(draw_src, "", "读到 star_aura_draw.gd")
	assert_ne(draw_src.find("class_name StarAuraDraw"), -1, "helper 声明 class_name")
	var draw_code: Array[String] = []
	for line in draw_src.split("\n"):
		if (line as String).strip_edges().begins_with("#"):
			continue
		draw_code.append(line)
	var re := RegEx.new()
	re.compile("(\\bStarAura\\b|:\\s*StarAura\\b|->\\s*StarAura\\b)")
	assert_null(re.search("\n".join(draw_code)), "helper 不反向引用 StarAura（避免 class_name 循环）")
	for needle in [
		"StarAuraDraw._draw_glow(self, center)",
		"StarAuraDraw._draw_single_glow(self, center, color, radius, alpha)",
		"StarAuraDraw._draw_ground(self, center)",
		"StarAuraDraw._draw_base_glow(self, center)",
		"StarAuraDraw._draw_halo(self, center)",
		"StarAuraDraw._draw_sparkles(self, center)",
		"return StarAuraDraw._four_point_star(center, radius, waist)",
		"StarAuraDraw._draw_motes(self, center)",
		"return StarAuraDraw._pulse(self, period_sec, depth)",
		"const ARC_SEGMENTS := StarAuraDraw.ARC_SEGMENTS",
		"const MOTE_TWO_PI := StarAuraDraw.MOTE_TWO_PI",
	]:
		assert_ne(aura_src.find(needle), -1, "StarAura 保留薄委托/常量别名：%s" % needle)
	assert_ne(aura_src.find("func _draw() -> void:"), -1, "分派入口 _draw 留在 star_aura.gd")
	assert_ne(aura_src.find("static func sync("), -1, "sync 留在 star_aura.gd")
	assert_ne(aura_src.find("static func apply("), -1, "apply 留在 star_aura.gd")
	var code_lines: Array[String] = []
	for line in aura_src.split("\n"):
		var stripped := (line as String).strip_edges()
		if stripped.begins_with("#"):
			continue
		code_lines.append(line)
	var code := "\n".join(code_lines)
	for gone in ["draw_texture_rect(", "draw_arc(", "draw_colored_polygon(", "var wave", "fmod("]:
		assert_eq(code.find(gone), -1, "已迁出的绘制实现不再留在 StarAura：%s" % gone)
	var aura_lines := aura_src.split("\n").size()
	assert_true(aura_lines <= 400, "star_aura.gd 降到 ≤400 行（实际 %d）" % aura_lines)
	var draw_lines := draw_src.split("\n").size()
	assert_true(draw_lines > 200, "helper 承接了绘制块（实际 %d 行）" % draw_lines)
	# 薄委托结果与 helper 同源（真实节点上调用）
	var node := StarAura.new()
	assert_eq(
		node._four_point_star(Vector2(0, 0), 4.0, 0.25),
		StarAuraDraw._four_point_star(Vector2(0, 0), 4.0, 0.25),
		"四角星薄委托与 helper 同值"
	)
	node._spec = StarAura.spec_for(3)
	node._age = 0.4
	var spy := _spy(3, 0.4)
	assert_almost_eq(
		node._pulse(1.9, 0.3), StarAuraDraw._pulse(spy, 1.9, 0.3), 0.0001, "_pulse 薄委托与 helper 同值"
	)
	node.free()
