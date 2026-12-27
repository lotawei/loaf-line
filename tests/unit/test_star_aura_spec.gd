extends GutTest

## view/star_aura_spec.gd（从 view/star_aura_table.gd 拆出的纯静态规格块）直测：
## 结构校验 / 规格归一化 / 柔光与光池叠层剖面 sha256 基线、常量别名同源、薄委托与源码契约。
## 行为、常量数值、归一化结果与拆分前逐字节一致：不改表数据、不改画面。

const SPEC_SRC := "res://view/star_aura_spec.gd"
const TABLE_SRC := "res://view/star_aura_table.gd"
const TABLE_PATH := "res://data/vfx/star_aura.json"
## 拆分前（StarAuraTable 实现）spec_in 三档归一化输出 JSON 的 sha256
const SPEC_SHA := {
	"raw2": "a46662bb3916ed91949629d0169076fc7dfbaf84f9e4bea513c752c1cb2e01da",
	"raw3": "6da193a3943ed8cc8ffefc61b78ffbeb5dd3d0a0c7b819568701ef16d1862a2b",
	"wild2": "389fd55c33699723805b991c255766810cb106cfab8ea0ccf10f724b3ebdff22",
	"wild3": "21b8ed2a12576268d95ed2c426db5f642ba1bf5ed4aed496922a42ffba515120",
	"empty": "44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a",
}
## 拆分前 soft_alpha_at / soft_peak_alpha / ground_alpha_at / ground_peak_alpha 逐点采样 sha256
const SAMPLE_SHA := "bdb039f9fddd305fed149be7474f9d69a63fc00978e853d520ce1b0e52114760"


func _raw_table() -> Dictionary:
	var text := FileAccess.get_file_as_string(TABLE_PATH)
	assert_ne(text, "", "必须存在 %s" % TABLE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "光环表必须是 JSON 对象")
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _wild_table() -> Dictionary:
	return {
		"tiers":
		{
			"1": {},
			"2":
			{
				"glow":
				{"alpha": 0.2, "radius": 40.0, "soft_layers": [{"radius": 18.0, "alpha": 0.1}]},
			},
			"3":
			{
				"glow":
				{
					"alpha": 9.0,
					"radius": 999.0,
					"pulse_sec": 0.1,
					"rim_alpha": 5.0,
					"soft_layers":
					[
						{"radius": 500.0, "alpha": 3.0},
						"junk",
						{"radius": 0.1, "alpha": 0.2},
						{"radius": 40.0, "alpha": 0.2},
					],
				},
				"motes": {"count": 99, "period_sec": 99.0, "alpha": 5.0},
				"ground_ring":
				{
					"alpha": 5.0,
					"radius_x": 999.0,
					"radius_y": 999.0,
					"layers": [{"scale": 0.5, "alpha": 0.3}, {"scale": 1.0, "alpha": 0.2}],
				},
				"halo": {"lobes": 99, "rotate_sec": 999.0, "alpha": 9.0},
				"base_glow": {"alpha": 5.0, "radius_x": 999.0, "radius_y": 999.0, "pulse_sec": 0.2},
				"sparkles": {"count": 99, "size_px": 999.0, "period_sec": 0.1},
			},
		},
	}


func _sha(text: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode()


func test_thin_delegates_source_contract_and_line_locks() -> void:
	var spec_src := FileAccess.get_file_as_string(SPEC_SRC)
	var table_src := FileAccess.get_file_as_string(TABLE_SRC)
	assert_ne(spec_src, "", "读到 star_aura_spec.gd")
	assert_ne(table_src, "", "读到 star_aura_table.gd")
	assert_ne(spec_src.find("class_name StarAuraSpec"), -1, "helper 声明 class_name")
	assert_ne(table_src.find("class_name StarAuraTable"), -1, "宿主声明 class_name")
	# helper 不反向引用 StarAuraTable / StarAura、不碰节点树、不读表（读表缓存留宿主）
	var re := RegEx.new()
	re.compile("(:\\s*StarAura(Table)?\\b|->\\s*StarAura(Table)?\\b|\\bStarAura(Table)?\\.)")
	assert_null(re.search(spec_src), "helper 不反向引用 StarAuraTable / StarAura")
	assert_eq(spec_src.find("Node"), -1, "helper 不碰节点树")
	assert_eq(spec_src.find("GameAssets"), -1, "helper 不读 data/（读表缓存留在 StarAuraTable）")
	assert_eq(spec_src.find("\nfunc "), -1, "helper 全部 static")
	assert_eq(spec_src.find("\nstatic func table("), -1, "读表入口 table() 留在宿主")
	assert_eq(spec_src.find("_cache_loaded"), -1, "表缓存留在宿主")
	# 19 个同名薄委托逐条指回 StarAuraSpec
	for name in [
		"is_valid_table",
		"is_valid_tier",
		"_layers_ok",
		"_pulse_ok",
		"spec_in",
		"_dict_of",
		"soft_layers_of",
		"ground_layers_of",
		"ground_alpha_at",
		"ground_peak_alpha",
		"soft_alpha_at",
		"soft_peak_alpha",
		"_normalize_glow",
		"_normalize_motes",
		"_normalize_ground",
		"_normalize_base_glow",
		"_normalize_halo",
		"_normalize_sparkles",
		"_color_of",
	]:
		assert_ne(spec_src.find("static func %s(" % name), -1, "helper 保留实现：%s" % name)
		assert_ne(table_src.find("return StarAuraSpec.%s(" % name), -1, "表薄委托转调：%s" % name)
	assert_ne(
		table_src.find("return spec_in(table(), star_value)"),
		-1,
		"spec_for 走 spec_in(table(), star)"
	)
	# 行数锁
	var table_lines := table_src.split("\n").size()
	var spec_lines := spec_src.split("\n").size()
	assert_true(table_lines <= 200, "star_aura_table.gd ≤200 行（实际 %d）" % table_lines)
	assert_true(spec_lines <= 360, "star_aura_spec.gd ≤360 行（实际 %d）" % spec_lines)


func test_const_aliases_same_source_and_values() -> void:
	var spec_src := FileAccess.get_file_as_string(SPEC_SRC)
	var table_src := FileAccess.get_file_as_string(TABLE_SRC)
	var spec_map: Dictionary = (load(SPEC_SRC) as GDScript).get_script_constant_map()
	var table_map: Dictionary = (load(TABLE_SRC) as GDScript).get_script_constant_map()
	var baseline := {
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
		"PEAK_STEP": 0.5,
		"MAX_GROUND_LAYERS": 8,
		"MAX_GROUND_OUTER_ALPHA": 0.04,
	}
	for key in baseline:
		assert_almost_eq(float(spec_map[key]), float(baseline[key]), 0.000001, "真值基线：%s" % key)
		assert_eq(table_map[key], spec_map[key], "表 aliases 同源：%s" % key)
		assert_ne(spec_src.find("const %s := " % key), -1, "真值在 StarAuraSpec：%s" % key)
		assert_eq(spec_src.find("const %s := StarAuraTable." % key), -1, "真值不回流宿主：%s" % key)
	assert_eq(StarAuraTable.SOFT_STOPS, StarAuraTextures.SOFT_STOPS)
	assert_eq(StarAuraTable.SOFT_LEVELS, StarAuraTextures.SOFT_LEVELS)
	assert_eq(StarAuraTable.POOL_STOPS, StarAuraTextures.POOL_STOPS)
	assert_eq(StarAuraTable.POOL_LEVELS, StarAuraTextures.POOL_LEVELS)
	assert_eq(StarAuraSpec.SOFT_STOPS, StarAuraTextures.SOFT_STOPS)
	assert_eq(StarAuraSpec.POOL_LEVELS, StarAuraTextures.POOL_LEVELS)
	assert_ne(table_src.find("const SOFT_STOPS := StarAuraTextures.SOFT_STOPS"), -1, "色标别名仍指贴图块")
	assert_eq(StarAura.MAX_ALPHA, StarAuraSpec.MAX_ALPHA)
	assert_eq(StarAura.PEAK_STEP, StarAuraSpec.PEAK_STEP)


func test_validation_accepts_real_and_rejects_bad() -> void:
	var raw := _raw_table()
	assert_true(StarAuraSpec.is_valid_table(raw), "真实光环表必须合法")
	assert_true(StarAuraTable.is_valid_table(raw), "宿主薄委托同判定")
	assert_false(StarAuraSpec.is_valid_table({}), "空表不合法")
	assert_false(StarAuraSpec.is_valid_table({"tiers": "bad"}), "tiers 非字典")
	assert_false(StarAuraSpec.is_valid_table({"tiers": {"1": {}, "2": {}}}), "缺 3 档")
	assert_false(StarAuraSpec.is_valid_table({"tiers": {"1": {}, "2": {}, "3": "bad"}}), "档位非字典")
	for star in ["1", "2", "3"]:
		assert_true(StarAuraSpec.is_valid_tier(raw["tiers"][star]), "%s★ 档位合法" % star)
	# 超限样本逐条拒绝
	for bad in [
		{"glow": {"alpha": 0.9}},
		{"glow": {"rim_alpha": 0.9}},
		{"glow": {"radius": 999.0}},
		{"glow": {"pulse_sec": 0.1}},
		{"glow": {"pulse_sec": 9.0}},
		{"glow": {"soft_layers": [{"radius": 999.0, "alpha": 0.1}]}},
		{"glow": {"soft_layers": [{"radius": 10.0, "alpha": 0.9}]}},
		{"glow": {"soft_layers": ["junk"]}},
		{"motes": {"count": 99}},
		{"motes": {"period_sec": 0.2}},
		{"ground_ring": {"alpha": 0.9}},
		{"base_glow": {"alpha": 0.9}},
		{"base_glow": {"radius_x": 999.0}},
		{"base_glow": {"radius_y": 999.0}},
		{"base_glow": {"pulse_sec": 0.2}},
		{"halo": {"radius_x": 999.0}},
		{"halo": {"lobes": 7}},
		{"halo": {"rotate_sec": 0.5}},
		{"halo": {"rotate_sec": 31.0}},
		{"halo": {"alpha": 1.5}},
		{"halo": {"pulse_sec": 9.0}},
		{"sparkles": {"count": 5}},
		{"sparkles": {"size_px": 13.0}},
		{"sparkles": {"period_sec": 0.1}},
	]:
		assert_false(StarAuraSpec.is_valid_tier(bad), "非法档位必须拒绝：%s" % str(bad))
	# soft_layers 超 MAX_SOFT_LAYERS 层拒绝（非数组按旧行为放行）
	var many: Array = []
	for i in StarAuraSpec.MAX_SOFT_LAYERS + 1:
		many.append({"radius": 10.0, "alpha": 0.1})
	assert_false(StarAuraSpec.is_valid_tier({"glow": {"soft_layers": many}}), "层数超限拒绝")
	assert_true(StarAuraSpec.is_valid_tier({}), "空档位合法")
	assert_true(
		StarAuraSpec.is_valid_tier({"glow": {"alpha": 0.2, "soft_layers": "bad"}}), "非数组层表旧行为放行"
	)


func test_spec_in_normalization_sha_baseline() -> void:
	var raw := _raw_table()
	var wild := _wild_table()
	var specs := {
		"raw2": StarAuraSpec.spec_in(raw, 2),
		"raw3": StarAuraSpec.spec_in(raw, 3),
		"wild2": StarAuraSpec.spec_in(wild, 2),
		"wild3": StarAuraSpec.spec_in(wild, 3),
		"empty": StarAuraSpec.spec_in({}, 3),
	}
	for key in SPEC_SHA:
		assert_eq(_sha(JSON.stringify(specs[key])), SPEC_SHA[key], "归一化输出与拆前逐字节一致：%s" % key)
	assert_true(specs["empty"].is_empty(), "缺表 → 素身空规格")
	assert_true(StarAuraSpec.spec_in(raw, 1).is_empty(), "1★ 素身")
	assert_true(StarAuraSpec.spec_in(raw, 0).is_empty(), "0★ 夹到 1★ 素身")
	assert_true(StarAuraSpec.spec_in({"tiers": "bad"}, 2).is_empty(), "坏 tiers → 空规格")
	assert_eq(int(specs["raw2"]["star"]), 2)
	assert_eq(int(specs["raw3"]["star"]), 3)
	# 越界星级夹到 3★
	for key in ["glow", "motes", "ground", "base_glow", "halo", "sparkles"]:
		assert_eq(StarAuraSpec.spec_in(raw, 9)[key], specs["raw3"][key], "9★ 夹到 3★：%s" % key)
	# 宿主的 spec_in / spec_for 与 helper 同值
	assert_eq(StarAuraTable.spec_in(raw, 3), StarAuraSpec.spec_in(raw, 3))
	assert_eq(
		StarAuraTable.spec_for(3), StarAuraSpec.spec_in(raw, 3), "spec_for 走 spec_in(table(), star)"
	)
	# 归一化夹取基线
	var glow: Dictionary = specs["wild3"]["glow"]
	assert_almost_eq(float(glow["alpha"]), StarAuraSpec.MAX_ALPHA, 0.0001)
	assert_almost_eq(float(glow["radius"]), StarAuraSpec.MAX_RADIUS, 0.0001)
	assert_almost_eq(float(glow["rim_alpha"]), StarAuraSpec.MAX_ALPHA, 0.0001)
	assert_almost_eq(float(glow["pulse_sec"]), StarAuraSpec.MIN_PULSE_SEC, 0.0001)
	assert_eq((glow["soft_layers"] as Array).size(), 2, "垃圾层丢弃、合法两层保留")
	assert_eq(int(specs["wild3"]["motes"]["count"]), StarAuraSpec.MAX_PARTICLES)
	assert_eq(int(specs["wild3"]["halo"]["lobes"]), StarAuraSpec.MAX_HALO_LOBES)
	assert_eq(int(specs["wild3"]["sparkles"]["count"]), StarAuraSpec.MAX_SPARKLES)
	assert_almost_eq(
		float(specs["wild3"]["ground"]["radius_y"]), StarAuraSpec.MAX_RADIUS * 0.5, 0.0001
	)
	assert_eq(StarAuraSpec._color_of("bad-color"), Color.WHITE, "非法颜色回退白")
	assert_eq(StarAuraSpec._color_of("#112233"), Color.from_string("#112233", Color.WHITE))


func test_layers_and_profiles_match_baseline() -> void:
	var raw := _raw_table()
	var glow3: Dictionary = StarAuraSpec.spec_in(raw, 3)["glow"]
	var ground3: Dictionary = StarAuraSpec.spec_in(raw, 3)["ground"]
	# 叠层截断 / 最外层 alpha 压到 ≤0.04
	var many: Array = []
	for i in 20:
		many.append({"radius": 10.0 + float(i), "alpha": 0.2})
	var capped := StarAuraSpec.soft_layers_of({"soft_layers": many})
	assert_eq(capped.size(), StarAuraSpec.MAX_SOFT_LAYERS, "柔光层被 MAX_SOFT_LAYERS 截断")
	assert_true(StarAuraSpec.soft_layers_of({"soft_layers": "bad"}).is_empty(), "非数组 → 空")
	assert_eq(
		(
			StarAuraSpec
			. soft_layers_of({"soft_layers": [{"radius": 0.4, "alpha": 0.2}, "junk"]})
			. size()
		),
		0,
		"半径 ≤0.5 与非字典层丢弃"
	)
	var gmany: Array = []
	for i in 20:
		gmany.append({"scale": 0.1 + float(i) * 0.04, "alpha": 0.2})
	var gcapped := StarAuraSpec.ground_layers_of({"layers": gmany})
	assert_eq(gcapped.size(), StarAuraSpec.MAX_GROUND_LAYERS, "光池层被 MAX_GROUND_LAYERS 截断")
	assert_lte(float((gcapped[-1] as Dictionary)["alpha"]), StarAuraSpec.MAX_GROUND_OUTER_ALPHA)
	var forced := StarAuraSpec.ground_layers_of({"layers": [{"scale": 1.0, "alpha": 0.3}]})
	assert_eq(forced.size(), 1)
	assert_almost_eq(
		float(forced[0]["alpha"]), StarAuraSpec.MAX_GROUND_OUTER_ALPHA, 0.0001, "最外层强压 ≤0.04"
	)
	assert_eq(
		StarAuraSpec.ground_layers_of({"layers": [{"scale": 0.01, "alpha": 0.2}, "junk"]}).size(),
		0,
		"scale ≤0.01 与非字典层丢弃"
	)
	# 逐点采样 sha256 基线
	var samples: Array = []
	for d in [0.0, 5.0, 12.5, 21.5, 33.0, 50.0, 70.0, 90.0]:
		samples.append(snappedf(StarAuraSpec.soft_alpha_at(glow3, d), 0.000001))
	samples.append(snappedf(StarAuraSpec.soft_peak_alpha(glow3), 0.000001))
	for u in [0.0, 0.1, 0.25, 0.5, 0.75, 0.9, 1.0]:
		samples.append(snappedf(StarAuraSpec.ground_alpha_at(ground3, u), 0.000001))
	samples.append(snappedf(StarAuraSpec.ground_peak_alpha(ground3), 0.000001))
	assert_eq(_sha(str(samples)), SAMPLE_SHA, "柔光/光池逐点采样与拆前一致")
	# 逐点基线 + 回退 + 单调
	assert_almost_eq(StarAuraSpec.soft_peak_alpha({"alpha": 0.2}), 0.2, 0.0001, "单层回退 clamp(alpha)")
	assert_almost_eq(
		StarAuraSpec.soft_alpha_at({"alpha": 5.0}, 1.0), StarAuraSpec.MAX_ALPHA, 0.0001, "回退也被夹"
	)
	assert_almost_eq(StarAuraSpec.ground_alpha_at({}, 0.0), 0.0, 0.0001, "空光池 → 0")
	assert_almost_eq(
		StarAuraSpec.ground_peak_alpha(ground3),
		StarAuraSpec.ground_alpha_at(ground3, 0.0),
		0.0001,
		"峰值 = u=0 处叠加 alpha"
	)
	var prev := StarAuraSpec.ground_alpha_at(ground3, 0.0)
	var u := 0.0
	while u <= 1.0:
		var sample := StarAuraSpec.ground_alpha_at(ground3, u)
		assert_lte(sample, prev + 0.0001, "光池沿半径单调不回升：u=%s" % u)
		prev = sample
		u += 0.05
	assert_lte(prev, 0.04, "最外缘淡到看不见")


func test_table_delegates_share_values_with_spec() -> void:
	var raw := _raw_table()
	var glow3: Dictionary = StarAuraTable.spec_for(3)["glow"]
	var ground3: Dictionary = StarAuraTable.spec_for(3)["ground"]
	assert_eq(StarAuraTable.soft_layers_of(glow3), StarAuraSpec.soft_layers_of(glow3))
	assert_eq(StarAuraTable.ground_layers_of(ground3), StarAuraSpec.ground_layers_of(ground3))
	assert_eq(
		StarAuraTable.ground_alpha_at(ground3, 0.4), StarAuraSpec.ground_alpha_at(ground3, 0.4)
	)
	assert_eq(StarAuraTable.ground_peak_alpha(ground3), StarAuraSpec.ground_peak_alpha(ground3))
	assert_eq(StarAuraTable.soft_alpha_at(glow3, 20.0), StarAuraSpec.soft_alpha_at(glow3, 20.0))
	assert_eq(StarAuraTable.soft_peak_alpha(glow3), StarAuraSpec.soft_peak_alpha(glow3))
	assert_eq(
		StarAuraTable.is_valid_tier(raw["tiers"]["3"]),
		StarAuraSpec.is_valid_tier(raw["tiers"]["3"])
	)
	assert_eq(StarAuraTable._dict_of("bad"), StarAuraSpec._dict_of("bad"))
	assert_eq(
		StarAuraTable._pulse_ok({"pulse_sec": 2.0}), StarAuraSpec._pulse_ok({"pulse_sec": 2.0})
	)
	assert_eq(
		StarAuraTable._layers_ok([{"radius": 10.0, "alpha": 0.1}]),
		StarAuraSpec._layers_ok([{"radius": 10.0, "alpha": 0.1}])
	)
	assert_eq(StarAuraTable._normalize_glow(glow3), StarAuraSpec._normalize_glow(glow3))
	assert_eq(StarAuraTable._normalize_motes({}), StarAuraSpec._normalize_motes({}))
	assert_eq(StarAuraTable._normalize_ground({}), StarAuraSpec._normalize_ground({}))
	assert_eq(StarAuraTable._normalize_base_glow({}), StarAuraSpec._normalize_base_glow({}))
	assert_eq(StarAuraTable._normalize_halo({}), StarAuraSpec._normalize_halo({}))
	assert_eq(StarAuraTable._normalize_sparkles({}), StarAuraSpec._normalize_sparkles({}))
	assert_eq(StarAuraTable._color_of("#123456"), StarAuraSpec._color_of("#123456"))
