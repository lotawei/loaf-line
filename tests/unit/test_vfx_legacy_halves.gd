extends GutTest

## vfx-legacy-draw-halves-extract 契约：VfxLegacyDraw 的 16 种旧 kind 绘制按 命中块 / 符号块
## 拆成 VfxLegacyFx（draw_sweep/draw_flash/draw_burst/draw_mote/draw_ring/draw_pool + _slice，
## view/vfx_legacy_fx.gd）与 VfxLegacySymbols（draw_link/draw_mark/draw_note/draw_cloud/
## draw_droplet/draw_plus/draw_bolt/draw_dome/draw_wedge，view/vfx_legacy_symbols.gd）；
## 宿主文件只留 16 个同名 static 薄委托 + _slice 薄委托。
## 画法是确定性命令流：16 kind × progress 0.15/0.5/0.9 的规范序列化 sha256 拆分前后逐字节一致。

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
const PROGRESSES := [0.15, 0.5, 0.9]
const DRAW_SCRIPT := "res://view/vfx_legacy_draw.gd"
const FX_SCRIPT := "res://view/vfx_legacy_fx.gd"
const SYMBOLS_SCRIPT := "res://view/vfx_legacy_symbols.gd"
const FX_KINDS := ["blade", "residue", "flash", "burst", "mote", "ring", "pool"]
const SYMBOL_KINDS := ["link", "mark", "note", "cloud", "droplet", "plus", "bolt", "dome", "wedge"]

## 拆前（vfx_legacy_draw.gd 550 行单文件）录的 48 组进度 × kind 命令流 sha256 基线。
const BASELINE := {
	"blade|0.15": "68647873f4cf80ef5d3252b3700b1d7778c2c29c826c6b1cd14d86e99d4cbc43",
	"blade|0.50": "131bc2c2d7492df9db6fe48ff6d09fce0bcfa1ac9e3e9b29a671659e7988ffd5",
	"blade|0.90": "3f6b41fd5f38207e951192498613eff6898a0c2711c8ab408f3896f275968ced",
	"flash|0.15": "0582aec2e02d5ae19d49fa70fea96ec0a5f4163a58e7e28734e3e6c63b407767",
	"flash|0.50": "6ecc4c7fdaa66acbeddf027197232e940131cff0eebb28d9510a79c6296b8f20",
	"flash|0.90": "00077663c79fffe1be8a63e0ad1c8ace8bce94cbb06e6a731a06c329e47190ae",
	"residue|0.15": "94deec218b900621fcaaa627532e20179ef3fe943237cdcb452480a081b95c0a",
	"residue|0.50": "7417d7a036ceb46cf76747ca31a485b6c102e7f7f8de338ac3a8903046793c50",
	"residue|0.90": "9101d93e3a44b27af1ecb391cbe86438bd4d9b9f4d8af659d0a8d27d3b14f1af",
	"burst|0.15": "f8097b656139dce9faf15780b840bdef03f97a0cf9044a5f1701a185d6b93230",
	"burst|0.50": "678bc8c7233ffd374ae39f7f6e5c671742a5d57585888efe7029ec301512bb02",
	"burst|0.90": "1bfd6b35e63b8c20ab2b6cbe3cc7510c0000eba138b7fa592c86b1fb5bb65a68",
	"mote|0.15": "ab010c808802508a1c400ab61cff824aa6a11069f68c7589002422727c2ed73c",
	"mote|0.50": "02302140d199045ed7a7ac01ca6d6559398568b357ab901e07848c12c01cb722",
	"mote|0.90": "6ae409cfb642ffcf3b0230b281e4d735b82dd06045de42136dc8ace50b99e8ff",
	"ring|0.15": "9a6da1197274735ad2f780ffe101cb45225e876adcd5cb36b3b1ff45d3a38846",
	"ring|0.50": "ed48d41cc8d34511d6b6eed506851923ef9f4d1d5329b13e10f901aaf6b0ef8c",
	"ring|0.90": "cd21e6327c81759b082697c13c30f8e2be9840c873192a39a9e54d27693e9694",
	"pool|0.15": "8771ee3d3d01b3ece9656f239b9f97fc560094a9802c3ae5d30bb6f21a335288",
	"pool|0.50": "95f7bf2a73a6afdfcb6b8a4b6db809dc1ab3a435e9169996ee1feb559a0c38bb",
	"pool|0.90": "f680d9892c0b7edf5ca957fa088858506c0b36264724a22aa562d75cf452e118",
	"link|0.15": "434ffd1582536e20b5b362dae70c2b45f4678f83cced8c5c53f6b86d3d295b33",
	"link|0.50": "3b52978517ac623052bfd6fbe8d0194bb84befef6841c5061f20cccfa152a8f9",
	"link|0.90": "e7ab35b228c3191faff353474ef6361697e218e10fb8a32c1fff89b8f70fe9f7",
	"mark|0.15": "6ca407d85a51d35d015711d0a67be8a96532b1f9572f337163159c7014d97297",
	"mark|0.50": "95ad731061ec550207feb6bba2f408315bbaaadc8d64abc9866f89823386ad66",
	"mark|0.90": "583c8141905cd2d5e851dfc04b859d1c2e5d73dc20829690c1c43ec91907a69f",
	"note|0.15": "0b0e11626dd9bc3a5393a85ef17290fc4cc4751a906a3499da174bd63edaf434",
	"note|0.50": "0d7b046e583f971983d2991f8073adbbf9c103e2c3b7be51c1aec211f2380bc2",
	"note|0.90": "9f94ff2117e76d19d646522d7ae88df8a44d223a3e6b3ec34a40d761d4204d88",
	"cloud|0.15": "48fa31d9560f48f960a3e710a1d1ac349411fc89c0bd64e816278bda6454ad1b",
	"cloud|0.50": "0b5415f1d956739477ea6d6ab16e02746a7c95605bca94d2bdc6591a599bc785",
	"cloud|0.90": "a40db3c728d183cb64107f0a8a1094a85ca5dc522fac33f00a1aa7e98d0d1f71",
	"droplet|0.15": "0ac78dde2a36da810e4dbe442ef46dae103384c356d8ddc95b0d63c5d57a92db",
	"droplet|0.50": "15b6e13f3be00ed8e08c595fc948118ef2c31752512ad89a62468b0ffa2b11a5",
	"droplet|0.90": "638c0afa55c056f2c9e9f972f6f71782f21e4ec9206ff257d8682997329cb787",
	"plus|0.15": "6eda74a61ebecb6abd63077ab228e18695ae9efaf2c760b0088b971156e14e6f",
	"plus|0.50": "a63f1979bc1620809a2ed1a153a14d8ebf975e50fc41fd1113373e3f0de5f3ae",
	"plus|0.90": "6cf548f9bd30c87339ce65354334c2629c043948e9c4eea12f0045deccd1a09a",
	"bolt|0.15": "b11b74a8f5feabdc005ba64da1e60c3fb81a29b70b4d2f805b5a0f647d7037ed",
	"bolt|0.50": "0045df5021a382da43a64e7ab7ab05f0acbfa35bafe1a244041605a0ee8ca7f2",
	"bolt|0.90": "c9397ed25bc7179e852a6c429f2b299bdb75414609c9489d0491781ec4896cf4",
	"dome|0.15": "ad8f3506974777afcae50fd1afbe54c8f26c1e94216150b0f1350fbaf017fa72",
	"dome|0.50": "864b55f8bf537edbb8b5b6f4fb3da903491e6738ac25e2676d66554a272a15fe",
	"dome|0.90": "58f6479165072701581602a595c75e3a860184d3486bbf05f526d4ed9ee22798",
	"wedge|0.15": "1e575459a8ba5afa1df2f288c29e207f5a76b9903b54c19155ffc5f78d7e191e",
	"wedge|0.50": "61985102b5db1ac1a0e04ef0045bacb44dbcf4921277c0ce1c9a545420bfc4b9",
	"wedge|0.90": "b45d7334d733145245dcfaf5958b61c1ff8da1950f92274fa98ac1c0989319e6",
}
const EASE_BASELINE := {
	"linear": "2dfc8918d62eab1b14b5ca6a1dc6c23fffb7a3733c8d9d49837e0563ee969628",
	"out_cubic": "33808397d3325fe31fe98388a12c3be63493522e7ee8f32533a89ef9c6ada273",
	"in_out_quad": "2dfc8918d62eab1b14b5ca6a1dc6c23fffb7a3733c8d9d49837e0563ee969628",
	"out_quad": "131bc2c2d7492df9db6fe48ff6d09fce0bcfa1ac9e3e9b29a671659e7988ffd5",
}


## 假宿主：同名字段 + 记录型画布方法（与 test_vfx_legacy_draw.gd 的 HostSpy 同构）。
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


func _f(v: float) -> String:
	return "%.6f" % v


func _c(col: Color) -> String:
	return "%s,%s,%s,%s" % [_f(col.r), _f(col.g), _f(col.b), _f(col.a)]


func _v(v: Vector2) -> String:
	return "%s;%s" % [_f(v.x), _f(v.y)]


func _pts(p: PackedVector2Array) -> String:
	var parts := PackedStringArray()
	for pt in p:
		parts.append(_v(pt))
	return "[" + ",".join(parts) + "]"


func _cmd_str(cmd: Array) -> String:
	var out := str(cmd[0])
	match str(cmd[0]):
		"circle":
			out += "|" + _v(cmd[1]) + "|" + _f(cmd[2]) + "|" + _c(cmd[3])
		"poly":
			out += "|" + _pts(cmd[1]) + "|" + _c(cmd[2])
		"polyline":
			out += "|" + _pts(cmd[1]) + "|" + _c(cmd[2]) + "|" + _f(cmd[3])
		"line":
			out += "|" + _v(cmd[1]) + "|" + _v(cmd[2]) + "|" + _c(cmd[3]) + "|" + _f(cmd[4])
		"arc":
			out += (
				"|"
				+ _v(cmd[1])
				+ "|"
				+ _f(cmd[2])
				+ "|"
				+ _f(cmd[3])
				+ "|"
				+ _f(cmd[4])
				+ "|"
				+ str(cmd[5])
				+ "|"
				+ _c(cmd[6])
				+ "|"
				+ _f(cmd[7])
			)
	return out


func _serialize(cmds: Array) -> String:
	var lines := PackedStringArray()
	for c in cmds:
		lines.append(_cmd_str(c))
	return str(cmds.size()) + "\n" + "\n".join(lines)


func _draw_host(host: HostSpy, kind: String) -> void:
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


func _kind_hash(kind: String, prog: float, ease_mode: String = "out_quad") -> String:
	var h := HostSpy.new()
	h.progress = prog
	h._ease = ease_mode
	_draw_host(h, kind)
	return _serialize(h.cmds).sha256_text()


func _read(script_path: String) -> String:
	return FileAccess.get_file_as_string(script_path)


func _func_exists(script: GDScript, func_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == func_name:
			return true
	return false


func _kind_of_family(h: HostSpy, kind: String, symbols: bool) -> void:
	if symbols:
		match kind:
			"link":
				VfxLegacySymbols.draw_link(h)
			"mark":
				VfxLegacySymbols.draw_mark(h)
			"note":
				VfxLegacySymbols.draw_note(h)
			"cloud":
				VfxLegacySymbols.draw_cloud(h)
			"droplet":
				VfxLegacySymbols.draw_droplet(h)
			"plus":
				VfxLegacySymbols.draw_plus(h)
			"bolt":
				VfxLegacySymbols.draw_bolt(h)
			"dome":
				VfxLegacySymbols.draw_dome(h)
			"wedge":
				VfxLegacySymbols.draw_wedge(h)
		return
	match kind:
		"blade":
			VfxLegacyFx.draw_sweep(h, false)
		"residue":
			VfxLegacyFx.draw_sweep(h, true)
		"flash":
			VfxLegacyFx.draw_flash(h)
		"burst":
			VfxLegacyFx.draw_burst(h)
		"mote":
			VfxLegacyFx.draw_mote(h)
		"ring":
			VfxLegacyFx.draw_ring(h)
		"pool":
			VfxLegacyFx.draw_pool(h)


func test_command_stream_sha256_baseline_all_16_kinds() -> void:
	var checked := 0
	for kind in OLD_KINDS:
		for prog in PROGRESSES:
			var key := "%s|%.2f" % [kind, prog]
			assert_true(BASELINE.has(key), "基线含 %s" % key)
			assert_eq(_kind_hash(kind, prog), BASELINE[key], "%s 命令流与拆分前逐字节一致" % key)
			checked += 1
	assert_eq(checked, 48, "16 kind × 3 进度全覆盖")
	for mode in EASE_BASELINE.keys():
		assert_eq(_kind_hash("blade", 0.5, mode), EASE_BASELINE[mode], "ease=%s 命令流一致" % mode)


func test_family_split_dispatch_matches_host_thin_delegates() -> void:
	# 家族 helper 直调与宿主薄委托同源：同参数命令流一致
	for kind in FX_KINDS:
		for prog in PROGRESSES:
			var h1 := HostSpy.new()
			h1.progress = prog
			_draw_host(h1, kind)
			var h2 := HostSpy.new()
			h2.progress = prog
			_kind_of_family(h2, kind, false)
			assert_eq(_serialize(h1.cmds), _serialize(h2.cmds), "fx 直调 %s@%.2f 同源" % [kind, prog])
	for kind in SYMBOL_KINDS:
		var h1 := HostSpy.new()
		h1.progress = 0.5
		_draw_host(h1, kind)
		var h2 := HostSpy.new()
		h2.progress = 0.5
		_kind_of_family(h2, kind, true)
		assert_eq(_serialize(h1.cmds), _serialize(h2.cmds), "symbols 直调 %s 同源" % kind)
	# 宿主文件逐条薄委托源码
	var src := _read(DRAW_SCRIPT)
	var expected := {
		"draw_sweep(host, is_residue: bool)": "VfxLegacyFx.draw_sweep(host, is_residue)",
		"draw_flash(host)": "VfxLegacyFx.draw_flash(host)",
		"draw_burst(host)": "VfxLegacyFx.draw_burst(host)",
		"draw_mote(host)": "VfxLegacyFx.draw_mote(host)",
		"draw_ring(host)": "VfxLegacyFx.draw_ring(host)",
		"draw_pool(host)": "VfxLegacyFx.draw_pool(host)",
		"draw_link(host)": "VfxLegacySymbols.draw_link(host)",
		"draw_mark(host)": "VfxLegacySymbols.draw_mark(host)",
		"draw_note(host)": "VfxLegacySymbols.draw_note(host)",
		"draw_cloud(host)": "VfxLegacySymbols.draw_cloud(host)",
		"draw_droplet(host)": "VfxLegacySymbols.draw_droplet(host)",
		"draw_plus(host)": "VfxLegacySymbols.draw_plus(host)",
		"draw_bolt(host)": "VfxLegacySymbols.draw_bolt(host)",
		"draw_dome(host)": "VfxLegacySymbols.draw_dome(host)",
		"draw_wedge(host)": "VfxLegacySymbols.draw_wedge(host)",
		"_slice(host, from: float, to: float)": "VfxLegacyFx._slice(host, from, to)",
	}
	for sig in expected.keys():
		assert_true(src.contains("static func %s" % sig), "宿主保留薄委托签名 %s" % sig)
		assert_true(
			src.contains("return %s" % expected[sig]),
			"薄委托直通 helper: %s → %s" % [sig, expected[sig]]
		)


func test_family_membership_and_helper_source_contract() -> void:
	var draw_src := _read(DRAW_SCRIPT)
	var fx_src := _read(FX_SCRIPT)
	var sym_src := _read(SYMBOLS_SCRIPT)
	var draw_script: GDScript = load(DRAW_SCRIPT)
	var fx_script: GDScript = load(FX_SCRIPT)
	var sym_script: GDScript = load(SYMBOLS_SCRIPT)
	assert_not_null(draw_script)
	assert_not_null(fx_script)
	assert_not_null(sym_script)
	assert_true(fx_src.contains("class_name VfxLegacyFx"), "fx helper class_name 固定")
	assert_true(sym_src.contains("class_name VfxLegacySymbols"), "symbols helper class_name 固定")
	# 归属：命中块只在 fx、符号块只在 symbols
	for kind in FX_KINDS:
		var fn := "draw_sweep" if kind in ["blade", "residue"] else "draw_%s" % kind
		assert_true(_func_exists(fx_script, fn), "VfxLegacyFx 提供 %s" % fn)
		assert_false(_func_exists(sym_script, fn), "VfxLegacySymbols 不掺 %s" % fn)
	for kind in SYMBOL_KINDS:
		var fn := "draw_%s" % kind
		assert_true(_func_exists(sym_script, fn), "VfxLegacySymbols 提供 %s" % fn)
		assert_false(_func_exists(fx_script, fn), "VfxLegacyFx 不掺 %s" % fn)
	assert_true(_func_exists(fx_script, "_slice"), "VfxLegacyFx 提供 _slice")
	assert_false(_func_exists(sym_script, "_slice"), "VfxLegacySymbols 不带 _slice")
	# 不反向引用宿主 / 调用方（helper 之间也不互调）
	for pair in [[fx_src, "fx"], [sym_src, "symbols"]]:
		var src: String = pair[0]
		var who: String = pair[1]
		assert_false(src.contains("VfxLegacyDraw"), "%s 不反向引用 VfxLegacyDraw" % who)
		assert_false(src.contains("VfxLayer"), "%s 不反向引用 VfxLayer" % who)
		assert_false(src.contains("VfxLegacyFx."), "%s 不互调 VfxLegacyFx" % who)
		assert_false(src.contains("VfxLegacySymbols."), "%s 不互调 VfxLegacySymbols" % who)
	# 行数预算
	var draw_lines := draw_src.split("\n").size()
	assert_true(draw_lines <= 300, "vfx_legacy_draw.gd ≤300 行（实 %d）" % draw_lines)
	assert_true(fx_src.split("\n").size() <= 250, "vfx_legacy_fx.gd ≤250 行")
	assert_true(sym_src.split("\n").size() <= 400, "vfx_legacy_symbols.gd ≤400 行")


func test_slice_and_alpha_zero_early_guards_in_halves() -> void:
	var h := HostSpy.new()
	assert_eq(VfxLegacyDraw._slice(h, 0.0, 1.0).size(), 9, "薄委托 _slice 全段")
	assert_eq(VfxLegacyFx._slice(h, 0.0, 0.5).size(), 5, "VfxLegacyFx._slice 中段")
	assert_eq(VfxLegacyFx._slice(h, -1.0, 2.0).size(), 9, "fx _slice 两端夹取")
	assert_eq(VfxLegacyFx._slice(h, 0.5, 0.5).size(), 0, "fx _slice b<=a 空")
	assert_eq(VfxLegacyDraw._slice(h, 0.5, 0.5).size(), 0, "薄委托与 fx 同源（空段）")
	var empty := HostSpy.new()
	empty._arc = PackedVector2Array()
	assert_eq(VfxLegacyFx._slice(empty, 0.0, 1.0).size(), 0, "弧不足 2 点返回空")
	for kind in OLD_KINDS:
		var zero := HostSpy.new()
		zero._alpha_from = 0.0
		zero._alpha_to = 0.0
		_draw_host(zero, kind)
		assert_eq(zero.cmds.size(), 0, "%s alpha=0 早退（走薄委托→helper）" % kind)
		var zero2 := HostSpy.new()
		zero2._alpha_from = 0.0
		zero2._alpha_to = 0.0
		zero2.progress = 0.9
		_kind_of_family(zero2, kind, kind in SYMBOL_KINDS)
		assert_eq(zero2.cmds.size(), 0, "%s 直调 helper alpha=0 早退" % kind)


func test_geometry_guards_and_link_fallback_in_halves() -> void:
	# 半径/宽度守门（命中块）：radius 归零 → 0 命令
	for kind in ["burst", "ring", "pool", "cloud", "dome", "wedge"]:
		var h := HostSpy.new()
		h._radius_from = 0.0
		h._radius_to = 0.0
		_draw_host(h, kind)
		assert_eq(h.cmds.size(), 0, "%s radius=0 早退" % kind)
	# 宽度守门（命中块 + 符号块）
	for kind in ["blade", "burst", "ring", "bolt", "link"]:
		var h := HostSpy.new()
		h._width_from = 0.0
		h._width_to = 0.0
		_draw_host(h, kind)
		assert_eq(h.cmds.size(), 0, "%s width=0 早退" % kind)
	# 符号块 link 无端点回退：origin → origin+facing*40，仍画 5 条命令
	var h := HostSpy.new()
	h._has_link_ends = false
	VfxLegacySymbols.draw_link(h)
	assert_eq(h.cmds.size(), 5, "link 无端点走回退仍 5 条命令")
	assert_eq(h.cmds[0][0], "line")
	assert_eq(h.cmds[0][1], h._origin, "link 回退起点 origin")
	assert_eq(h.cmds[0][2], h._origin + h.facing * 40.0, "link 回退终点 origin+facing*40")
	# 刀身空弧（命中块 _slice）→ 0 命令
	var h2 := HostSpy.new()
	h2._arc = PackedVector2Array()
	VfxLegacyFx.draw_sweep(h2, false)
	assert_eq(h2.cmds.size(), 0, "sweep 空弧 0 命令")
