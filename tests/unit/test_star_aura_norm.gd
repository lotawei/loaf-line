extends GutTest

## view/star_aura_norm.gd（自 view/star_aura_spec.gd 拆出的归一化/叠层纯静态块）直测：
## 归一化与叠层直接输出的 sha256 基线、上限常量真值归属、宿主薄委托与源码契约、行数锁。
## 行为、常量数值、归一化结果与拆分前逐字节一致：不改表数据、不改画面。

const NORM_SRC := "res://view/star_aura_norm.gd"
const SPEC_SRC := "res://view/star_aura_spec.gd"
const TABLE_SRC := "res://view/star_aura_table.gd"
## 拆前拆后（旧 StarAuraSpec 直接实现 vs 新 StarAuraNorm）逐字节一致的直接调用输出 sha256
const NORM_PROBE_SHA := "91cb5e8547b24c05647b82155470662098922214befa918801295d6926f7e2c8"
const CONST_BASELINE := {
	"MAX_ALPHA": 0.4,
	"MIN_PULSE_SEC": 1.0,
	"MAX_PULSE_SEC": 4.0,
	"MAX_PARTICLES": 6,
	"MAX_RADIUS": 76.0,
	"MAX_SOFT_LAYERS": 8,
	"MAX_HALO_LOBES": 6,
	"MAX_SPARKLES": 4,
	"MAX_SPARKLE_PX": 12.0,
	"HALO_ROTATE_MIN": 1.0,
	"HALO_ROTATE_MAX": 30.0,
	"MAX_GROUND_LAYERS": 8,
	"MAX_GROUND_OUTER_ALPHA": 0.04,
}
const MOVED_FUNCS := [
	"soft_layers_of",
	"ground_layers_of",
	"_normalize_glow",
	"_normalize_motes",
	"_normalize_ground",
	"_normalize_base_glow",
	"_normalize_halo",
	"_normalize_sparkles",
	"_color_of",
]
const KEPT_FUNCS := [
	"is_valid_table",
	"is_valid_tier",
	"_layers_ok",
	"_pulse_ok",
	"spec_in",
	"_dict_of",
	"ground_alpha_at",
	"ground_peak_alpha",
	"soft_alpha_at",
	"soft_peak_alpha",
]


func _wild() -> Dictionary:
	return {
		"glow":
		{
			"alpha": 9.0,
			"radius": 999.0,
			"pulse_sec": 0.1,
			"rim_alpha": 5.0,
			"soft_layers":
			[{"radius": 500.0, "alpha": 3.0}, "junk", {"radius": 40.0, "alpha": 0.2}],
		},
		"motes": {"count": 99, "period_sec": 99.0, "alpha": 5.0},
		"ground":
		{
			"alpha": 5.0,
			"radius_x": 999.0,
			"radius_y": 999.0,
			"layers": [{"scale": 0.5, "alpha": 0.3}, {"scale": 1.0, "alpha": 0.2}],
		},
		"base_glow": {"alpha": 5.0, "radius_x": 999.0, "radius_y": 999.0, "pulse_sec": 0.2},
		"halo": {"lobes": 99, "rotate_sec": 999.0, "alpha": 9.0, "direction": -2.0},
		"sparkles": {"count": 99, "size_px": 999.0, "period_sec": 0.1},
	}


func _norm_outputs() -> Array:
	var w := _wild()
	return [
		StarAuraNorm._normalize_glow(w["glow"]),
		StarAuraNorm._normalize_motes(w["motes"]),
		StarAuraNorm._normalize_ground(w["ground"]),
		StarAuraNorm._normalize_base_glow(w["base_glow"]),
		StarAuraNorm._normalize_halo(w["halo"]),
		StarAuraNorm._normalize_sparkles(w["sparkles"]),
		StarAuraNorm._normalize_glow({}),
		StarAuraNorm._normalize_motes({}),
		StarAuraNorm._normalize_ground({}),
		StarAuraNorm._normalize_base_glow({}),
		StarAuraNorm._normalize_halo({}),
		StarAuraNorm._normalize_sparkles({}),
		StarAuraNorm.soft_layers_of(w["glow"]),
		StarAuraNorm.soft_layers_of({}),
		StarAuraNorm.ground_layers_of(w["ground"]),
		StarAuraNorm.ground_layers_of({"layers": [{"scale": 1.0, "alpha": 0.3}]}),
		StarAuraNorm.ground_layers_of({}),
		StarAuraNorm._color_of("bad-color").to_html(true),
		StarAuraNorm._color_of("#112233").to_html(true),
		StarAuraNorm._color_of(Color(0.25, 0.5, 0.75)).to_html(true),
		StarAuraNorm._color_of("").to_html(true),
		StarAuraNorm._color_of("  #a1b2c3  ").to_html(true),
	]


func _sha(text: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode()


func test_source_contract_delegates_and_line_locks() -> void:
	var norm_src := FileAccess.get_file_as_string(NORM_SRC)
	var spec_src := FileAccess.get_file_as_string(SPEC_SRC)
	assert_ne(norm_src, "", "读到 star_aura_norm.gd")
	assert_ne(spec_src, "", "读到 star_aura_spec.gd")
	assert_ne(norm_src.find("class_name StarAuraNorm"), -1, "helper 声明 class_name")
	assert_ne(spec_src.find("class_name StarAuraSpec"), -1, "宿主声明 class_name")
	# helper 不反向引用宿主（避免 class_name 循环）、不碰节点树、不读 data/
	var re := RegEx.new()
	re.compile("((:|->)\\s*StarAura(Spec|Table)?\\b|\\bStarAura(Spec|Table)?\\.)")
	assert_null(re.search(norm_src), "helper 不反向引用 StarAuraSpec / StarAuraTable / StarAura")
	assert_eq(norm_src.find("Node"), -1, "helper 不碰节点树")
	assert_eq(norm_src.find("GameAssets"), -1, "helper 不读 data/")
	assert_eq(norm_src.find("\nfunc "), -1, "helper 全部 static")
	# 9 个迁出函数实现真值在 helper
	for name in MOVED_FUNCS:
		assert_ne(norm_src.find("static func %s(" % name), -1, "真值在 StarAuraNorm：%s" % name)
		assert_ne(spec_src.find("return StarAuraNorm.%s(" % name), -1, "宿主薄委托转调：%s" % name)
	# 10 个保留函数仍在宿主
	for name in KEPT_FUNCS:
		assert_ne(spec_src.find("static func %s(" % name), -1, "宿主保留：%s" % name)
	assert_ne(spec_src.find('\tfor key in ["1", "2", "3"]:'), -1, "结构校验实现留在宿主")
	assert_eq(
		spec_src.find('clampf(float(layer.get("radius", 0.0)), 0.0, MAX_RADIUS)'), -1, "叠层实现不再留在宿主"
	)
	# 行数锁
	var norm_lines := norm_src.split("\n").size()
	var spec_lines := spec_src.split("\n").size()
	assert_true(norm_lines <= 160, "star_aura_norm.gd ≤160 行（实际 %d）" % norm_lines)
	assert_true(spec_lines <= 260, "star_aura_spec.gd ≤260 行（实际 %d）" % spec_lines)


func test_const_true_values_live_in_norm_with_aliases() -> void:
	var norm_src := FileAccess.get_file_as_string(NORM_SRC)
	var spec_src := FileAccess.get_file_as_string(SPEC_SRC)
	var table_src := FileAccess.get_file_as_string(TABLE_SRC)
	var norm_map: Dictionary = (load(NORM_SRC) as GDScript).get_script_constant_map()
	var spec_map: Dictionary = (load(SPEC_SRC) as GDScript).get_script_constant_map()
	var table_map: Dictionary = (load(TABLE_SRC) as GDScript).get_script_constant_map()
	for key in CONST_BASELINE:
		assert_almost_eq(
			float(norm_map[key]), float(CONST_BASELINE[key]), 0.000001, "真值基线：%s" % key
		)
		assert_eq(spec_map[key], norm_map[key], "宿主别名同源：%s" % key)
		assert_eq(table_map[key], norm_map[key], "表别名同源：%s" % key)
		assert_ne(norm_src.find("const %s := " % key), -1, "真值在 StarAuraNorm：%s" % key)
		assert_ne(spec_src.find("const %s := StarAuraNorm.%s" % [key, key]), -1, "宿主留别名：%s" % key)
		assert_eq(spec_src.find("const %s := StarAuraTable." % key), -1, "别名不回流：%s" % key)
		assert_ne(
			table_src.find("const %s := StarAuraSpec.%s" % [key, key]), -1, "表别名指回宿主：%s" % key
		)
	assert_eq(norm_src.find("const PEAK_STEP := "), -1, "PEAK_STEP 仍留宿主")
	assert_almost_eq(float(spec_map["PEAK_STEP"]), 0.5, 0.000001)
	assert_eq(StarAura.MAX_ALPHA, StarAuraNorm.MAX_ALPHA)
	assert_eq(StarAura.PEAK_STEP, StarAuraSpec.PEAK_STEP)


func test_normalize_direct_outputs_sha_baseline() -> void:
	var text := JSON.stringify(_norm_outputs())
	assert_eq(_sha(text), NORM_PROBE_SHA, "归一化/叠层/颜色直接输出与拆分前逐字节一致")


func test_layers_drop_junk_and_clamp_outer_alpha() -> void:
	var many: Array = []
	for i in 20:
		many.append({"radius": 10.0 + float(i), "alpha": 0.2})
	var soft := StarAuraNorm.soft_layers_of({"soft_layers": many})
	assert_eq(soft.size(), StarAuraNorm.MAX_SOFT_LAYERS, "柔光层被截断")
	for layer in soft:
		assert_lte(float(layer["alpha"]), StarAuraNorm.MAX_ALPHA)
		assert_lte(float(layer["radius"]), StarAuraNorm.MAX_RADIUS)
	assert_true(StarAuraNorm.soft_layers_of({"soft_layers": "bad"}).is_empty())
	assert_eq(
		(
			StarAuraNorm
			. soft_layers_of({"soft_layers": [{"radius": 0.4, "alpha": 0.2}, "junk"]})
			. size()
		),
		0,
		"半径 ≤0.5 与非字典层丢弃"
	)
	var gmany: Array = []
	for i in 20:
		gmany.append({"scale": 0.1 + float(i) * 0.04, "alpha": 0.2})
	var ground := StarAuraNorm.ground_layers_of({"layers": gmany})
	assert_eq(ground.size(), StarAuraNorm.MAX_GROUND_LAYERS, "光池层被截断")
	assert_lte(float(ground[-1]["alpha"]), StarAuraNorm.MAX_GROUND_OUTER_ALPHA, "最外层强压 ≤0.04")
	var forced := StarAuraNorm.ground_layers_of({"layers": [{"scale": 1.0, "alpha": 0.3}]})
	assert_eq(forced.size(), 1)
	assert_almost_eq(float(forced[0]["alpha"]), StarAuraNorm.MAX_GROUND_OUTER_ALPHA, 0.0001)
	assert_true(StarAuraNorm.ground_layers_of({"layers": "bad"}).is_empty())
	assert_eq(
		StarAuraNorm.ground_layers_of({"layers": [{"scale": 0.01, "alpha": 0.2}, "junk"]}).size(),
		0,
		"scale ≤0.01 与非字典层丢弃"
	)
	assert_eq(StarAuraNorm.ground_layers_of({}), [], "空字典 → 空层表")


func test_color_of_fallback_and_passthrough() -> void:
	assert_eq(StarAuraNorm._color_of("bad-color"), Color.WHITE, "非法颜色回退白")
	assert_eq(StarAuraNorm._color_of(""), Color.WHITE, "空串回退白")
	assert_eq(StarAuraNorm._color_of({}), Color.WHITE, "非颜色类型回退白")
	var c := Color(0.25, 0.5, 0.75)
	assert_eq(StarAuraNorm._color_of(c), c, "Color 原样透传")
	assert_eq(StarAuraNorm._color_of("#112233"), Color.from_string("#112233", Color.WHITE))
	assert_eq(
		StarAuraNorm._color_of("  #A1B2C3  "), Color.from_string("#A1B2C3", Color.WHITE), "首尾空白修剪"
	)


func test_host_delegates_match_norm_values() -> void:
	var w := _wild()
	assert_eq(StarAuraNorm._normalize_glow(w["glow"]), StarAuraSpec._normalize_glow(w["glow"]))
	assert_eq(StarAuraNorm._normalize_motes(w["motes"]), StarAuraSpec._normalize_motes(w["motes"]))
	assert_eq(
		StarAuraNorm._normalize_ground(w["ground"]), StarAuraSpec._normalize_ground(w["ground"])
	)
	assert_eq(
		StarAuraNorm._normalize_base_glow(w["base_glow"]),
		StarAuraSpec._normalize_base_glow(w["base_glow"])
	)
	assert_eq(StarAuraNorm._normalize_halo(w["halo"]), StarAuraSpec._normalize_halo(w["halo"]))
	assert_eq(
		StarAuraNorm._normalize_sparkles(w["sparkles"]),
		StarAuraSpec._normalize_sparkles(w["sparkles"])
	)
	assert_eq(StarAuraNorm.soft_layers_of(w["glow"]), StarAuraSpec.soft_layers_of(w["glow"]))
	assert_eq(
		StarAuraNorm.ground_layers_of(w["ground"]), StarAuraSpec.ground_layers_of(w["ground"])
	)
	assert_eq(StarAuraNorm._color_of("#123456"), StarAuraSpec._color_of("#123456"))
	# spec_in 经宿主薄委托仍走同一份归一化：越界输入夹取基线
	var tier := {
		"glow": w["glow"],
		"motes": w["motes"],
		"ground_ring": w["ground"],
		"base_glow": w["base_glow"],
		"halo": w["halo"],
		"sparkles": w["sparkles"],
	}
	var spec := StarAuraSpec.spec_in({"tiers": {"1": {}, "2": {}, "3": tier}}, 3)
	assert_almost_eq(float(spec["glow"]["alpha"]), StarAuraNorm.MAX_ALPHA, 0.0001)
	assert_eq(int(spec["motes"]["count"]), StarAuraNorm.MAX_PARTICLES)
	assert_eq(int(spec["halo"]["lobes"]), StarAuraNorm.MAX_HALO_LOBES)
	assert_eq((spec["glow"]["soft_layers"] as Array).size(), 2)
	var ground_layers: Array = spec["ground"]["layers"]
	assert_eq(ground_layers.size(), 2)
	assert_lte(
		float(ground_layers[ground_layers.size() - 1]["alpha"]), StarAuraNorm.MAX_GROUND_OUTER_ALPHA
	)
