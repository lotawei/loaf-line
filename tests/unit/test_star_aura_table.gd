extends GutTest

## view/star_aura_table.gd（从 view/star_aura.gd 迁出的纯静态表/规格/贴图块）直测 + StarAura 薄委托 / 源码契约。
## 行为、常量数值、渐变与归一化结果与原实现逐字一致：不改表数据、不改画面。

const AURA_SRC := "res://view/star_aura.gd"
const TABLE_SRC := "res://view/star_aura_table.gd"
const TABLE_PATH := "res://data/vfx/star_aura.json"


func _raw_table() -> Dictionary:
	var text := FileAccess.get_file_as_string(TABLE_PATH)
	assert_ne(text, "", "必须存在 %s" % TABLE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "光环表必须是 JSON 对象")
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func test_table_valid_and_bad_tables_rejected() -> void:
	var raw := _raw_table()
	assert_true(StarAuraTable.is_valid_table(raw), "真实光环表必须合法")
	assert_false(StarAuraTable.is_valid_table({}), "空表不合法")
	assert_false(
		StarAuraTable.is_valid_table({"tiers": {"2": {"glow": {"alpha": 0.9}}}}), "缺档/alpha 越界"
	)
	assert_false(StarAuraTable.is_valid_table({"tiers": "bad"}), "tiers 非字典")
	assert_true(StarAuraTable.is_valid_tier(raw["tiers"]["1"]), "1★ 素身档合法")
	assert_false(StarAuraTable.is_valid_tier({"glow": {"alpha": 0.9}}), "alpha 超 MAX_ALPHA 拒绝")
	assert_false(StarAuraTable.is_valid_tier({"glow": {"radius": 999.0}}), "radius 越界拒绝")
	assert_false(StarAuraTable.is_valid_tier({"motes": {"count": 99}}), "粒子数越界拒绝")
	assert_false(StarAuraTable.is_valid_tier({"glow": {"pulse_sec": 0.1}}), "呼吸周期过短拒绝")
	assert_true(StarAuraTable.table() == raw, "table() 读到的就是原表（缓存首载）")
	assert_eq(StarAuraTable.TABLE_PATH, TABLE_PATH)


func test_spec_for_maps_each_star() -> void:
	assert_true(StarAuraTable.spec_for(1).is_empty(), "1★ → 空规格（素身）")
	var two := StarAuraTable.spec_for(2)
	var three := StarAuraTable.spec_for(3)
	assert_false(two.is_empty(), "2★ 有规格")
	assert_false(three.is_empty(), "3★ 有规格")
	assert_eq(int(two["star"]), 2)
	assert_eq(int(three["star"]), 3)
	assert_eq(two, StarAuraTable.spec_in(_raw_table(), 2), "spec_for 走 spec_in(table(), star)")
	assert_eq(three, StarAuraTable.spec_in(_raw_table(), 3))
	# 越界星级夹到 1..3：0/1 素身，9 与 3 的档位参数同源
	for key in ["glow", "motes", "ground", "base_glow", "halo", "sparkles"]:
		assert_eq(StarAuraTable.spec_in(_raw_table(), 9)[key], three[key], "9★ 夹到 3★：%s" % key)
	assert_true(StarAuraTable.spec_in({}, 3).is_empty(), "缺表 → 任何星级素身")
	assert_true(StarAuraTable.spec_in({"tiers": "bad"}, 2).is_empty(), "坏 tiers → 空规格")


func test_normalization_clamps_and_layers_stay_monotonic() -> void:
	## 归一化：越界输入被夹回安全区间（alpha/周期/粒子数/半径）。
	var wild := {
		"tiers":
		{
			"1": {},
			"2": {},
			"3":
			{
				"glow":
				{
					"alpha": 9.0,
					"radius": 999.0,
					"pulse_sec": 0.1,
					"rim_alpha": 5.0,
					"soft_layers":
					[{"radius": 500.0, "alpha": 3.0}, "junk", {"radius": 0.1, "alpha": 0.2}],
				},
				"motes": {"count": 99, "period_sec": 99.0, "alpha": 5.0},
				"ground_ring": {"alpha": 5.0, "radius_x": 999.0, "radius_y": 999.0},
				"halo": {"lobes": 99, "rotate_sec": 999.0, "alpha": 9.0},
				"sparkles": {"count": 99, "size_px": 999.0},
			},
		},
	}
	var spec := StarAuraTable.spec_in(wild, 3)
	var glow: Dictionary = spec["glow"]
	assert_lte(float(glow["alpha"]), StarAuraTable.MAX_ALPHA, "glow alpha 夹到上限")
	assert_lte(float(glow["radius"]), StarAuraTable.MAX_RADIUS, "glow radius 夹到上限")
	assert_gte(float(glow["pulse_sec"]), StarAuraTable.MIN_PULSE_SEC, "周期夹到下限")
	assert_lte(float(glow["rim_alpha"]), StarAuraTable.MAX_ALPHA)
	var layers: Array = glow["soft_layers"]
	# 半径 ≤0.5 的垃圾层丢弃（"junk" 非字典丢弃），剩 1 层且被夹到上限
	assert_eq(layers.size(), 1, "坏层逐条丢弃")
	if layers.size() == 1:
		assert_almost_eq(float(layers[0]["radius"]), StarAuraTable.MAX_RADIUS, 0.001)
		assert_almost_eq(float(layers[0]["alpha"]), StarAuraTable.MAX_ALPHA, 0.001)
	var motes: Dictionary = spec["motes"]
	assert_eq(int(motes["count"]), StarAuraTable.MAX_PARTICLES, "粒子数夹到上限")
	assert_lte(float(motes["period_sec"]), StarAuraTable.MAX_PULSE_SEC)
	assert_almost_eq(float(motes["alpha"]), 1.0, 0.001)
	var ground: Dictionary = spec["ground"]
	assert_lte(float(ground["alpha"]), StarAuraTable.MAX_ALPHA)
	assert_lte(float(ground["radius_y"]), StarAuraTable.MAX_RADIUS * 0.5)
	var halo: Dictionary = spec["halo"]
	assert_eq(int(halo["lobes"]), StarAuraTable.MAX_HALO_LOBES)
	assert_lte(float(halo["rotate_sec"]), StarAuraTable.HALO_ROTATE_MAX)
	assert_almost_eq(float(halo["alpha"]), 1.0, 0.001)
	assert_eq(int((spec["sparkles"] as Dictionary)["count"]), StarAuraTable.MAX_SPARKLES)
	assert_lte(float((spec["sparkles"] as Dictionary)["size_px"]), StarAuraTable.MAX_SPARKLE_PX)
	# 真表 3★：柔光层 alpha 由内到外递减、最外 ≤0.04；大层被 MAX_SOFT_LAYERS 截断
	var three := StarAuraTable.spec_for(3)
	var real_layers: Array = (three["glow"] as Dictionary)["soft_layers"]
	assert_true(real_layers.size() >= 4 and real_layers.size() <= StarAuraTable.MAX_SOFT_LAYERS)
	var prev := 2.0
	for layer in real_layers:
		assert_lt(float(layer["alpha"]), prev, "真表 alpha 逐层递减")
		prev = float(layer["alpha"])
	assert_lte(prev, 0.04, "真表最外层 alpha ≤0.04")
	var many: Array = []
	for i in 20:
		many.append({"radius": 10.0 + float(i), "alpha": 0.2})
	var capped := StarAuraTable.soft_layers_of({"soft_layers": many})
	assert_eq(capped.size(), StarAuraTable.MAX_SOFT_LAYERS, "层数被 MAX_SOFT_LAYERS 截断")


func test_soft_and_ground_peak_functions() -> void:
	## 柔光剖面：中心 0、峰值在中段、两端归零；叠层峰值落在档位 ±10%。
	assert_almost_eq(StarAuraTable.soft_level(0.0), 0.0, 0.0001, "soft_level(0)=0")
	assert_almost_eq(StarAuraTable.soft_level(1.0), 0.0, 0.0001, "soft_level(1)=0")
	assert_almost_eq(StarAuraTable.soft_level(0.52), 1.0, 0.01, "soft_level 峰值在 0.52")
	assert_lte(StarAuraTable.soft_level(0.2), StarAuraTable.soft_level(0.4), "前段单调升")
	assert_lte(StarAuraTable.soft_level(0.7), StarAuraTable.soft_level(0.6), "后段单调降")
	var glow3: Dictionary = StarAuraTable.spec_for(3)["glow"]
	var peak := StarAuraTable.soft_peak_alpha(glow3)
	var nominal := float(glow3["alpha"])
	assert_between(peak, nominal * 0.9, nominal * 1.1, "叠层峰值落在档位 ±10%")
	assert_almost_eq(StarAuraTable.soft_alpha_at(glow3, 0.0), 0.0, 0.0001, "柔光中心剖面为 0")
	assert_almost_eq(
		StarAuraTable.soft_peak_alpha({"alpha": 0.2}), 0.2, 0.0001, "单层回退 clamp(alpha)"
	)
	assert_almost_eq(
		StarAuraTable.soft_alpha_at({"alpha": 5.0}, 1.0), StarAuraTable.MAX_ALPHA, 0.0001, "回退也被夹"
	)
	# 光池剖面：中心 1.0、边缘 0、单调降；叠层中心峰值 = ground_alpha_at(0)
	assert_almost_eq(StarAuraTable.pool_level(0.0), 1.0, 0.0001, "pool_level(0)=1")
	assert_almost_eq(StarAuraTable.pool_level(1.0), 0.0, 0.0001, "pool_level(1)=0")
	assert_almost_eq(StarAuraTable.pool_level(0.5), 0.852, 0.001, "pool_level 0.5 采样值不变")
	var ground3: Dictionary = StarAuraTable.spec_for(3)["ground"]
	var layers := StarAuraTable.ground_layers_of(ground3)
	assert_true(layers.size() >= 4 and layers.size() <= StarAuraTable.MAX_GROUND_LAYERS)
	assert_lte(float((layers[-1] as Dictionary)["alpha"]), StarAuraTable.MAX_GROUND_OUTER_ALPHA)
	assert_almost_eq(
		StarAuraTable.ground_peak_alpha(ground3),
		StarAuraTable.ground_alpha_at(ground3, 0.0),
		0.0001,
		"峰值 = u=0 处叠加 alpha"
	)
	assert_almost_eq(StarAuraTable.ground_alpha_at({}, 0.0), 0.0, 0.0001, "空地面 → 0")
	var prev := StarAuraTable.ground_alpha_at(ground3, 0.0)
	var u := 0.0
	while u <= 1.0:
		var sample := StarAuraTable.ground_alpha_at(ground3, u)
		assert_lte(sample, prev + 0.0001, "光池沿半径单调不回升：u=%s" % u)
		prev = sample
		u += 0.01
	assert_lte(prev, 0.04, "最外缘淡到看不见")
	# 最外层强行压到 ≤0.04
	var forced := StarAuraTable.ground_layers_of({"layers": [{"scale": 1.0, "alpha": 0.3}]})
	assert_eq(forced.size(), 1)
	assert_lte(float((forced[0] as Dictionary)["alpha"]), StarAuraTable.MAX_GROUND_OUTER_ALPHA)


func test_textures_sizes_and_gradients() -> void:
	var soft := StarAuraTable.soft_texture()
	assert_eq(soft, StarAuraTable.soft_texture(), "贴图缓存返回同一实例")
	assert_eq(soft.width, 128)
	assert_eq(soft.height, 128)
	assert_eq(soft.fill, GradientTexture2D.FILL_RADIAL)
	assert_eq(soft.fill_from, Vector2(0.5, 0.5))
	assert_eq(soft.fill_to, Vector2(1.0, 0.5))
	assert_eq(soft.gradient.offsets.size(), StarAuraTable.SOFT_STOPS.size(), "柔光色标数量不变")
	for i in StarAuraTable.SOFT_STOPS.size():
		assert_almost_eq(soft.gradient.offsets[i], float(StarAuraTable.SOFT_STOPS[i]), 0.0001)
		assert_almost_eq(soft.gradient.colors[i].a, float(StarAuraTable.SOFT_LEVELS[i]), 0.0001)
	assert_eq(soft.gradient.colors[0].a, 0.0, "贴图两端归零")
	assert_eq(soft.gradient.colors[soft.gradient.colors.size() - 1].a, 0.0)
	var pool := StarAuraTable.pool_texture()
	assert_eq(pool.width, 128)
	assert_eq(pool.gradient.offsets.size(), StarAuraTable.POOL_STOPS.size(), "光池色标数量不变")
	assert_eq(pool.gradient.colors[0].a, 1.0, "光池中心亮")
	assert_eq(pool.gradient.colors[pool.gradient.colors.size() - 1].a, 0.0, "光池边缘归零")
	var ring := StarAuraTable.ring_texture()
	assert_eq(ring.width, 128)
	assert_eq(ring.gradient.offsets.size(), 6, "柔环 6 个色标")
	var dot := StarAuraTable.dot_texture()
	assert_eq(dot.width, 48)
	assert_eq(dot.height, 48)
	assert_eq(dot.gradient.offsets.size(), 2, "光点两色标")
	assert_eq(dot.gradient.colors[0], Color.WHITE)
	assert_eq(dot.gradient.colors[1].a, 0.0)


func test_thin_delegates_and_source_contract() -> void:
	var aura_src := FileAccess.get_file_as_string(AURA_SRC)
	var table_src := FileAccess.get_file_as_string(TABLE_SRC)
	assert_ne(aura_src, "", "读到 star_aura.gd")
	assert_ne(table_src, "", "读到 star_aura_table.gd")
	assert_ne(table_src.find("class_name StarAuraTable"), -1, "helper 声明 class_name")
	var re := RegEx.new()
	re.compile("(:\\s*StarAura\\b|->\\s*StarAura\\b|\\bStarAura\\.)")
	assert_null(re.search(table_src), "helper 不反向引用 StarAura（避免 class_name 循环）")
	# 薄委托：StarAura 的 static 入口只转调 StarAuraTable
	for needle in [
		"return StarAuraTable.soft_texture()",
		"return StarAuraTable.soft_level(ratio)",
		"return StarAuraTable.soft_alpha_at(glow, distance)",
		"return StarAuraTable.soft_peak_alpha(glow)",
		"return StarAuraTable.pool_texture()",
		"return StarAuraTable.pool_level(ratio)",
		"return StarAuraTable.ring_texture()",
		"return StarAuraTable.dot_texture()",
		"return StarAuraTable.table()",
		"StarAuraTable.clear_cache()",
		"return StarAuraTable.is_valid_table(raw)",
		"return StarAuraTable.is_valid_tier(entry)",
		"return StarAuraTable.spec_for(star_value)",
		"return StarAuraTable.spec_in(tbl, star_value)",
		"return StarAuraTable.soft_layers_of(glow)",
		"return StarAuraTable.ground_layers_of(ground)",
		"return StarAuraTable.ground_alpha_at(ground, u)",
		"return StarAuraTable.ground_peak_alpha(ground)",
	]:
		assert_ne(aura_src.find(needle), -1, "StarAura 保留薄委托：%s" % needle)
	var aura_lines := aura_src.split("\n").size()
	assert_true(aura_lines <= 650, "star_aura.gd 降到 ≤650 行（实际 %d）" % aura_lines)
	var table_lines := table_src.split("\n").size()
	assert_true(table_lines <= 200, "star_aura_table.gd 降到 ≤200 行（实际 %d）" % table_lines)
	var spec_src := FileAccess.get_file_as_string("res://view/star_aura_spec.gd")
	assert_ne(spec_src, "", "读到 star_aura_spec.gd")
	var spec_lines := spec_src.split("\n").size()
	assert_true(
		spec_lines > 180 and spec_lines <= 260, "StarAuraSpec 承接校验/峰值/薄委托（实际 %d 行）" % spec_lines
	)
	var norm_src := FileAccess.get_file_as_string("res://view/star_aura_norm.gd")
	assert_ne(norm_src, "", "读到 star_aura_norm.gd")
	# 已迁出的私有实现不该再留在 StarAura 里
	for gone in [
		"static var _cache",
		"static func _normalize_glow",
		"static func _radial",
		"static func _color_of",
		"static func _dict_of"
	]:
		assert_eq(aura_src.find(gone), -1, "StarAura 不再保留已迁出实现：%s" % gone)
	# 常量真值在 helper，StarAura 只留别名
	assert_ne(aura_src.find("const MAX_ALPHA := StarAuraTable.MAX_ALPHA"), -1, "常量别名指回 helper")
	assert_ne(norm_src.find("const MAX_ALPHA := 0.4"), -1, "真值留在 helper（StarAuraNorm）")
	assert_ne(
		table_src.find("const MAX_ALPHA := StarAuraSpec.MAX_ALPHA"), -1, "表留别名指回 StarAuraSpec"
	)
	# 薄委托结果与 helper 同值（同一份表/贴图）
	assert_eq(StarAura.spec_for(3), StarAuraTable.spec_for(3))
	assert_eq(StarAura.soft_texture(), StarAuraTable.soft_texture())
	assert_true(StarAura.is_valid_table(_raw_table()))
	assert_eq(
		StarAura.soft_layers_of(StarAura.spec_for(3)["glow"]),
		StarAuraTable.soft_layers_of(StarAura.spec_for(3)["glow"])
	)
