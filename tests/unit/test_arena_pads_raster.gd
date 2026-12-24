extends GutTest

## arena-pads-raster-extract 契约：ArenaPadsDraw 的纯像素栅格化块（贴图静态缓存 / _pad_tex /
## 六层逐像素合成 _raster_base / prewarm / _col / _blade_into）原样迁到 ArenaPadsRaster
## （view/arena_pads_raster.gd，全 static、入参只有数值/字符串/字典、不碰节点、不反向引用）；
## arena_pads_draw.gd 只留节点绘制（_ready / pad_specs / pad_count / _spec_seed / _draw / _draw_pad）
## 与同名 static 薄委托 + 常量别名。
## 逐 side × slot × stage 尺寸 × seed 的贴图 sha256 与拆分前逐字节一致（基线锁在 _DIGESTS）。

const DRAW_SRC := "res://view/arena_pads_draw.gd"
const RASTER_SRC := "res://view/arena_pads_raster.gd"
const STAGE_SIZES := [Vector2(702.0, 806.0), Vector2(702.0, 606.0)]
const SEEDS := [20261215, 20261299]

const _DIGESTS := {
	"enemy|0|702x606|20261215": "e3f12e86c22d6d5600b5e1e0366322f297d1aa7a36d6a8be9b9132928c807c67",
	"enemy|0|702x606|20261299": "19f265d4bacccf47b97a1ad131a5799e95f19b3b0c37f417e2857017aa314a78",
	"enemy|0|702x806|20261215": "28192547c88834da22e026cafa5bdfa127f5af8293b4137da0ddaf6298ac1d9b",
	"enemy|0|702x806|20261299": "a2139851414313ff1458c411ea8347370e6dbfef70084a8b0d6d983f018042f3",
	"enemy|1|702x606|20261215": "1577d0d8eae4ac5aa2d7adf82d21bd020e82f8dcc39459bef425026cf02b70ce",
	"enemy|1|702x606|20261299": "240d4fbae2907db8e1363dd5ff38428e75092bf4f1e55c7cf4add6f29620fb44",
	"enemy|1|702x806|20261215": "823ccd08837caa6787e22eabcaaa8c8d31a60916c3f8a2201d195aaa04b53009",
	"enemy|1|702x806|20261299": "5206845a4b516e097f9096da976e82827e5ad64a4fa5e84b2c99af7b37c7281b",
	"enemy|2|702x606|20261215": "df1b87ea39b7932b7c8be80f572f835aa36b31380cf6422791bd5e6ac594c7ae",
	"enemy|2|702x606|20261299": "06554f443ad266dde7d3299ce15a7968070a046efc466da9fe8c46a7a7bbf6eb",
	"enemy|2|702x806|20261215": "1bf5833c3a4528b6d36f3cbeefb7d3d16b2219dd1cbf32fcbc7122a1b17615a1",
	"enemy|2|702x806|20261299": "376ee391ddbf49d76333d9dda8a19310fab8c38407bde8a4941ec7a4584a7389",
	"enemy|3|702x606|20261215": "85745e7e7b87cc1a42e831911b66b73a00ef11df4c60c761d799e46c98e0efb4",
	"enemy|3|702x606|20261299": "b424d4be1a0b093d275251264c68b11ed12df127e2ce9ecc011f722053540c47",
	"enemy|3|702x806|20261215": "966ba6fc30d89ee083ea02fd2050b0788a3d8ce15ded78375205422058b64502",
	"enemy|3|702x806|20261299": "a50c9f7d176cf5e51c71f7aa44b2923a3bedee1aea0914a04472e217b846d9a7",
	"enemy|4|702x606|20261215": "c25d09caccc6990574c97db3fca093c2d3d676e816ec672663846b6e8231c049",
	"enemy|4|702x606|20261299": "210a02d7a0286c3d6c8dcefc941e8fc9322d477bac6f7c6686133c0a894f17cd",
	"enemy|4|702x806|20261215": "45898607332880efa917a52382029eba2e44b125090974481d1e9f0c7bb4e5a4",
	"enemy|4|702x806|20261299": "0a11e9b5c6029eecac3725f9c55c6c9f6254b2fd54f46fd31b35224c8699feef",
	"player|0|702x606|20261215": "706ff4caa31530a7db7c3c58e92a4bc07145376f04ec8802ca88765b71b649d4",
	"player|0|702x606|20261299": "cd40580bc5bca37ca4038846f86625f9b5255040191d9c1d9186355894a2ac95",
	"player|0|702x806|20261215": "9af676d567ebf3f188bafbe518fe13705ad032d63840fe762e32a52a4f598d91",
	"player|0|702x806|20261299": "743a8a4f5a517d8b70c56df6464963c8f89e6ead184b3d187066825362c43b93",
	"player|1|702x606|20261215": "6dab6096e1712a8dd617566b3ddcf5664cf4a77448fe588df6f328e9dc00894c",
	"player|1|702x606|20261299": "1f75a61a6a37f155506ed0e7ea52af8dcc5cfabfff7513d91fc32e682e34286e",
	"player|1|702x806|20261215": "701352390b5e9d9dc69ce699ef612dae56b663783cbcf87b3b671adba0b8eb4a",
	"player|1|702x806|20261299": "902b24548e3703ff3a12bf6b27803c845360893ce45b245715e6b2659f8ed642",
	"player|2|702x606|20261215": "747db93fbc0eb4acfa8fe2687e2604b63a4f24a0a7c2dd252de73125727dab81",
	"player|2|702x606|20261299": "0c19d2ae9bceab380ddf8838090a643ebea0f61d5aa91b84cf9b910fb002d8a3",
	"player|2|702x806|20261215": "3c33c4d8b517b1282b5ab402d5e220f8a6428df8fce73813920f23dc82fd85b1",
	"player|2|702x806|20261299": "ae427c9a2628b8ade5b4245350d9859d834b204f3847edba6245751ff2f43b4a",
	"player|3|702x606|20261215": "c9892d2d4dac5dc7bb8ac52d165e9fb597a53fe654eb78b2c33bfbd47f048226",
	"player|3|702x606|20261299": "ed9880e66a6e47505c7976072478bbda666dc5245ba56fd1b3706c363b8c5538",
	"player|3|702x806|20261215": "9902dfbc59c9840ac468cfa6a8b5b113ef2f764ccd7199c70e0a129f39173ca1",
	"player|3|702x806|20261299": "772506c11118c8ff3c57c7b3490841d7fbc4d20e32df8a25133e1324dcdaaef2",
	"player|4|702x606|20261215": "067865fb395c32e1f64aeee86df9275d75254f06b754b505ac2e04e256fba159",
	"player|4|702x606|20261299": "bf48713b9c17b9d7fb9ba30eb32bf93a869f1b7c13662472c26de0f31c1cf247",
	"player|4|702x806|20261215": "389cac323fab5732b2d35b9a790351334cbbcd1f783be872fa86cfc2e04fc341",
	"player|4|702x806|20261299": "7747650957a33df2161bb9243578a693e841e7760a90353ba4299704ff59924a",
}


func _digest(tex: Texture2D) -> String:
	var img: Image = tex.get_image()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(img.get_data())
	return ctx.finish().hex_encode()


func _art(side: String) -> Array:
	var art := ArenaLayout.pad_art_for(side)
	var colors: Dictionary = (art.get("colors", {}) as Dictionary).get(side, {})
	return [art, colors]


func _pack(side: String, slot: int, stage_size: Vector2, base_seed: int) -> Dictionary:
	var ac := _art(side)
	var spec := {}
	for s in ArenaLayout.pad_specs(side, stage_size):
		if int(s["slot"]) == slot:
			spec = s
			break
	return ArenaPadsRaster._pad_tex(
		side, slot, spec["center"], spec["half"], ac[0], ac[1], base_seed
	)


func test_pad_pixel_sha256_baseline() -> void:
	for side in ["enemy", "player"]:
		for stage_size in STAGE_SIZES:
			for spec in ArenaLayout.pad_specs(side, stage_size):
				var slot := int(spec["slot"])
				for base_seed in SEEDS:
					ArenaPadsRaster._tex_cache.clear()
					var key := (
						"%s|%d|%dx%d|%d"
						% [side, slot, int(stage_size.x), int(stage_size.y), base_seed]
					)
					var pack := _pack(side, slot, stage_size, base_seed)
					var tex: Texture2D = pack["tex"] as Texture2D
					assert_not_null(tex, "%s 生成贴图" % key)
					assert_eq(_digest(tex), _DIGESTS[key], "%s 像素 sha256 与拆分前逐字节一致" % key)
	# 尺寸 / origin 基线（enemy 壁厚 15 比 player 13 高 2px；compact 尺寸更矮）
	ArenaPadsRaster._tex_cache.clear()
	var ep := _pack("enemy", 0, Vector2(702.0, 806.0), 20261215)
	assert_eq((ep["tex"] as Texture2D).get_size(), Vector2(166, 155), "enemy 0 贴图 166×155")
	var eo: Vector2 = ep["origin"]
	assert_almost_eq(eo.x, -82.8974, 0.001, "enemy 0 origin.x 基线")
	assert_almost_eq(eo.y, -69.9692, 0.001, "enemy 0 origin.y 基线")
	ArenaPadsRaster._tex_cache.clear()
	var pp := _pack("player", 0, Vector2(702.0, 806.0), 20261215)
	assert_eq((pp["tex"] as Texture2D).get_size(), Vector2(166, 153), "player 0 贴图 166×153")
	ArenaPadsRaster._tex_cache.clear()
	var pc := _pack("player", 4, Vector2(702.0, 606.0), 20261215)
	assert_eq((pc["tex"] as Texture2D).get_size(), Vector2(166, 126), "compact player 4 贴图 166×126")
	var co: Vector2 = pc["origin"]
	assert_almost_eq(co.y, -56.3292, 0.001, "compact origin.y 基线")


func test_same_params_identical_and_variants_differ() -> void:
	ArenaPadsRaster._tex_cache.clear()
	var a := _pack("player", 1, Vector2(702.0, 806.0), 20261215)
	var b := _pack("player", 1, Vector2(702.0, 806.0), 20261215)
	assert_eq(_digest(a["tex"]), _digest(b["tex"]), "同参数两次生成像素一致")
	assert_eq(a["origin"], b["origin"], "同参数 origin 一致")
	# 换 side / 换 slot / 换 seed / 换 stage 尺寸都改变贴图
	assert_ne(
		_digest(_pack("enemy", 1, Vector2(702.0, 806.0), 20261215)["tex"]),
		_digest(a["tex"]),
		"敌方土墩与我方草墩配色/壁厚不同"
	)
	ArenaPadsRaster._tex_cache.clear()
	var seed_a := _pack("player", 1, Vector2(702.0, 806.0), 20261215)
	ArenaPadsRaster._tex_cache.clear()
	var seed_b := _pack("player", 1, Vector2(702.0, 806.0), 20261299)
	assert_ne(_digest(seed_a["tex"]), _digest(seed_b["tex"]), "换 base_seed 形状不同")
	ArenaPadsRaster._tex_cache.clear()
	var compact := _pack("player", 1, Vector2(702.0, 606.0), 20261215)
	assert_ne(_digest(compact["tex"]), _digest(a["tex"]), "compact 尺寸贴图不同")


func test_cache_key_and_prewarm_contract() -> void:
	ArenaPadsRaster._tex_cache.clear()
	var first := _pack("enemy", 0, Vector2(702.0, 806.0), 20261215)
	assert_eq(ArenaPadsRaster._tex_cache.size(), 1, "首次生成写入缓存 1 条")
	assert_true(
		ArenaPadsRaster._tex_cache.has("enemy|0|442|290|55|44"),
		"缓存键格式 side|slot|center.x|center.y|half.x|half.y"
	)
	var second := _pack("enemy", 0, Vector2(702.0, 806.0), 20261215)
	assert_eq(ArenaPadsRaster._tex_cache.size(), 1, "同键二次调用不新增缓存")
	assert_eq(second["tex"], first["tex"], "缓存命中返回同一贴图实例")
	# prewarm：enemy slot 0（702×806）→ key enemy|0|442|290|55|44；player slot 3 → key player|3|351|653|55|44
	ArenaPadsDraw.prewarm("enemy", 0, Vector2(702.0, 806.0))
	assert_eq(ArenaPadsRaster._tex_cache.size(), 1, "prewarm 已存在的键不重复生成")
	ArenaPadsDraw.prewarm("player", 3, Vector2(702.0, 806.0))
	assert_true(
		ArenaPadsRaster._tex_cache.has("player|3|351|653|55|44"), "prewarm 按 ArenaLayout 站位算缓存键"
	)
	ArenaPadsDraw.prewarm("player", 2, Vector2(702.0, 606.0))
	assert_true(
		ArenaPadsRaster._tex_cache.has("player|2|512|491|55|33"), "prewarm compact 尺寸走 compact 站位"
	)
	var grew := ArenaPadsRaster._tex_cache.size()
	ArenaPadsDraw.prewarm("player", 3, Vector2(702.0, 806.0))
	assert_eq(ArenaPadsRaster._tex_cache.size(), grew, "重复 prewarm 不再长缓存")
	assert_eq(ArenaPadsDraw.SIDE_SALT, ArenaPadsRaster.SIDE_SALT, "SIDE_SALT 常量别名同源")
	assert_eq(ArenaPadsDraw.BLADE_MARGIN, ArenaPadsRaster.BLADE_MARGIN, "BLADE_MARGIN 常量别名同源")


func test_col_and_blade_into_baseline() -> void:
	assert_eq(
		ArenaPadsRaster._col({}, "wall", Color("6B4A32")), Color("6B4A32"), "缺 key 回落 fallback"
	)
	assert_eq(
		ArenaPadsRaster._col({"wall": "#123456"}, "wall", Color("6B4A32")),
		Color("#123456"),
		"有 key 取色表"
	)
	# _blade_into：20×20 画布中心竖叶，覆盖区域有 alpha、两次一致、画布外不崩不改
	var a := PackedFloat32Array()
	a.resize(20 * 20 * 4)
	var b := PackedFloat32Array()
	b.resize(20 * 20 * 4)
	var col := Color("8A9E52")
	ArenaPadsRaster._blade_into(
		a, 20, 20, Vector2.ZERO, Vector2(10, 10), Vector2(0, -1), 4.0, 2.0, col
	)
	ArenaPadsRaster._blade_into(
		b, 20, 20, Vector2.ZERO, Vector2(10, 10), Vector2(0, -1), 4.0, 2.0, col
	)
	assert_eq(a, b, "_blade_into 同参两次逐字节一致")
	var painted := 0
	for i in 20 * 20:
		if a[i * 4 + 3] > 0.0:
			painted += 1
	assert_gt(painted, 20, "草叶在画布内落下了像素")
	assert_almost_eq(a[(10 * 20 + 10) * 4 + 3], 1.0, 0.05, "草叶中心 alpha 接近满覆盖")
	var before := a.duplicate()
	ArenaPadsRaster._blade_into(
		a, 20, 20, Vector2.ZERO, Vector2(-100, -100), Vector2(0, -1), 4.0, 2.0, col
	)
	assert_eq(a, before, "完全在画布外的草叶不越界不改缓冲")


func test_thin_delegates_and_source_contract() -> void:
	var draw_src := FileAccess.get_file_as_string(DRAW_SRC)
	var raster_src := FileAccess.get_file_as_string(RASTER_SRC)
	assert_ne(draw_src, "", "读到 arena_pads_draw.gd")
	assert_ne(raster_src, "", "读到 arena_pads_raster.gd")
	assert_ne(raster_src.find("class_name ArenaPadsRaster"), -1, "helper 声明 class_name")
	for needle in [
		"ArenaPadsRaster._pad_tex(side, slot, center, half, art, colors, base_seed)",
		"ArenaPadsRaster._raster_base(",
		"ArenaPadsRaster.prewarm(side, slot, stage_size)",
		"ArenaPadsRaster._col(colors, key, fallback)",
		"ArenaPadsRaster._blade_into(buf, w, h, origin, mid, dir, half_len, across, col)",
		"const SIDE_SALT := ArenaPadsRaster.SIDE_SALT",
		"const BLADE_MARGIN := ArenaPadsRaster.BLADE_MARGIN",
	]:
		assert_ne(draw_src.find(needle), -1, "ArenaPadsDraw 保留薄委托/常量别名：%s" % needle)
	for kept in [
		"func _ready() -> void:",
		'func pad_specs(side: String = "") -> Array:',
		'func pad_count(side: String = "") -> int:',
		"func _spec_seed(side: String, slot: int, base_seed: int) -> int:",
		"func _draw() -> void:",
		"func _draw_pad(spec: Dictionary, art: Dictionary, colors: Dictionary) -> void:",
		"static func prewarm(",
	]:
		assert_ne(draw_src.find(kept), -1, "节点绘制留在 ArenaPadsDraw：%s" % kept)
	# 已迁出的栅格化实现不再留在宿主
	var draw_code: Array[String] = []
	for line in draw_src.split("\n"):
		var stripped := (line as String).strip_edges()
		if stripped.begins_with("#"):
			continue
		draw_code.append(line)
	var draw_body := "\n".join(draw_code)
	for gone in [
		"buf[o4]",
		"rng.seed",
		"ImageTexture.create_from_image",
		"FlatBlob.factor_table",
		"static var _tex_cache",
		"atan2(",
	]:
		assert_eq(draw_body.find(gone), -1, "已迁出的栅格化实现不再留在 ArenaPadsDraw：%s" % gone)
	# helper 不反向引用宿主（避免 class_name 循环），也不碰节点/画布
	var raster_code: Array[String] = []
	for line in raster_src.split("\n"):
		var stripped := (line as String).strip_edges()
		if stripped.begins_with("#"):
			continue
		raster_code.append(line)
	var raster_body := "\n".join(raster_code)
	var re := RegEx.new()
	re.compile("\\bArenaPadsDraw\\b")
	assert_null(re.search(raster_body), "helper 不反向引用 ArenaPadsDraw")
	for forbidden in ["queue_redraw(", "draw_texture(", "extends Control", "extends Node"]:
		assert_eq(raster_body.find(forbidden), -1, "helper 不碰节点：%s" % forbidden)
	assert_ne(raster_src.find("static func _pad_tex("), -1, "helper 承接 _pad_tex")
	assert_ne(raster_src.find("static func _raster_base("), -1, "helper 承接 _raster_base")
	assert_ne(raster_src.find("static func prewarm("), -1, "helper 承接 static prewarm")
	var draw_lines := draw_src.split("\n").size()
	assert_true(draw_lines <= 160, "arena_pads_draw.gd 降到 ≤160 行（实际 %d）" % draw_lines)
	var raster_lines := raster_src.split("\n").size()
	assert_true(raster_lines > 250, "helper 承接了栅格化块（实际 %d 行）" % raster_lines)


func test_delegates_match_helper_on_real_node() -> void:
	ArenaPadsRaster._tex_cache.clear()
	var pads := ArenaPadsDraw.new()
	add_child_autofree(pads)
	assert_eq(pads.pad_count("enemy"), 5, "敌方 5 个土墩")
	assert_eq(pads.pad_count("player"), 5, "我方 5 个草墩")
	assert_eq(pads.pad_count(), 10, "side 为空返回双方全部")
	assert_eq(
		pads._spec_seed("enemy", 2, 20261215), 20261215 + 101 + 2 * 997, "_spec_seed 走 SIDE_SALT"
	)
	assert_eq(pads._spec_seed("player", 0, 20261215), 20261215 + 211, "_spec_seed player 盐值")
	var via_delegate := ArenaPadsDraw._pad_tex(
		"enemy", 2, Vector2(512, 153), Vector2(55, 44), _art("enemy")[0], _art("enemy")[1], 20261215
	)
	var via_helper := ArenaPadsRaster._pad_tex(
		"enemy", 2, Vector2(512, 153), Vector2(55, 44), _art("enemy")[0], _art("enemy")[1], 20261215
	)
	assert_eq(via_delegate["tex"], via_helper["tex"], "_pad_tex 薄委托返回同一缓存贴图")
	assert_eq(
		ArenaPadsDraw._col({"blade": "#8A9E52"}, "blade", Color.BLACK),
		ArenaPadsRaster._col({"blade": "#8A9E52"}, "blade", Color.BLACK),
		"_col 薄委托与 helper 同值"
	)
	var buf_a := PackedFloat32Array()
	buf_a.resize(16 * 16 * 4)
	var buf_b := buf_a.duplicate()
	var dir := Vector2(0, -1)
	ArenaPadsDraw._blade_into(
		buf_a, 16, 16, Vector2.ZERO, Vector2(8, 9), dir, 3.0, 1.8, Color("8A9E52")
	)
	ArenaPadsRaster._blade_into(
		buf_b, 16, 16, Vector2.ZERO, Vector2(8, 9), dir, 3.0, 1.8, Color("8A9E52")
	)
	assert_eq(buf_a, buf_b, "_blade_into 薄委托与 helper 逐字节一致")
	ArenaPadsRaster._tex_cache.clear()
	ArenaPadsDraw.prewarm("enemy", 4, Vector2(702.0, 806.0))
	assert_true(
		ArenaPadsRaster._tex_cache.has("enemy|4|190|153|55|44"), "节点侧 prewarm 薄委托写入 helper 缓存"
	)
