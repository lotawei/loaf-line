extends GutTest

## vfx-layer-extract 契约：VfxLayer 的 16 种旧 kind 绘制块（+ _slice）原样迁到
## VfxLegacyDraw（view/vfx_legacy_draw.gd），VfxLayer 只留 _draw 分派 / KIND_* 常量 /
## 节点生命周期 / _eased / peak_alpha 与同名薄委托。
## 画法是确定性命令流：同参数两次绘制命令逐项一致、逐 kind 命令数固定。

const OLD_KINDS := [
	"blade",
	"flash",
	"residue",
	"burst",
	"mote",
	"ring",
	"pool",
	"link",
	"mark",
	"note",
	"cloud",
	"droplet",
	"plus",
	"bolt",
	"dome",
	"wedge",
]
const EXPECT_COUNTS := {
	"blade": 4,
	"flash": 4,
	"residue": 2,
	"burst": 12,
	"mote": 9,
	"ring": 3,
	"pool": 5,
	"link": 5,
	"mark": 2,
	"note": 15,
	"cloud": 12,
	"droplet": 6,
	"plus": 15,
	"bolt": 12,
	"dome": 2,
	"wedge": 12,
}
const EXPECT_FIRST_OP := {
	"blade": "polyline",
	"flash": "circle",
	"residue": "polyline",
	"burst": "line",
	"mote": "circle",
	"ring": "arc",
	"pool": "circle",
	"link": "line",
	"mark": "poly",
	"note": "circle",
	"cloud": "circle",
	"droplet": "poly",
	"plus": "line",
	"bolt": "polyline",
	"dome": "poly",
	"wedge": "poly",
}
const LAYER_SCRIPT := "res://view/vfx_layer.gd"
const DRAW_SCRIPT := "res://view/vfx_legacy_draw.gd"


## 假 VfxLayer 宿主：同名字段 + 记录型画布方法，headless 下也能比绘制命令。
class HostSpy:
	extends RefCounted

	var cmds: Array = []
	var progress := 0.35
	var color := Color(0.9, 0.4, 0.2)
	var core_color := Color(1.0, 0.96, 0.85)
	var facing := Vector2.RIGHT
	var _origin := Vector2(100, 200)
	var _alpha_from := 0.8
	var _alpha_to := 0.0
	var _width_from := 8.0
	var _width_to := 1.0
	var _len_from := 0.1
	var _len_to := 0.9
	var _trail := 0.55
	var _radius_from := 6.0
	var _radius_to := 28.0
	var _ring_alpha := 0.4
	var _ring_width := 3.0
	var _glow_alpha := 0.28
	var _core_alpha := 0.9
	var _core_scale := 0.3
	var _ease := "out_quad"
	var _rays := 6
	var _inner_ratio := 0.3
	var _motes := 4
	var _rise_px := 36.0
	var _spread_px := 16.0
	var _stagger := 0.6
	var _span_deg := 180.0
	var _link_from := Vector2(10, 20)
	var _link_to := Vector2(80, 90)
	var _has_link_ends := true
	var _phase := 0.7
	var _arc := PackedVector2Array()

	func _init() -> void:
		for i in 9:
			_arc.append(Vector2(40.0 + float(i) * 6.0, 100.0 + float(i) * 4.0))

	func _eased(t: float) -> float:
		match _ease:
			"linear":
				return t
			"out_cubic":
				return 1.0 - pow(1.0 - t, 3.0)
			"in_out_quad":
				return t * t * (3.0 - 2.0 * t)
			_:
				return 1.0 - pow(1.0 - t, 2.0)

	func draw_circle(
		pos: Vector2,
		radius: float,
		p_color: Color,
		_filled: bool = true,
		_width: float = -1.0,
		_antialiased: bool = false
	) -> void:
		cmds.append(["circle", pos, radius, p_color])

	func draw_colored_polygon(points: PackedVector2Array, p_color: Color) -> void:
		cmds.append(["poly", points, p_color])

	func draw_polyline(
		points: PackedVector2Array, p_color: Color, width: float = -1.0, _antialiased: bool = false
	) -> void:
		cmds.append(["polyline", points, p_color, width])

	func draw_line(
		from: Vector2, to: Vector2, p_color: Color, width: float = -1.0, _antialiased: bool = false
	) -> void:
		cmds.append(["line", from, to, p_color, width])

	func draw_arc(
		center: Vector2,
		radius: float,
		start_angle: float,
		end_angle: float,
		point_count: int,
		p_color: Color,
		width: float = -1.0,
		_antialiased: bool = false
	) -> void:
		cmds.append(["arc", center, radius, start_angle, end_angle, point_count, p_color, width])


func _host() -> HostSpy:
	return HostSpy.new()


func _draw_into(host: HostSpy, kind: String) -> void:
	match kind:
		"blade":
			VfxLegacyDraw.draw_sweep(host, false)
		"residue":
			VfxLegacyDraw.draw_sweep(host, true)
		"flash":
			VfxLegacyDraw.draw_flash(host)
		"burst":
			VfxLegacyDraw.draw_burst(host)
		"mote":
			VfxLegacyDraw.draw_mote(host)
		"ring":
			VfxLegacyDraw.draw_ring(host)
		"pool":
			VfxLegacyDraw.draw_pool(host)
		"link":
			VfxLegacyDraw.draw_link(host)
		"mark":
			VfxLegacyDraw.draw_mark(host)
		"note":
			VfxLegacyDraw.draw_note(host)
		"cloud":
			VfxLegacyDraw.draw_cloud(host)
		"droplet":
			VfxLegacyDraw.draw_droplet(host)
		"plus":
			VfxLegacyDraw.draw_plus(host)
		"bolt":
			VfxLegacyDraw.draw_bolt(host)
		"dome":
			VfxLegacyDraw.draw_dome(host)
		"wedge":
			VfxLegacyDraw.draw_wedge(host)


func _commands(kind: String, host: HostSpy = null) -> Array:
	var h: HostSpy = host if host != null else _host()
	_draw_into(h, kind)
	return h.cmds


func _read(script_path: String) -> String:
	return FileAccess.get_file_as_string(script_path)


func _func_exists(script: GDScript, func_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == func_name:
			return true
	return false


func test_old_kind_command_counts_and_first_op() -> void:
	var counts := {}
	for kind in OLD_KINDS:
		var cmds := _commands(kind)
		counts[kind] = cmds.size()
		assert_gt(cmds.size(), 0, "%s 应画出命令" % kind)
		assert_eq(cmds[0][0], EXPECT_FIRST_OP[kind], "%s 首条命令固定" % kind)
	assert_eq(counts, EXPECT_COUNTS, "逐旧 kind 命令数固定")
	var blade: Array = _commands("blade")
	var residue: Array = _commands("residue")
	assert_eq(residue.size(), blade.size() - 2, "residue 是 blade 去掉亮芯 2 条命令")
	assert_eq(residue[0], blade[0])
	assert_eq(residue[1], blade[1])


func test_same_params_twice_identical() -> void:
	for kind in OLD_KINDS:
		assert_eq(_commands(kind), _commands(kind), "%s 同参数两次绘制命令一致" % kind)
	# _ease 四档都走通且确定性
	for mode in ["linear", "out_cubic", "in_out_quad", "out_quad"]:
		var h := _host()
		h._ease = mode
		var first := _commands("burst", h)
		var h2 := _host()
		h2._ease = mode
		assert_eq(first, _commands("burst", h2), "ease=%s 确定" % mode)


func test_dispatch_and_thin_delegates_same_source() -> void:
	var layer_src := _read(LAYER_SCRIPT)
	var layer_script: GDScript = load(LAYER_SCRIPT)
	assert_not_null(layer_script)
	for fn in [
		"_draw_sweep",
		"_draw_flash",
		"_draw_burst",
		"_draw_mote",
		"_draw_ring",
		"_draw_pool",
		"_draw_link",
		"_draw_mark",
		"_draw_note",
		"_draw_cloud",
		"_draw_droplet",
		"_draw_plus",
		"_draw_bolt",
		"_draw_dome",
		"_draw_wedge",
		"_slice",
	]:
		assert_true(_func_exists(layer_script, fn), "VfxLayer 保留薄委托 %s" % fn)
	for line in [
		"VfxLegacyDraw.draw_sweep(self, is_residue)",
		"VfxLegacyDraw.draw_flash(self)",
		"VfxLegacyDraw.draw_burst(self)",
		"VfxLegacyDraw.draw_mote(self)",
		"VfxLegacyDraw.draw_ring(self)",
		"VfxLegacyDraw.draw_pool(self)",
		"VfxLegacyDraw.draw_link(self)",
		"VfxLegacyDraw.draw_mark(self)",
		"VfxLegacyDraw.draw_note(self)",
		"VfxLegacyDraw.draw_cloud(self)",
		"VfxLegacyDraw.draw_droplet(self)",
		"VfxLegacyDraw.draw_plus(self)",
		"VfxLegacyDraw.draw_bolt(self)",
		"VfxLegacyDraw.draw_dome(self)",
		"VfxLegacyDraw.draw_wedge(self)",
		"VfxLegacyDraw._slice(self, from, to)",
	]:
		assert_true(layer_src.contains(line), "VfxLayer 薄委托同源: %s" % line)
	for call_line in [
		"\t\t\t_draw_flash()",
		"\t\t\t_draw_burst()",
		"\t\t\t_draw_mote()",
		"\t\t\t_draw_ring()",
		"\t\t\t_draw_pool()",
		"\t\t\t_draw_link()",
		"\t\t\t_draw_mark()",
		"\t\t\t_draw_note()",
		"\t\t\t_draw_cloud()",
		"\t\t\t_draw_droplet()",
		"\t\t\t_draw_plus()",
		"\t\t\t_draw_bolt()",
		"\t\t\t_draw_dome()",
		"\t\t\t_draw_wedge()",
		"\t\t\t_draw_sweep(true)",
		"\t\t\t\t_draw_sweep(false)",
	]:
		assert_true(layer_src.contains(call_line), "_draw 仍分派到 %s" % call_line.strip_edges())
	# 节点生命周期与峰值亮度留在 VfxLayer
	for fn in [
		"setup",
		"set_link_ends",
		"_apply_blend",
		"set_progress",
		"_shape_params",
		"peak_alpha",
		"_eased"
	]:
		assert_true(_func_exists(layer_script, fn), "VfxLayer 保留 %s" % fn)
	for const_name in [
		"KIND_BLADE", "KIND_FLASH", "KIND_RESIDUE", "KIND_BURST", "KIND_MOTE", "KIND_WEDGE"
	]:
		assert_true(layer_src.contains("const %s :=" % const_name), "KIND 常量保留 %s" % const_name)


func test_slice_clamp_and_early_guards() -> void:
	var h := _host()
	assert_eq(VfxLegacyDraw._slice(h, 0.0, 1.0).size(), 9, "全段 9 点")
	assert_eq(VfxLegacyDraw._slice(h, 0.0, 0.5).size(), 5, "中段 round(0.5*8)=4 → 0..4")
	assert_eq(VfxLegacyDraw._slice(h, 0.9, 1.5).size() >= 0, true, "to 越界被夹取不报错")
	assert_eq(VfxLegacyDraw._slice(h, -1.0, 2.0).size(), 9, "两端越界夹到全段")
	assert_eq(VfxLegacyDraw._slice(h, 0.5, 0.5).size(), 0, "b<=a 返回空")
	assert_eq(VfxLegacyDraw._slice(h, 0.8, 0.2).size(), 0, "逆向返回空")
	var empty := _host()
	empty._arc = PackedVector2Array()
	assert_eq(VfxLegacyDraw._slice(empty, 0.0, 1.0).size(), 0, "弧不足 2 点返回空")
	# alpha 归零 / 半径过小 早退：不产生任何命令
	for kind in OLD_KINDS:
		var zero := _host()
		zero._alpha_from = 0.0
		zero._alpha_to = 0.0
		assert_eq(_commands(kind, zero).size(), 0, "%s alpha=0 早退" % kind)
	# progress 越界守门在 VfxLayer._draw（源码契约）
	var layer_src := _read(LAYER_SCRIPT)
	assert_true(layer_src.contains("if progress < 0.0 or progress > 1.0:"), "_draw 窗口守门保留")
	assert_true(layer_src.contains("if VfxShapes.is_element_kind(kind):"), "未知 kind 先走元素系分派")
	assert_true(layer_src.contains("\t\t\t\t_draw_sweep(false)"), "未知 kind 兜底旧刀身（非元素）")


func test_source_contract_line_budget_and_no_back_reference() -> void:
	var layer_src := _read(LAYER_SCRIPT)
	var draw_src := _read(DRAW_SCRIPT)
	var layer_lines := layer_src.split("\n").size()
	assert_true(layer_lines <= 470, "vfx_layer.gd ≤470 行（实 %d）" % layer_lines)
	assert_false(draw_src.contains("VfxLayer"), "helper 不反向引用 VfxLayer")
	assert_true(draw_src.contains("class_name VfxLegacyDraw"), "helper class_name 固定")
	var draw_script: GDScript = load(DRAW_SCRIPT)
	for fn in [
		"draw_sweep",
		"draw_flash",
		"draw_burst",
		"draw_mote",
		"draw_ring",
		"draw_pool",
		"draw_link",
		"draw_mark",
		"draw_note",
		"draw_cloud",
		"draw_droplet",
		"draw_plus",
		"draw_bolt",
		"draw_dome",
		"draw_wedge",
		"_slice",
	]:
		assert_true(_func_exists(draw_script, fn), "VfxLegacyDraw 提供 %s" % fn)
