extends GutTest

## 技术债拆分契约（ui-icon-shapes-halves-extract）：
## view/ui_icon_shapes.gd 的 SDF 图元 → view/ui_icon_prims.gd（UiIconPrims），
## 31 个图标形状按 导航/商店/战斗 25 个 → view/ui_icon_glyphs_nav.gd（UiIconGlyphsNav）、
## 其他 6 个 → view/ui_icon_glyphs_misc.gd（UiIconGlyphsMisc）。
## 拆前录 31 图标形状值 / 64×64 alpha 蒙版 sha256 基线，拆后逐字节一致。

const NAV_SCRIPT := preload("res://view/ui_icon_glyphs_nav.gd")
const MISC_SCRIPT := preload("res://view/ui_icon_glyphs_misc.gd")
const PRIMS_SCRIPT := preload("res://view/ui_icon_prims.gd")
const SHAPES_SCRIPT := preload("res://view/ui_icon_shapes.gd")

const NAV_NAMES := [
	"coin",
	"interest",
	"refresh",
	"deploy",
	"sell",
	"go",
	"back",
	"exit",
	"freeze",
	"pause",
	"speed",
	"log",
	"fight",
	"accept",
	"skip",
	"home",
	"menu",
	"settings",
	"plus",
	"power",
	"book_open",
	"store",
	"user_round",
	"swords",
	"rotate_ccw",
]
const MISC_NAMES := [
	"flame",
	"search",
	"filter",
	"cat",
	"chevron_left",
	"chevron_right",
	"crown",
	"lock",
	"trophy",
	"flag",
]
const PRIM_NAMES := ["_circle", "_ring", "_seg", "_box", "_arc", "_poly", "_union", "_sub"]
const SAMPLES := [
	Vector2(0.0, 0.0),
	Vector2(0.13, -0.21),
	Vector2(-0.37, 0.44),
	Vector2(0.62, 0.58),
	Vector2(-0.71, -0.55),
	Vector2(0.28, 0.0),
	Vector2(-0.16, 0.42),
]

## 拆前（原 ui_icon_shapes.gd）64×64 alpha 蒙版 sha256 基线
const MASK_HASHES := {
	"accept": "73b50ab6b1dd7e756b47a2ec77aefb03452640913e56922dab40002ef921ca03",
	"back": "1c3ef1f379099d4fd29862a6b22e551086a6951e03ef4a2c3de475245deea3ba",
	"book_open": "1a1e69cdd4be8a3a0c87f56531662473eae2c3be5ed9806bf31fae05a2645cd2",
	"cat": "f2f754e0b3241ae458d5f57fa617dbe51b703d0348cce1b4061d130743b8119b",
	"chevron_left": "f49626ee35e6b44b2a37bbb7610a79caff6618afe20203ec1473ec85c877ae27",
	"chevron_right": "d44d150808055019d84a1eb5b2e42924b01c7d3f918680c1b8a5cbe3444aa2c3",
	"crown": "6e87b722dfbd2c744fddaee26650d9de813935ad0936e738d624f1db6feaeb64",
	"coin": "b62778631fd2ddbbba4284e5f0e0459c72082fa2857df057d9a3c7e448a7d873",
	"deploy": "a0125710f876468d8713be6b349a914f78e076accdf9f27a5255c280e9016965",
	"exit": "9b3d155931012d2810d02a25fafc0da0f102e88a463b775743224173abca6b59",
	"fight": "dbe99d0b017cd26198cdee2a551f261d3a219fd85f7aaf403cfdb3ce1dda5476",
	"filter": "23c216c92249e522bc0023c0e6a1c1d08073a2e9198788a07a9f4404b02fb036",
	"flame": "8563a754013e5265c3df8a073573b507a9b4d55214628818cd954f8e702b67c8",
	"freeze": "66c329ccb52ca80870a4983b162067a12f318818adf112cfd3cfcf68893cad90",
	"go": "8f933c032a211ebe3ecbdcf1a9155821128dcf39e70500921b9e119d57ee5d5a",
	"home": "9c68addfcf74098c40ca42f9e9fcac4a1dd12c32a83e2b2a3340a06a650ad9bf",
	"interest": "454e91973012865189d8a3b58c92a8918d57b787cbeeb80d70e06a683efbcd38",
	"lock": "81d9a2448527b85d7107af0933360291205bf7346bdb3c0b4efdfff2d916a12e",
	"trophy": "c0fea823bc6792a4b34367b86141f4d323d0ffcf1ddfa3f94ffd5a0ed0bddd6c",
	"flag": "0d422471d6932c1084aa08f9b9cf600489b96274a45e7b7dea2eb6138513fdd8",
	"log": "84f600f25166f3ab8698d6068beaa6541638af41947897c32d0c36c5b491c003",
	"menu": "5f1bd56295e40db47023cd30fd742aa5cd79b0006ec0f0c5902498789a9ffdf3",
	"pause": "e4487b81b85c39aeb17bd4ae81394972b0ac873993fc3cd94c61b13385a8ecf8",
	"plus": "b7e7f050485add2a47d541fe102f5c96e0b0f7e92917ee576350ad4724e8eeca",
	"power": "5cd4f42ef5a2b01855c84c38650229c0038b12d52ea7edff7c498741eb18ac79",
	"refresh": "f057394cab70ce9b95e467a612b19d0374742e1f20b6f1b616748c48c229fe8c",
	"rotate_ccw": "8541b9a4cd941d150704f4e882071800dcd2733390601530d713a37581c27285",
	"search": "84a2610d2bcad3b8563403231ade7697743b358bf7b33f0db9f2cccb19111b53",
	"sell": "dbe17fc2f5b9fa77cd3c14184f600ec91cb3ea177cadb67f03466251b49202fc",
	"settings": "b81cf899187fb0b36a1afb7ed6cee6c9bd1750faae8932438f623db89acb71b3",
	"skip": "d52ae7aeb7936ce6255bef372e7273a24c3b3a51b8319d9a9e637f12d75c9390",
	"speed": "3e0acd1ef66d8440ca5c90724689eb2046ff6517348dadc2b1ec3568edb28cc0",
	"store": "b4e53f8945503af37591afae8265bf8024a20ae82e5a44c7df88e61fc7c09f69",
	"swords": "a9a1b5ae8e227afbdb5d704735c258c47c16e5ccf2e02336bc4db9b9ae0f893c",
	"user_round": "a151d73cfb246a4d80fff84092e0eda683c2673f138161ecedb7b49f3c52cdfa",
}

## 拆前 7 个采样点的形状值（"%.9f" 逐行拼接）sha256 基线
const SHAPE_HASHES := {
	"accept": "8cc137fee44504dc119714dc583980b7f2b94867f9d3930c31f4b72187dcdc98",
	"back": "6ae623259779f5e4f87a1782e00544450d7fd48aa10c3ff83d6d573964e4e52e",
	"book_open": "9f215d6bc9eccd94aea5c6aefbbfde85c6bf352fd3e9420ab38f15b1540ad8f6",
	"cat": "f144c3d7b143fbd12fa2723f50fcc4356c61dd1654fdfb13dff256e3346c0bb2",
	"chevron_left": "803f7e9be747aba72ecdfe3c3715a5d94fe634af35d5e730b4c5b37594711ffc",
	"chevron_right": "f646268edb5cf6fa47fc9402342df385dd31272b686fb5e519f829655685b47e",
	"crown": "cae067abcfb9ad057f94c6db53abc5134fd2fb89a7c4ccb1f596c2f7e37d9e50",
	"coin": "7f8d1dd7db72ea375095f7d67217155146b1ebdbf6d0c8f61c17b07894ca2528",
	"deploy": "942b5c4d1676b3e058ccc2b73f66c129d9f46eca7893159efc0bbceda42dd557",
	"exit": "e3413e0b12b54192ccac5d09235ecacba33feac0aa062ebe2ae3e341aeb79dd4",
	"fight": "97ee4fd51a1a4c184504a7a4880de2bb6083c63b987007b212ee6072bb5ef560",
	"filter": "98de2a767b666a64ea7bb416b84dede9f31b2a280ad5637b71d707c33025cde3",
	"flame": "9c459c53d79c13f5d5e5701677b31d1dfd9919ee7985c6f6582d1d10b4e90c98",
	"freeze": "4d7428022656a0d5749367fd4d3e07c96382b552c51ab98f07a2689cb401983c",
	"go": "10792b74436db432303fc7f9af5a525926f4421d3d112c4aeafb04460078a569",
	"home": "7fbd77236d2b3cd8ff415cd99303485150609ea3d0922bf93e9a8ab815459e7a",
	"interest": "dcef5e6d83ee7248207ad562c41eebeae6bab37e534da745440a163a844af1e4",
	"lock": "13227bd87d041436d964807794dea1372a7ff52ceaa422435275c1cdd2846b07",
	"trophy": "036397d6b83fb8db691394f48732c556b3017ade366ac815d9c0264dba519755",
	"flag": "45fc87deb2943af4d6fa4c84dcbc6d74ca07859f7728a3b5541b4cc95d7681c6",
	"log": "6116bcf812566d0e133ca5f39d991fb4fbcad4c31cd6e82f782faa8f38316b2d",
	"menu": "ff367a41c8d5c0ff1d19dd1efb4263a5e2dcb2e5f646bd03586a146d04621a42",
	"pause": "d8f7031a871232c5fc2b9af1ccf6883aedec9d7daeae28c5fbdddc0dcf7ab6c3",
	"plus": "3f38f790b0b2dc246110e2908e80ecd301669e5a6677aef28c33160831bf822b",
	"power": "e9093093514a54ea0e6b311a0c9a3ffb4f92008ca9278b2b835e5f53561d628d",
	"refresh": "743dad025e07a15ac4ddbf3a48b947c08daa55e81b0191cdd0c4bf343f7b883a",
	"rotate_ccw": "e3c0b7b481785e569c55a6e22c7d906bdf6e5236895d1793559362f4fbb850bb",
	"search": "a2fd3a643bb77632f72a055beace9647738e77452cf6340747c1f24d06a29895",
	"sell": "1f6b270ceaec81558c498e323421d17a4401ea2ebdad2103f34eb0df68d9cba8",
	"settings": "3eae773125c4a1628cc65d282cece12920cde447d40709d44d59d8a5c6a5586c",
	"skip": "4f15bc20b867b2d8c0266e527e4c5982d791d7c846bf802558d3dbcbc2c0256f",
	"speed": "6c255a4ac2136620b893f44458db07f87ce92e3fc1729cfe30a1a073a95e4777",
	"store": "56711c560e9e5dec0f28a2d611b44ae7980499056055de4cf1a87ee7d1277b64",
	"swords": "2806087e24ae1fd14fd816c8fa85642946be13850a932aa1064f66b358e30909",
	"user_round": "4bfb328fc3dc5ee72e950367e13a655da5308c659281eb5fab1d4dcc9be7ddff",
}


func _src(path: String) -> String:
	return FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://" + path))


func _code_only(src: String) -> String:
	var kept: Array = []
	for ln in src.split("\n"):
		if not ln.strip_edges().begins_with("#"):
			kept.append(ln)
	return "\n".join(kept)


func _method_names(script: Script, public_only: bool) -> Array:
	var out: Array = []
	for m in script.get_script_method_list():
		var n := str(m.get("name", ""))
		if n == "" or n == "_init":
			continue
		if public_only and n.begins_with("_"):
			continue
		if not out.has(n):
			out.append(n)
	return out


func test_shape_dispatch_maps_to_split_glyph_classes() -> void:
	var all_names: Array = NAV_NAMES + MISC_NAMES
	assert_eq(all_names.size(), 35, "拆分清单 25 + 10 = 35")
	assert_eq(UiIcons.names().size(), 35, "UiIcons.names() 35（+trophy/flag）")
	for n in UiIcons.names():
		assert_true(all_names.has(str(n)), "%s 在拆分清单里" % n)
	var p := Vector2(0.13, -0.21)
	var nav: Script = NAV_SCRIPT
	var misc: Script = MISC_SCRIPT
	for n in NAV_NAMES:
		var s := str(n)
		assert_true(_method_names(NAV_SCRIPT, true).has(s), "UiIconGlyphsNav.%s 存在" % s)
		assert_eq(
			UiIconShapes.shape(s, p),
			nav.call(s, p),
			"%s：host shape 分派 → UiIconGlyphsNav.%s" % [s, s]
		)
	for n in MISC_NAMES:
		var s := str(n)
		assert_true(_method_names(MISC_SCRIPT, true).has(s), "UiIconGlyphsMisc.%s 存在" % s)
		assert_eq(
			UiIconShapes.shape(s, p),
			misc.call(s, p),
			"%s：host shape 分派 → UiIconGlyphsMisc.%s" % [s, s]
		)
	assert_eq(UiIconShapes.shape("__no_such_icon__", Vector2.ZERO), 1.0e9, "未知图标仍退化为远外")


func test_mask_and_shape_value_baselines_match_before_split() -> void:
	assert_eq(MASK_HASHES.size(), 35, "35 个蒙版基线")
	assert_eq(SHAPE_HASHES.size(), 35, "35 个形状值基线")
	for n in UiIcons.names():
		var s := str(n)
		var tex := UiIcons.texture(s)
		assert_not_null(tex, "%s 贴图存在" % s)
		var mask_hash: String = tex.get_image().get_data().hex_encode().sha256_text()
		assert_eq(mask_hash, MASK_HASHES[s], "%s alpha 蒙版与拆分前逐字节一致" % s)
		var vals: Array = []
		for p in SAMPLES:
			vals.append("%.9f" % UiIconShapes.shape(s, p))
		var shape_hash: String = "\n".join(vals).sha256_text()
		assert_eq(shape_hash, SHAPE_HASHES[s], "%s 形状采样值与拆分前逐字节一致" % s)


func test_prims_alias_chain_and_host_delegates() -> void:
	assert_eq(UiIconShapes.STROKE, UiIconPrims.STROKE, "STROKE：UiIconShapes ← UiIconPrims")
	assert_eq(UiIconPrims.STROKE, UiIcons.STROKE, "STROKE：UiIconPrims ← UiIcons")
	assert_eq(UiIconShapes.THIN, UiIconPrims.THIN, "THIN：UiIconShapes ← UiIconPrims")
	assert_eq(UiIconPrims.THIN, UiIcons.THIN, "THIN：UiIconPrims ← UiIcons")
	assert_almost_eq(UiIconPrims.STROKE, 0.115, 0.0, "STROKE 真值")
	assert_almost_eq(UiIconPrims.THIN, 0.092, 0.0, "THIN 真值")
	var p := Vector2(0.21, -0.17)
	var pts := [Vector2(0.0, -0.5), Vector2(0.5, 0.4), Vector2(-0.5, 0.4)]
	assert_eq(
		UiIconShapes._circle(p, Vector2.ZERO, 0.5),
		UiIconPrims._circle(p, Vector2.ZERO, 0.5),
		"_circle"
	)
	assert_eq(
		UiIconShapes._ring(p, Vector2(0.1, 0.1), 0.4, 0.1),
		UiIconPrims._ring(p, Vector2(0.1, 0.1), 0.4, 0.1),
		"_ring"
	)
	assert_eq(
		UiIconShapes._seg(p, Vector2(-0.5, 0.0), Vector2(0.5, 0.2), 0.1),
		UiIconPrims._seg(p, Vector2(-0.5, 0.0), Vector2(0.5, 0.2), 0.1),
		"_seg"
	)
	assert_eq(
		UiIconShapes._box(p, Vector2.ZERO, Vector2(0.3, 0.2), 0.08),
		UiIconPrims._box(p, Vector2.ZERO, Vector2(0.3, 0.2), 0.08),
		"_box"
	)
	assert_eq(
		UiIconShapes._arc(p, Vector2.ZERO, 0.5, -PI, PI, 0.1),
		UiIconPrims._arc(p, Vector2.ZERO, 0.5, -PI, PI, 0.1),
		"_arc"
	)
	assert_eq(UiIconShapes._poly(p, pts), UiIconPrims._poly(p, pts), "_poly")
	assert_eq(UiIconShapes._union(0.3, -0.2), UiIconPrims._union(0.3, -0.2), "_union")
	assert_eq(UiIconShapes._sub(0.3, -0.2), UiIconPrims._sub(0.3, -0.2), "_sub")
	assert_eq(
		UiIcons._poly(p, pts),
		UiIconPrims._poly(p, pts),
		"UiIcons → UiIconShapes → UiIconPrims 三层同源"
	)
	assert_eq(UiIconPrims._union(0.3, -0.2), -0.2, "_union 取小")
	assert_eq(UiIconPrims._sub(0.3, -0.2), 0.3, "_sub 取 max(a, -b)")


func test_helper_class_sets_and_private_prim_wrappers() -> void:
	assert_eq(_method_names(NAV_SCRIPT, true).size(), 25, "UiIconGlyphsNav 恰 25 个 public 形状")
	assert_eq(_method_names(MISC_SCRIPT, true).size(), 10, "UiIconGlyphsMisc 恰 10 个 public 形状")
	for pname in PRIM_NAMES:
		var s := str(pname)
		assert_true(_method_names(NAV_SCRIPT, false).has(s), "nav 私有图元薄包装 %s" % s)
		assert_true(_method_names(MISC_SCRIPT, false).has(s), "misc 私有图元薄包装 %s" % s)
		assert_true(_method_names(PRIMS_SCRIPT, false).has(s), "UiIconPrims.%s 真值" % s)
	assert_true(
		_method_names(PRIMS_SCRIPT, true).is_empty(), "UiIconPrims 无 public 方法（只 8 图元 + 常量）"
	)
	assert_true(
		_method_names(SHAPES_SCRIPT, true) == ["shape"], "UiIconShapes 只留 shape 一个 public 入口"
	)
	var p := Vector2(0.13, -0.21)
	assert_eq(
		NAV_SCRIPT._circle(p, Vector2.ZERO, 0.5),
		UiIconPrims._circle(p, Vector2.ZERO, 0.5),
		"nav 包装同源"
	)
	assert_eq(NAV_SCRIPT._poly(p, SAMPLES), UiIconPrims._poly(p, SAMPLES), "nav _poly 包装同源")
	assert_eq(NAV_SCRIPT._sub(0.3, -0.2), UiIconPrims._sub(0.3, -0.2), "nav _sub 包装同源")
	assert_eq(
		MISC_SCRIPT._ring(p, Vector2.ZERO, 0.6, 0.1),
		UiIconPrims._ring(p, Vector2.ZERO, 0.6, 0.1),
		"misc 包装同源"
	)
	assert_eq(
		MISC_SCRIPT._arc(p, Vector2.ZERO, 0.5, -PI, PI, 0.1),
		UiIconPrims._arc(p, Vector2.ZERO, 0.5, -PI, PI, 0.1),
		"misc _arc 包装同源"
	)


func test_source_contract_files_and_layers() -> void:
	var host_src := _src("view/ui_icon_shapes.gd")
	assert_ne(host_src, "", "读到 view/ui_icon_shapes.gd")
	var host_lines := host_src.split("\n").size()
	assert_true(host_lines <= 250, "ui_icon_shapes.gd 应 ≤250 行（现 %d）" % host_lines)
	assert_true(host_src.contains("const STROKE := UiIconPrims.STROKE"), "STROKE 别名")
	assert_true(host_src.contains("const THIN := UiIconPrims.THIN"), "THIN 别名")
	assert_true(host_src.contains("match name:"), "shape 分派留在 host")
	assert_true(host_src.contains("return UiIconGlyphsNav.coin(p)"), "nav 形状薄委托")
	assert_true(host_src.contains("return UiIconGlyphsMisc.cat(p)"), "misc 形状薄委托")
	assert_true(host_src.contains("return UiIconPrims._sub(a, b)"), "图元薄委托")
	for gone in [
		"p.distance_to(c) - r", "return absf(p.distance_to(c) - r) - w", "var body := _circle(p"
	]:
		assert_false(host_src.contains(gone), "实现体不应留在 host：%s" % gone)
	var nav_src := _src("view/ui_icon_glyphs_nav.gd")
	var misc_src := _src("view/ui_icon_glyphs_misc.gd")
	var prims_src := _src("view/ui_icon_prims.gd")
	assert_true(nav_src.contains("class_name UiIconGlyphsNav"), "nav class_name")
	assert_true(misc_src.contains("class_name UiIconGlyphsMisc"), "misc class_name")
	assert_true(prims_src.contains("class_name UiIconPrims"), "prims class_name")
	assert_true(nav_src.contains("const STROKE := UiIconPrims.STROKE"), "nav 常量别名")
	assert_true(misc_src.contains("const THIN := UiIconPrims.THIN"), "misc 常量别名")
	var nav_code := _code_only(nav_src)
	var misc_code := _code_only(misc_src)
	var prims_code := _code_only(prims_src)
	assert_false(nav_code.contains("UiIconShapes"), "nav 不反向引用 UiIconShapes")
	assert_false(misc_code.contains("UiIconShapes"), "misc 不反向引用 UiIconShapes")
	assert_false(nav_code.contains("UiIcons"), "nav 不反向引用 UiIcons")
	assert_false(misc_code.contains("UiIcons"), "misc 不反向引用 UiIcons")
	assert_false(prims_code.contains("UiIconGlyphs"), "prims 不引用 glyphs")
	assert_false(prims_code.contains("UiIconShapes"), "prims 不引用 UiIconShapes")
	assert_false(prims_code.contains("UiIcons"), "prims 不引用 UiIcons")
	assert_false(nav_src.contains("match name:"), "分派不在 nav")
	assert_false(misc_src.contains("match name:"), "分派不在 misc")
	assert_false(
		nav_src.contains("class_name UiIconShapes") or misc_src.contains("class_name UiIconShapes"),
		"class_name 不重名"
	)
	for n in PRIM_NAMES:
		assert_true(prims_src.contains("static func %s(" % n), "prims 有 %s" % n)
