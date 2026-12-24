extends GutTest

## bench-nest-raster-extract 契约：BenchNestArt 的纯像素栅格化块（调色板 / 静态贴图缓存 /
## prewarm / 逐像素合成 _raster_nest / 悬停提亮 _hover_rim / 窝沿草芽 _tuft_into）
## 原样迁到 BenchNestRaster（view/bench_nest_raster.gd，全 static、不碰节点、不反向引用）；
## bench_nest_art.gd 只留 _ready / set_state / set_hover / set_pressed / _draw / _nest_tex
## 与同名薄委托 + PALETTE 别名。
## 逐状态 × seed × 悬停的贴图像素 sha256 与拆分前逐字节一致（基线锁在 _DIGESTS）。

const ART_SRC := "res://view/bench_nest_art.gd"
const RASTER_SRC := "res://view/bench_nest_raster.gd"
const CENTER := Vector2(38.0, 61.0)
const SEEDS := [7919, 8050, 8574]

const _DIGESTS := {
	"empty|7919|0": "3dd556a03317cd8a242e0df03d0abc875e717981e15d4adcbba6c1830583e019",
	"empty|7919|1": "7deada2873581ede24bb53f075c9e8ae1c84519e3d677dc0d96118e8be1bf7ef",
	"empty|8050|0": "20c96c7a8c8682744f875aad72d9c6907a1242719c300a7deb997808eb6acd29",
	"empty|8050|1": "7e10ae8f77f2c4239793ceb8cbc3df3ad9ccabd345dd3ba6907d5a7649b7db65",
	"empty|8574|0": "f9d53f068da94f92aac90d868ba11cdf186dd4a3612742e61ba66159c9a09666",
	"empty|8574|1": "85bc041e82723bc42a5e241eca485d11fc7aecdb5fc58a4db58329e4ada13825",
	"occupied|7919|0": "fa8d7c19b12bda9a1c47acf4dd30fe6502e70a9142fadfb205c77c151ec5b6a9",
	"occupied|7919|1": "6de09a665fac25a4a89da9dcfc0d441596ec8232086aae6295d56b711ca0f33b",
	"occupied|8050|0": "8ade5a57543b6c33c92165c750f987715c364482feb924bf4c8d7453e583a4d8",
	"occupied|8050|1": "883a2b7a887b839f6b2b644809124a8980e646fa1a74fa8906d4464e3684d2f2",
	"occupied|8574|0": "fcc940221a75c7971abb074ec75e8b9847c9672f4954ad83e2bc72879bc4a91c",
	"occupied|8574|1": "aa4939a8e74e8f1372baf9afffd72a74f175da56b3cfdb62eae6c5ff9af27b56",
	"selected|7919|0": "34695dba7f4d2f339cb592c5578ba58ab96fa29013adf67a96c37fdd476c0938",
	"selected|7919|1": "34695dba7f4d2f339cb592c5578ba58ab96fa29013adf67a96c37fdd476c0938",
	"selected|8050|0": "41607ba37b0ce0222f4970a92bc6f4053a3604d40bdf0b7fd5caa2c9a375df28",
	"selected|8050|1": "41607ba37b0ce0222f4970a92bc6f4053a3604d40bdf0b7fd5caa2c9a375df28",
	"selected|8574|0": "a1ce589a74228f6a7bfe0ab2263ccf8120d0eb67f7d7225b82e5cb24a228f5a6",
	"selected|8574|1": "a1ce589a74228f6a7bfe0ab2263ccf8120d0eb67f7d7225b82e5cb24a228f5a6",
}


func _digest(tex: Texture2D) -> String:
	var img: Image = tex.get_image()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(img.get_data())
	return ctx.finish().hex_encode()


func _pack(state_name: String, seed_v: int, hovered: bool) -> Dictionary:
	return BenchNestRaster._nest_tex_cached(state_name, seed_v, CENTER, hovered)


func test_state_pixel_sha256_baseline() -> void:
	for state_name in ["empty", "occupied", "selected"]:
		for seed_v in SEEDS:
			for hv in [false, true]:
				var key := "%s|%d|%d" % [state_name, seed_v, 1 if hv else 0]
				var pack := _pack(state_name, seed_v, hv)
				var tex: Texture2D = pack["tex"] as Texture2D
				assert_not_null(tex, "%s 生成贴图" % key)
				assert_eq(_digest(tex), _DIGESTS[key], "%s 像素 sha256 与拆分前逐字节一致" % key)
	# 尺寸 / origin 基线（空窝扁 91×67，有棋子/选中 91×90）
	var empty_pack := _pack("empty", 7919, false)
	assert_eq((empty_pack["tex"] as Texture2D).get_size(), Vector2(91, 67), "空窝贴图 91×67")
	var eo: Vector2 = empty_pack["origin"]
	assert_almost_eq(eo.x, -45.23712, 0.001, "空窝 origin.x 基线")
	assert_almost_eq(eo.y, -30.53768, 0.001, "空窝 origin.y 基线")
	var occ_pack := _pack("occupied", 7919, false)
	assert_eq((occ_pack["tex"] as Texture2D).get_size(), Vector2(91, 90), "草垫贴图 91×90")
	var oo: Vector2 = occ_pack["origin"]
	assert_almost_eq(oo.x, -45.23712, 0.001, "草垫 origin.x 基线")
	assert_almost_eq(oo.y, -39.07768, 0.001, "草垫 origin.y 基线")


func test_same_params_identical_and_variants_differ() -> void:
	var a := _pack("occupied", 8050, true)
	var b := _pack("occupied", 8050, true)
	assert_eq(_digest(a["tex"]), _digest(b["tex"]), "同参数两次生成像素一致")
	assert_eq(a["origin"], b["origin"], "同参数 origin 一致")
	assert_ne(_digest(_pack("occupied", 8050, false)["tex"]), _digest(a["tex"]), "悬停提亮改变了草垫像素")
	assert_ne(
		_digest(_pack("occupied", 7919, false)["tex"]),
		_digest(_pack("occupied", 8574, false)["tex"]),
		"不同 seed 的窝形状不同"
	)
	assert_ne(
		_digest(_pack("empty", 7919, false)["tex"]),
		_digest(_pack("occupied", 7919, false)["tex"]),
		"空窝 / 有棋子两套调色板不同"
	)
	# 选中态本身是焦糖亮窝：悬停不再叠提亮层（像素与不悬停一致）
	assert_eq(
		_digest(_pack("selected", 7919, true)["tex"]),
		_digest(_pack("selected", 7919, false)["tex"]),
		"selected 悬停不叠提亮"
	)


func test_cache_key_and_prewarm_contract() -> void:
	BenchNestRaster._tex_cache.clear()
	var first := _pack("empty", 7919, false)
	assert_eq(BenchNestRaster._tex_cache.size(), 1, "首次生成写入缓存 1 条")
	assert_true(
		BenchNestRaster._tex_cache.has("empty|7919|38.0|61.0|0"), "缓存键格式 state|seed|x.y|y.y|hover"
	)
	var second := _pack("empty", 7919, false)
	assert_eq(BenchNestRaster._tex_cache.size(), 1, "同键二次调用不新增缓存")
	assert_eq(second["tex"], first["tex"], "缓存命中返回同一贴图实例")
	# prewarm：空窝槽 0 → center=(38, 61)、seed=7919；有棋子槽 2 → center=(38, 56)、seed=7919+262
	BenchNestArt.prewarm("empty", 0)
	assert_eq(BenchNestRaster._tex_cache.size(), 1, "prewarm 已存在的键不重复生成")
	BenchNestArt.prewarm("occupied", 2)
	assert_true(
		BenchNestRaster._tex_cache.has("occupied|8181|38.0|56.0|0"),
		"prewarm 有棋子格：窝心上挪 6px + seed 7919+slot*131"
	)
	BenchNestArt.prewarm("selected", 3)
	assert_true(BenchNestRaster._tex_cache.has("selected|8312|38.0|56.0|0"), "prewarm 选中格同样上挪 6px")
	var grew := BenchNestRaster._tex_cache.size()
	BenchNestArt.prewarm("occupied", 2)
	assert_eq(BenchNestRaster._tex_cache.size(), grew, "重复 prewarm 不再长缓存")


func test_max_factor_and_tuft_baseline() -> void:
	var tbl := PackedFloat32Array([0.10, 0.55, 0.25])
	assert_almost_eq(BenchNestRaster._max_factor(tbl), 0.55, 0.0001, "_max_factor 取最大值")
	assert_eq(BenchNestRaster._max_factor(PackedFloat32Array()), 0.0, "空表 max 为 0")
	# _tuft_into：20×20 画布中心点竖叶，覆盖区域有 alpha、两次一致、画布外不崩不改
	var a := PackedFloat32Array()
	a.resize(20 * 20 * 4)
	var b := PackedFloat32Array()
	b.resize(20 * 20 * 4)
	var col := Color("7DAF5A")
	BenchNestRaster._tuft_into(
		a, 20, 20, Vector2.ZERO, Vector2(10, 10), Vector2(0, -1), 4.0, 2.0, col
	)
	BenchNestRaster._tuft_into(
		b, 20, 20, Vector2.ZERO, Vector2(10, 10), Vector2(0, -1), 4.0, 2.0, col
	)
	assert_eq(a, b, "_tuft_into 同参两次逐字节一致")
	var painted := 0
	for i in 20 * 20:
		if a[i * 4 + 3] > 0.0:
			painted += 1
	assert_gt(painted, 20, "草芽在画布内落下了像素")
	assert_almost_eq(a[(10 * 20 + 10) * 4 + 3], 1.0, 0.05, "草芽中心 alpha 接近满覆盖")
	var before := a.duplicate()
	BenchNestRaster._tuft_into(
		a, 20, 20, Vector2.ZERO, Vector2(-100, -100), Vector2(0, -1), 4.0, 2.0, col
	)
	assert_eq(a, before, "完全在画布外的草芽不越界不改缓冲")
	# _hover_rim：悬停提亮只在窝沿外包内落 alpha（对空缓冲写入浅奶白覆盖率）
	var buf := PackedFloat32Array()
	buf.resize(8 * 8 * 4)
	var rim_tbl := FlatBlob.factor_table(7919 + 7, 0.10)
	BenchNestRaster._hover_rim(buf, 8, 8, Vector2.ZERO, Vector2(4, 4), Vector2(3, 3), rim_tbl)
	var hit := 0
	for i in 8 * 8:
		if buf[i * 4 + 3] > 0.0:
			hit += 1
	assert_gt(hit, 0, "悬停提亮在窝沿外包内落了像素")


func test_thin_delegates_and_source_contract() -> void:
	var art_src := FileAccess.get_file_as_string(ART_SRC)
	var raster_src := FileAccess.get_file_as_string(RASTER_SRC)
	assert_ne(art_src, "", "读到 bench_nest_art.gd")
	assert_ne(raster_src, "", "读到 bench_nest_raster.gd")
	assert_ne(raster_src.find("class_name BenchNestRaster"), -1, "helper 声明 class_name")
	for needle in [
		"BenchNestRaster._nest_tex_cached(state_name, seed_v, center, hovered_flag)",
		"BenchNestRaster.prewarm(state_name, slot_index, box)",
		"BenchNestRaster._max_factor(tbl)",
		"BenchNestRaster._raster_nest(",
		"BenchNestRaster._hover_rim(buf, w, h, origin, rim_center, rim_half, rim_tbl)",
		"BenchNestRaster._tuft_into(buf, w, h, origin, mid, dir, half_len, across, col)",
		"const PALETTE := BenchNestRaster.PALETTE",
	]:
		assert_ne(art_src.find(needle), -1, "BenchNestArt 保留薄委托/常量别名：%s" % needle)
	for kept in [
		"func _ready() -> void:",
		"func set_state(state_name: String) -> void:",
		"func set_hover(value: bool) -> void:",
		"func set_pressed(value: bool) -> void:",
		"func _draw() -> void:",
		"func _nest_tex(center: Vector2) -> Dictionary:",
		"static func prewarm(",
	]:
		assert_ne(art_src.find(kept), -1, "节点行为留在 BenchNestArt：%s" % kept)
	# 已迁出的栅格化实现不再留在宿主
	var art_code: Array[String] = []
	for line in art_src.split("\n"):
		var stripped := (line as String).strip_edges()
		if stripped.begins_with("#"):
			continue
		art_code.append(line)
	var art_body := "\n".join(art_code)
	for gone in [
		"buf[o4]",
		"rng.seed",
		"ImageTexture.create_from_image",
		"FlatBlob.factor_table",
		"static var _tex_cache",
		"atan2(",
	]:
		assert_eq(art_body.find(gone), -1, "已迁出的栅格化实现不再留在 BenchNestArt：%s" % gone)
	# helper 不反向引用宿主（避免 class_name 循环），也不碰节点/画布
	var raster_code: Array[String] = []
	for line in raster_src.split("\n"):
		var stripped := (line as String).strip_edges()
		if stripped.begins_with("#"):
			continue
		raster_code.append(line)
	var raster_body := "\n".join(raster_code)
	var re := RegEx.new()
	re.compile("\\bBenchNestArt\\b")
	assert_null(re.search(raster_body), "helper 不反向引用 BenchNestArt")
	for forbidden in ["queue_redraw(", "draw_texture(", "extends Control", "extends Node"]:
		assert_eq(raster_body.find(forbidden), -1, "helper 不碰节点：%s" % forbidden)
	assert_ne(raster_src.find("static func prewarm("), -1, "helper 承接 static prewarm")
	assert_ne(raster_src.find("static func _raster_nest("), -1, "helper 承接 _raster_nest")
	var art_lines := art_src.split("\n").size()
	assert_true(art_lines <= 280, "bench_nest_art.gd 降到 ≤280 行（实际 %d）" % art_lines)
	var raster_lines := raster_src.split("\n").size()
	assert_true(raster_lines > 200, "helper 承接了栅格化块（实际 %d 行）" % raster_lines)


func test_delegates_match_helper_on_real_node() -> void:
	BenchNestRaster._tex_cache.clear()
	assert_eq(BenchNestArt.PALETTE, BenchNestRaster.PALETTE, "PALETTE 常量别名与 helper 同源")
	var via_delegate := BenchNestArt._nest_tex_cached("occupied", 7919, CENTER, true)
	var via_helper := BenchNestRaster._nest_tex_cached("occupied", 7919, CENTER, true)
	assert_eq(via_delegate["tex"], via_helper["tex"], "_nest_tex_cached 薄委托返回同一贴图")
	assert_eq(
		BenchNestArt._max_factor(PackedFloat32Array([0.2, 0.9])),
		BenchNestRaster._max_factor(PackedFloat32Array([0.2, 0.9])),
		"_max_factor 薄委托与 helper 同值"
	)
	var node := BenchNestArt.new()
	node.set_state("occupied")
	node.seed_val = 7919
	node.set_hover(true)
	assert_eq(node.state, "occupied", "set_state 写入状态")
	assert_true(node.hovered, "set_hover 写入悬停")
	var pack := node._nest_tex(CENTER)
	assert_eq(pack["tex"], via_helper["tex"], "节点 _nest_tex 走同一缓存贴图")
	node.set_state("bogus_state")
	assert_eq(node.state, "empty", "未知状态回落 empty（PALETTE 别名可查）")
	node.free()
