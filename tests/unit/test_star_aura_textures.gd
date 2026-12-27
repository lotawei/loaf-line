extends GutTest

## view/star_aura_textures.gd（从 view/star_aura_table.gd 的径向贴图块拆出的纯静态贴图生成）直测：
## 贴图像素 sha256 基线、缓存/渐变契约、剖面函数、常量别名与薄委托同源、源码契约。
## 行为、常量数值、渐变与像素数据与拆分前逐字节一致：不改表数据、不改画面。

const TEX_SRC := "res://view/star_aura_textures.gd"
const TABLE_SRC := "res://view/star_aura_table.gd"
## 拆分前（StarAuraTable 实现）四张贴图的像素基线：get_image().get_data() 的 sha256
const PIXEL_SHA := {
	"soft": "ff64755294003ef82c5fc574dddb05b2c80e84dd04c6c77dafa3a92e96e53d87",
	"pool": "8195a49761bb3ed8d3bbc7e466f67897cc9770409d82f7ad401f5cd5c7983ca9",
	"ring": "12b88706af73e972addee3b8ed7b71a58da6afada6f7b1e99c119385aa648d48",
	"dot": "f9c05f82556c070c215a3c19c071d7bc2aadd5008fed76be2ec658f2c729ce3f",
}


func _texture(key: String) -> GradientTexture2D:
	match key:
		"soft":
			return StarAuraTextures.soft_texture()
		"pool":
			return StarAuraTextures.pool_texture()
		"ring":
			return StarAuraTextures.ring_texture()
		_:
			return StarAuraTextures.dot_texture()


func _pixel_sha(tex: GradientTexture2D) -> String:
	# GUT 的 dummy 渲染器下 GradientTexture2D.get_image() 可能为 null（贴图没有像素存储），
	# 拿不到就返回空串，由调用方退化为渐变描述子基线。
	var img: Image = tex.get_image()
	if img == null:
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(img.get_data())
	return ctx.finish().hex_encode()


func test_texture_pixels_match_pre_split_baseline() -> void:
	var checked := 0
	for key in PIXEL_SHA:
		var sha := _pixel_sha(_texture(key))
		if sha != "":
			checked += 1
			assert_eq(sha, PIXEL_SHA[key], "%s 贴图像素不变" % key)
	assert_true(
		checked == 0 or checked == PIXEL_SHA.size(), "要么四张都拿到像素图核对 sha256、要么整体退化（实际 %d/4）" % checked
	)


func test_gradient_color_stops_baseline() -> void:
	# 像素 sha256 之外再锁一层纯数据的色标基线（与渲染器无关，任何环境都跑）。
	var soft := StarAuraTextures.soft_texture()
	assert_eq(soft.gradient.offsets.size(), 6, "柔光 6 色标")
	assert_almost_eq(soft.gradient.offsets[2], 0.52, 0.0001, "柔光最亮半径 0.52")
	assert_eq(soft.gradient.colors[0].a, 0.0, "柔光中心 0")
	assert_eq(soft.gradient.colors[5].a, 0.0, "柔光边缘 0")
	var pool := StarAuraTextures.pool_texture()
	assert_eq(pool.gradient.offsets.size(), 11, "光池 11 色标")
	assert_eq(pool.gradient.colors[0].a, 1.0, "光池中心 1")
	assert_almost_eq(pool.gradient.colors[5].a, 0.852, 0.0001, "光池 0.5 半径 0.852")
	assert_eq(pool.gradient.colors[10].a, 0.0, "光池边缘 0")
	var ring := StarAuraTextures.ring_texture()
	assert_eq(ring.gradient.offsets, PackedFloat32Array([0.0, 0.42, 0.56, 0.72, 0.86, 1.0]))
	assert_almost_eq(ring.gradient.colors[3].a, 0.86, 0.0001, "柔环 0.72 半径处最亮")
	assert_almost_eq(ring.gradient.colors[2].a, 0.12, 0.0001, "柔环 0.56 半径处 0.12")
	assert_almost_eq(ring.gradient.colors[4].a, 0.16, 0.0001, "柔环 0.86 半径处 0.16")
	var dot := StarAuraTextures.dot_texture()
	assert_eq(dot.gradient.offsets, PackedFloat32Array([0.0, 1.0]), "光点 2 色标")
	assert_eq(dot.gradient.colors[0], Color.WHITE)
	assert_eq(dot.gradient.colors[1].a, 0.0)


func test_textures_cache_and_gradient_shape() -> void:
	for tex in [
		StarAuraTextures.soft_texture(),
		StarAuraTextures.pool_texture(),
		StarAuraTextures.ring_texture(),
		StarAuraTextures.dot_texture()
	]:
		assert_not_null(tex)
		assert_eq(tex.fill, GradientTexture2D.FILL_RADIAL, "径向填充")
		assert_eq(tex.fill_from, Vector2(0.5, 0.5))
		assert_eq(tex.fill_to, Vector2(1.0, 0.5))
		assert_eq(tex.width, tex.height, "贴图正方形")
	assert_eq(StarAuraTextures.soft_texture(), StarAuraTextures.soft_texture(), "缓存返回同一实例")
	assert_eq(StarAuraTextures.pool_texture(), StarAuraTextures.pool_texture())
	assert_eq(StarAuraTextures.ring_texture(), StarAuraTextures.ring_texture())
	assert_eq(StarAuraTextures.dot_texture(), StarAuraTextures.dot_texture())
	assert_eq(StarAuraTextures.soft_texture().width, 128)
	assert_eq(StarAuraTextures.pool_texture().width, 128)
	assert_eq(StarAuraTextures.ring_texture().width, 128)
	assert_eq(StarAuraTextures.dot_texture().width, 48)
	var soft := StarAuraTextures.soft_texture()
	assert_eq(soft.gradient.offsets.size(), StarAuraTextures.SOFT_STOPS.size())
	for i in StarAuraTextures.SOFT_STOPS.size():
		assert_almost_eq(soft.gradient.offsets[i], float(StarAuraTextures.SOFT_STOPS[i]), 0.0001)
		assert_almost_eq(soft.gradient.colors[i].a, float(StarAuraTextures.SOFT_LEVELS[i]), 0.0001)
	var pool := StarAuraTextures.pool_texture()
	assert_eq(pool.gradient.offsets.size(), StarAuraTextures.POOL_STOPS.size())
	for i in StarAuraTextures.POOL_STOPS.size():
		assert_almost_eq(pool.gradient.offsets[i], float(StarAuraTextures.POOL_STOPS[i]), 0.0001)
		assert_almost_eq(pool.gradient.colors[i].a, float(StarAuraTextures.POOL_LEVELS[i]), 0.0001)
	assert_eq(StarAuraTextures.ring_texture().gradient.offsets.size(), 6, "柔环 6 色标")
	assert_eq(StarAuraTextures.dot_texture().gradient.offsets.size(), 2, "光点 2 色标")


func test_radial_builder_matches_requested_pixels() -> void:
	var stops := Gradient.new()
	stops.offsets = PackedFloat32Array([0.0, 1.0])
	stops.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var tex := StarAuraTextures._radial(stops, 48)
	assert_eq(tex.width, 48)
	assert_eq(tex.height, 48)
	assert_eq(tex.gradient, stops)
	assert_eq(tex.fill, GradientTexture2D.FILL_RADIAL)
	assert_eq(tex.fill_from, Vector2(0.5, 0.5))
	assert_eq(tex.fill_to, Vector2(1.0, 0.5))
	var other := StarAuraTextures._radial(stops, 16)
	assert_eq(other.width, 16, "尺寸跟随入参")


func test_profile_levels_follow_stops() -> void:
	assert_almost_eq(StarAuraTextures.soft_level(0.0), 0.0, 0.0001, "soft_level(0)=0")
	assert_almost_eq(StarAuraTextures.soft_level(1.0), 0.0, 0.0001, "soft_level(1)=0")
	assert_almost_eq(StarAuraTextures.soft_level(-0.5), 0.0, 0.0001, "soft_level 负值夹 0")
	assert_almost_eq(StarAuraTextures.soft_level(2.0), 0.0, 0.0001, "soft_level 越界夹 0")
	assert_almost_eq(StarAuraTextures.soft_level(0.52), 1.0, 0.01, "soft_level 峰值在 0.52")
	assert_lte(StarAuraTextures.soft_level(0.2), StarAuraTextures.soft_level(0.4), "前段单调升")
	assert_lte(StarAuraTextures.soft_level(0.7), StarAuraTextures.soft_level(0.6), "后段单调降")
	assert_almost_eq(StarAuraTextures.pool_level(0.0), 1.0, 0.0001, "pool_level(0)=1")
	assert_almost_eq(StarAuraTextures.pool_level(1.0), 0.0, 0.0001, "pool_level(1)=0")
	assert_almost_eq(StarAuraTextures.pool_level(0.5), 0.852, 0.001, "pool_level 0.5 采样值不变")
	var prev := 1.0
	var u := 0.0
	while u <= 1.0:
		var sample := StarAuraTextures.pool_level(u)
		assert_lte(sample, prev + 0.0001, "pool_level 单调不回升：u=%s" % u)
		prev = sample
		u += 0.05


func test_table_const_aliases_point_home() -> void:
	assert_eq(StarAuraTable.SOFT_STOPS, StarAuraTextures.SOFT_STOPS, "SOFT_STOPS 别名同源")
	assert_eq(StarAuraTable.SOFT_LEVELS, StarAuraTextures.SOFT_LEVELS, "SOFT_LEVELS 别名同源")
	assert_eq(StarAuraTable.POOL_STOPS, StarAuraTextures.POOL_STOPS, "POOL_STOPS 别名同源")
	assert_eq(StarAuraTable.POOL_LEVELS, StarAuraTextures.POOL_LEVELS, "POOL_LEVELS 别名同源")
	assert_eq(StarAuraTextures.SOFT_STOPS.size(), 6)
	assert_eq(StarAuraTextures.SOFT_LEVELS.size(), 6)
	assert_eq(StarAuraTextures.POOL_STOPS.size(), 11)
	assert_eq(StarAuraTextures.POOL_LEVELS.size(), 11)
	assert_almost_eq(float(StarAuraTextures.SOFT_LEVELS[2]), 1.0, 0.0001, "柔光峰值色标")
	assert_almost_eq(float(StarAuraTextures.POOL_LEVELS[0]), 1.0, 0.0001, "光池中心色标")


func test_thin_delegates_share_instances_and_values() -> void:
	assert_eq(StarAuraTable.soft_texture(), StarAuraTextures.soft_texture(), "薄委托返回同一贴图实例")
	assert_eq(StarAuraTable.pool_texture(), StarAuraTextures.pool_texture())
	assert_eq(StarAuraTable.ring_texture(), StarAuraTextures.ring_texture())
	assert_eq(StarAuraTable.dot_texture(), StarAuraTextures.dot_texture())
	assert_eq(StarAuraTable.soft_level(0.3), StarAuraTextures.soft_level(0.3), "soft_level 同值")
	assert_eq(StarAuraTable.pool_level(0.3), StarAuraTextures.pool_level(0.3), "pool_level 同值")
	var stops := Gradient.new()
	stops.offsets = PackedFloat32Array([0.0, 1.0])
	stops.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var via_table := StarAuraTable._radial(stops, 32)
	var direct := StarAuraTextures._radial(stops, 32)
	assert_eq(via_table.width, direct.width)
	assert_eq(via_table.fill, direct.fill)


func test_source_contract_and_no_reverse_refs() -> void:
	var tex_src := FileAccess.get_file_as_string(TEX_SRC)
	var table_src := FileAccess.get_file_as_string(TABLE_SRC)
	assert_ne(tex_src, "", "读到 star_aura_textures.gd")
	assert_ne(table_src, "", "读到 star_aura_table.gd")
	assert_ne(tex_src.find("class_name StarAuraTextures"), -1, "helper 声明 class_name")
	assert_ne(table_src.find("class_name StarAuraTable"), -1)
	# 贴图块不反向引用表/渲染类（避免 class_name 循环），也不碰节点树
	var re := RegEx.new()
	re.compile("(:\\s*StarAura(Table)?\\b|->\\s*StarAura(Table)?\\b|\\bStarAura(Table)?\\.)")
	assert_null(re.search(tex_src), "贴图块不反向引用 StarAuraTable / StarAura")
	assert_eq(tex_src.find("Node"), -1, "贴图块不碰节点树")
	assert_eq(tex_src.find("is_valid_table"), -1, "表校验实现不回流贴图块")
	assert_eq(tex_src.find("_normalize_glow"), -1, "规格归一化不回流贴图块")
	# 真值在贴图块，表只留别名 + 薄委托
	assert_ne(
		tex_src.find("const SOFT_STOPS := [0.0, 0.28, 0.52, 0.74, 0.9, 1.0]"),
		-1,
		"SOFT_STOPS 真值在贴图块"
	)
	assert_ne(tex_src.find("const POOL_STOPS := ["), -1, "POOL_STOPS 真值在贴图块")
	for alias in [
		"const SOFT_STOPS := StarAuraTextures.SOFT_STOPS",
		"const SOFT_LEVELS := StarAuraTextures.SOFT_LEVELS",
		"const POOL_STOPS := StarAuraTextures.POOL_STOPS",
		"const POOL_LEVELS := StarAuraTextures.POOL_LEVELS",
		"return StarAuraTextures.soft_texture()",
		"return StarAuraTextures.pool_texture()",
		"return StarAuraTextures.ring_texture()",
		"return StarAuraTextures.dot_texture()",
		"return StarAuraTextures.soft_level(ratio)",
		"return StarAuraTextures.pool_level(ratio)",
		"return StarAuraTextures._radial(stops, pixels)",
	]:
		assert_ne(table_src.find(alias), -1, "StarAuraTable 保留别名/薄委托：%s" % alias)
	# 已迁出的贴图实现不该留在表里
	for gone in [
		"static var _soft_tex",
		"static var _pool_tex",
		"static var _ring_tex",
		"static var _dot_tex",
		"GradientTexture2D.FILL_RADIAL",
		"Gradient.new()",
	]:
		assert_eq(table_src.find(gone), -1, "StarAuraTable 不再保留贴图实现：%s" % gone)
	var table_lines := table_src.split("\n").size()
	assert_true(table_lines <= 420, "star_aura_table.gd 降到 ≤420 行（实际 %d）" % table_lines)
	# 表早先那批契约仍在
	var spec_src := FileAccess.get_file_as_string("res://view/star_aura_spec.gd")
	assert_ne(spec_src.find("const MAX_ALPHA := 0.4"), -1, "表常量真值迁到 StarAuraSpec")
	assert_ne(
		table_src.find("const MAX_ALPHA := StarAuraSpec.MAX_ALPHA"), -1, "表留别名指回 StarAuraSpec"
	)
	assert_true(table_src.find("static func is_valid_table") != -1, "表校验实现留在表里")
