extends GutTest

## vfx-recipe-norm-extract 契约：VfxRecipe 的归一化块（_normalize_layer / _normalize_impact /
## _normalize_tier_scale / _tier_scale_key / _optional_ms / _color_of / _offset_of / _is_color /
## _safe_id）原样迁到 VfxRecipeNorm（view/vfx_recipe_norm.gd，全 static、入参只有数值/字符串/
## 字典/数组、不碰节点、不反向引用 VfxRecipe）；vfx_recipe.gd 只留编排（load_recipe/normalize/
## total_ms/...）与同名 static 薄委托 + 常量别名。
## 归一化输出对 data/vfx/*.json 全量配方 + 边界样本与拆分前逐字节一致（基线锁在 _FUNC_DIGESTS /
## _FILE_DIGESTS）。

const RECIPE_SRC := "res://view/vfx_recipe.gd"
const NORM_SRC := "res://view/vfx_recipe_norm.gd"
const VFX_DIR := "res://data/vfx"

## 边界样本：与拆分前探针采集时用的样本一致
const BOUNDARY_LAYERS := [
	{},
	{
		"kind": "flame",
		"life_ms": 99999,
		"start_ms": -50,
		"color": "  #FF8800  ",
		"core_color": "bad"
	},
	{
		"kind": "ripple",
		"blend": "mix",
		"ease": "linear",
		"alpha_from": 5,
		"alpha_to": -1,
		"width_from": -3
	},
	{
		"kind": "mist",
		"lobes": 99,
		"flatten": 0.01,
		"turns": 9,
		"drift_x": -999,
		"offset": [300, -300]
	},
	{"kind": "flash", "rays": 0, "motes": 100, "inner_ratio": 2, "span_deg": 5, "ring_width": 9},
	{
		"kind": "blade",
		"offset": [12, -4],
		"color": Color(0.2, 0.4, 0.6, 0.8),
		"trail": 0.55,
		"glow_alpha": 2
	},
	{"kind": "pool", "offset": "nope", "core_scale": 0.3, "ring_alpha": 0},
	{"kind": "smoke", "life_ms": 0, "rise_px": 999, "spread_px": 999, "stagger": 5},
]

const BOUNDARY_IMPACTS := [
	{},
	{"at_ms": -10, "offset_y": 999, "hitstop_ms": 500, "squash": 0.1, "squash_back_ms": 10},
	{"shake_px": 99, "shake_ms": 999, "hitflash_ms": 999, "hitflash_alpha": 5, "jitter_px": 30},
	{"jitter_deg": 20, "jitter_ms": 999, "float_delay_ms": 999, "offset_y": -999, "squash": 1.4},
]

const BOUNDARY_TIER_SCALES := [
	{"2": {"size_mult": 1.06, "alpha_mult": 1.1}},
	{"1": {"count_mult": 2}, "tier2": {"extra_layers": 1}, " 3 ": {"duration_mult": 1.2}},
	{
		"4": {"size_mult": 2},
		"bad": {"size_mult": 2},
		"tier3": {"size_mult": "x", "extra_delay_ms": 40}
	},
	{"tier1": {}, "2": "nope", "3": {"size_mult": 1.2, "unknown": 5}},
	"not_a_dict",
	[],
	{},
	{"Tier2": {"size_mult": 1.2, "extra_life_mult": 1.1, "extra_layers": 2}},
]

## 拆分前（main 410 行版）探针采集：各函数/辅助函数输出 JSON 的 sha256
const _FUNC_DIGESTS := {
	"color_of": "1dbe4e8acf4f40268583cc14319dd418e73c624bf4d7cde7fca73a9dd1e6bb04",
	"impact:0": "8b8f00aa4b3be8124c6863fe0fb1aab7cbe091adfd0f0c1223043d3f2adc2bcb",
	"impact:1": "34b04ff8bab2d3d4e52c41a672820f57ad1d7f10e627fffe3930693051f38c66",
	"impact:2": "20b3640e433f39d4e07576c9001048b077a5d7474bb8b0306460de4ff1ccac08",
	"impact:3": "b5f9c1067bf60e9c878dfbe9978d89618eeec399b47303f4dc02e27728eee466",
	"is_color": "e1c32e9adaeece0aeb15ca9f1e546122c5246ee21062daf6bf120d13f9e35bc0",
	"layer:0": "bbccc5618c338803e3e5ec96b91090852fd289d2167591a05adcb8702c465216",
	"layer:1": "e7fc7d99c8a66c6c3631c87b1ae8b7dc0d61359f0dd49439ca2cd875c0bbad50",
	"layer:2": "adf600d3c543dd627a8936b36080435ca2d5154dd894dc8bade8c3c07e802dcb",
	"layer:3": "05458a89232436a9f889e306c4d1fa5115038e6d365988555cab686e8ce789df",
	"layer:4": "99b19258718d44298820960fde874481d504926a05b059bdf063714f0247a7eb",
	"layer:5": "41d11d77e71d9768c9fedac97f09fac3242cba46a75fc107be48f4e9e8f5176d",
	"layer:6": "d3ba5703adb12f8c75dd77c4478ff87e5b742018e93dbbc3e08b8102cb5db8fe",
	"layer:7": "4667b1bd66afe9fcda25d92786269c285e997e39c024f7b7ff9cd066817760c7",
	"offset_of": "5f8e4380bc53cd79b142d2f29c5ef2e46571516acc0059c182494a443983fb19",
	"optional_ms": "846f55a3a8efbb14a1be423a0b1e793706f2833fb48df28640b2bb3cb4e2b44e",
	"safe_id": "2c0da3b412453ffe670cde84cafc96a35c7991d28ec1d61451e29eb05be3862f",
	"tier_scale:0": "5889f48d7f55ea32850b2d178635b732cd8b6fffe3619738bc733b93b61b96f9",
	"tier_scale:1": "b1cda695c58bfb647ae41ea85aa736b8f72524d687d15f9d713974a12eab59b3",
	"tier_scale:2": "76a465a3f6f90ad991d1fb0baf55af12a992b005c7bcf859dd1c181ff2b659f8",
	"tier_scale:3": "c3ac36f30f4dc17dc7f2ed93e6948d4909635c18c91b6c0c00652ac438d9f93c",
	"tier_scale:4": "44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a",
	"tier_scale:5": "44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a",
	"tier_scale:6": "44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a",
	"tier_scale:7": "ef2ccd872941c119a4e3bffe75d21a31b33b35b8895c09f8cafc174357119c08",
	"tier_scale_key": "869ba743240efeb5da6104a4b37daed8972dafc5b517503caf2fbbc57944c787",
}

## 拆分前探针采集：data/vfx/<name> 经 VfxRecipe.normalize 后 JSON 的 sha256
const _FILE_DIGESTS := {
	"belly_flop.json": "e697c7af6209512da7061a26d47ddde19576b48f684e4a72c61e428c384f85c0",
	"blend_haze.json": "ac3ef08ae267548e7419e6d17ea25cd7efc6f92648c29b028d7ca48ebfb6bc59",
	"blur_mist.json": "4f13f9aba44646726a5ad5bff44a89b0e54f2cd377f279b71adbd8202f90b9c6",
	"cast_windup_fire.json": "ec269e2e76238918592dddc3a0d61ebb1fb480026768af37510cb63217f4d1f9",
	"cast_windup_ice.json": "21db36dce60dd469083bff00fe8ef68b4a402ea1388f6527ec8b8564e9dad79e",
	"cast_windup_mist.json": "c537f535d71396e748edaea32252f869d475cbe1fd3a810e5195af70f174fc5f",
	"cast_windup_mixed.json": "5aad919116d515f035bccc3ef333073df23ffd345b0e084e660c0df117bbed55",
	"cast_windup_poison.json": "08e477b3444eabdb658ead5c3275fdb6d0dad2d9903881ed2a28300340ed4b75",
	"cast_windup_smoke.json": "9182a5ff0ae587944ce0516ab1a98f1aa9724c0c9081ac899aa3f9103233a95f",
	"cast_windup_stun.json": "2f313c62f1e8101be1a15662cbabb5772303b54874316bcbf8b6d3df89f1190c",
	"cast_windup_water.json": "0bc5fd737253ecd70b085701eec14c0309da32c744fb7d6adf45363780f00658",
	"chorus_notes.json": "3b3e1d50d204087c2301e5c0d3863045f42541336bda0e8a2b9df55a1443ff28",
	"coil_slash.json": "72fc9b0ef345294f1e6d261765034a96f29f71894536c28f3dac1058237ba862",
	"curse_mark.json": "3a368be0e9de36bef73406478896c26ca4702841e93353610eaba9a90d0998be",
	"dual_slash.json": "ff4d7739ad2c53e8ad34cf1e7654de503c5348e618684eb32a241de9ce8ba3a5",
	"elem_fire.json": "58fd468ab0d8af3086ad15c62de91f964f29651a15bd4ab5464e128a5bc8b1bf",
	"elem_ice.json": "43e3885543c448d6d8cb3120a4eacb408e92d2da9b92af087bd792f9c511e424",
	"elem_mist.json": "13396bb7b735fd9c467ed001a729d4d812e49dba7530acb301b3c7041c120a6f",
	"elem_poison.json": "7c5a4ab74a691e1a17d1553f5ccf61640db31ee28637ca076db4ebb7e4045f03",
	"elem_smoke.json": "348052eebbae3c4f8dfbd2ed311c3d4c1e2928f36961fd30208a20f21e35d7bb",
	"elem_stun.json": "d76a0d8e1efe4a91085233dfaa698744e3fe7c05649c011eb25924423f7b0b01",
	"elem_water.json": "fd96f9a57e5411c531457753f970f3620486b97ccfdbfeac9d8a0b239c37d73c",
	"enlighten_ripple.json": "1b0cf224f897bed2959ff637d793ad5ff1170d172aa4b715f962c9638814ee57",
	"flat_motion.json": "ec57bb94ff0041272a1a09a4a02b2e121d59ecee5a92cfdd976d201e5104fa28",
	"float_number.json": "2e70876b0bfbac6c40faddc151996b057427c38fa1ed63476df6d714e786246f",
	"fool_aura.json": "6e93cf43c8fec2a73b5d8df988ec4367e9f78f256ca81ba4b1381ea12943647c",
	"fortune_glow.json": "61a18a3323b589eb877ef22717ed8674a95057397c39d058e89a15bbdb502af2",
	"grit_burst.json": "dee1c84360a481006e0eb991be3401397173a58ab4bba3bb755196c444f73c44",
	"heal_rise.json": "079a27e7768766179dcfa9e7b370f616cf01162d2f5f96b7a5125099d7f7187a",
	"heal_share.json": "89a032351e88ff92692019ff3ace9b47117aa74aa624bf0ae559c64b5c3f912a",
	"hoard_pulse.json": "294ad6b70ce3a52bc83b7505f9294f91e95d5095bf75e267258f9a83afc797bf",
	"hp_feedback.json": "4a5d5b821882e6de9a186d0c64042e5e85ff69dc9bc34f0a2a0b2d97fbb3efe9",
	"impact_burst.json": "16869bf7c280c6d93e77ec6902d175e6f126ddfae8b7aa48513a0c37eddd5f81",
	"karma_spark.json": "81431573b2e4e7439271415fde378dabe3b3d061d7a6ca43a12fdf8f77e1c995",
	"lay_glow.json": "8994aaa8278dc85db9306664d148922b1762addd29aee7438a7ab4dc5a232b68",
	"link_beam.json": "f428fe7d9d872932d6a82b883ddf77d038870f51edfc40bcc553c1793fadd262",
	"misstep_arc.json": "a574dfe87ea6b4b45453c1083546aa8cc52b05b60de243b4de01271cd6f8500d",
	"overwork_spark.json": "d676c59e1434892e0e98bb2551bf15509e7429b9c9d9a60c64f445e8ce616199",
	"sand_cover.json": "d0a36dc0c3a51714ac69868f6673ad66a53d8d813a34eb3a1c61d988e5f626c9",
	"shield_ping.json": "b755e1379bd81dfc36301c2afd007d9f2965ed99d76245d13791b2eb2eea906a",
	"shield_stack.json": "fb2e31ac04f2697582e8f28863d05bae0cd85c2a8b68911038ebd0a7b263ba39",
	"sigh_cloud.json": "8234eb486c9ba27b5ff2eea5d4bfb0d0c80ea66b0c4efbb00ba20bd23f18f171",
	"skill_blend_in.json": "883eda4c0190063cdd2cc02c82896467caf65914d719393e940bbce51a86ecdc",
	"skill_blur_counter.json": "fa100385bcc600678a45c12eab0a8bb405d140cec03f9a727c2346b6e6df89f9",
	"skill_chorus_distract.json":
	"f3b3bb095ad2374083e163167801c43829dfff9218a7618cbffca176ca016ef4",
	"skill_curse_envy.json": "51eb1a208ec79e37e057f0dc75d24098f8dc6d89063c9ad6d2d40e18b8c9f864",
	"skill_enlighten.json": "77a111be8063c326e6f4a0ae8421a41f818f718d7d00b07e842195263466bf7b",
	"skill_extra_step.json": "20f9fb8588d1f3f8be2ccfa68d08eeecf2f3cae48822dc975b028ec028d4726f",
	"skill_fool_immunity.json": "6b48f84584809dd88cfd168a776c8f52f38955e077c002d16efce749f86e5376",
	"skill_fortune.json": "40240ad8107517313cc2781b2c56c4a41195d0445c2d6c2a03cf5cc6b2d992cb",
	"skill_head_in_sand.json": "2fa8d78bceb64862e16af1ad4f39a111738ca7680abc4ac4b397ae6cadf23b80",
	"skill_hoard_charge.json": "cc3e2174bfa744df8e6681d2b66ef47b4904d2cbd2a63cc10b9b4aec52cd9370",
	"skill_karma_debt.json": "a129250c19df09d0469825e99c3482304ea301eaf67128439d71d6af9214072e",
	"skill_last_man.json": "f3467b97a489e7fc82cba759df5221aaebe14ca85a2512690863265659d0d279",
	"skill_lay_flat.json": "b363b1bd3c091f699848255d4e84534e14f0bb910e466cda791a3ca843ec107c",
	"skill_learned_helplessness.json":
	"2be98b64848a40702656b0af96226e9caead5c7f367d31bb1ed9504325f9c4a7",
	"skill_link_water.json": "4081f0b17e0b8806ce86991f27e1abf95a2b4bab95db76fdbfb0fddde5465dcf",
	"skill_misstep_swing.json": "499613d7b46635f46791c49f42ad3bb39ffd576d57de5f5c0ebc9a04209e8192",
	"skill_over_work.json": "520aa8fba64c83b7f28ef3f9543e1420c5c174902287901718e9131665c3f9f9",
	"skill_play_dead.json": "951d8491fc2f690d81c57728d7567b9c1f1582270ea2682391d6f330e5dc4ef8",
	"skill_sacrifice_shield.json":
	"86bcbada793ecdd4289ad968097f0ace77103193d15e5b6b4a498035883b2bb8",
	"skill_share_treat.json": "37fffb21d94155da66e000a2b2e64d34fc5977a851671488d29fbdd6cfa8e737",
	"skill_still_counter.json": "a8b5429ad5742b3daa74873d98e1721a9b687cc8d55d5c0d39c202ae63f51eb8",
	"skill_tail_guard.json": "1c447bd252df172da63b2d941e80e051a6a43c720c050f2f28443f18f4dcaa41",
	"skill_wet_towel.json": "715bf0f1c8d630697911657dd037ff185ef84dfe44ce8bfc2d020705def35742",
	"skill_yawn.json": "b92775e1057592130ccde71cf0a6fcbfdb96aebebb056fec7eefcd2ef857edc6",
	"slash_arc.json": "0e75a811f3cf02179037b79361bbb1a2624acea39d76a5ec42bb130b772ec0b6",
	"star_aura.json": "391850448fe969decda20a2e0b2c803149f9c7ac612b481bda8656bb1e2f5b5a",
	"star_badge.json": "a7185f794880a831a5939a6a269af0403377d7befe44385e6051945a73c42c63",
	"still_pulse.json": "de9a8d35ae49d38670bae96a13b28411e88e24e4a4faf6404dd16c313da0c822",
	"tell_adj_link.json": "3570afbd85be56a2534ae6d61fafa07780917189f652d76f8c284f93eeacdb8d",
	"tell_row_pool.json": "5af52fcec8b216459f0099c494cb1da62e643a8e2d8b3a8802b7161ca0b3f799",
	"tiers.json": "bad5578e8db5c9ecdb99b78cc8f7429c07d4ff2f25f7cdd4799665081325fafc",
	"wet_slash.json": "c89c7a1e047d024480dc291ea5f0098a53979ed9c45503c04881ae3a9f154d07",
	"yawn_puff.json": "1e5fc08f06127bd60108077d47ba70b6609d084833140a879db90e9979f1759e",
	"yawn_wave.json": "bc0b8ae8a6bfeb67dda826a7029afa9edda3db59156210d4c61d6644adcb8e42",
}


func _hash(text: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode()


func test_normalize_helpers_sha256_baseline() -> void:
	for i in BOUNDARY_LAYERS.size():
		var layer := VfxRecipeNorm._normalize_layer(BOUNDARY_LAYERS[i])
		assert_eq(
			_hash(JSON.stringify(layer)),
			_FUNC_DIGESTS["layer:%d" % i],
			"_normalize_layer 边界样本 %d 逐字节基线" % i
		)
	for i in BOUNDARY_IMPACTS.size():
		var impact := VfxRecipeNorm._normalize_impact(BOUNDARY_IMPACTS[i])
		assert_eq(
			_hash(JSON.stringify(impact)),
			_FUNC_DIGESTS["impact:%d" % i],
			"_normalize_impact 边界样本 %d 逐字节基线" % i
		)
	for i in BOUNDARY_TIER_SCALES.size():
		var scale := VfxRecipeNorm._normalize_tier_scale(BOUNDARY_TIER_SCALES[i])
		assert_eq(
			_hash(JSON.stringify(scale)),
			_FUNC_DIGESTS["tier_scale:%d" % i],
			"_normalize_tier_scale 边界样本 %d 逐字节基线" % i
		)


func test_optional_ms_color_offset_id_helpers_baseline() -> void:
	var opt := []
	for v in [0, 12, 3.9, -5, "abc", null, true, 7.0]:
		opt.append(VfxRecipeNorm._optional_ms(v))
	assert_eq(_hash(JSON.stringify(opt)), _FUNC_DIGESTS["optional_ms"], "_optional_ms 基线")
	var keys := []
	for k in ["1", "2", "3", "tier1", "tier2", "tier3", " Tier2 ", "4", "", "tier"]:
		keys.append(VfxRecipeNorm._tier_scale_key(k))
	assert_eq(_hash(JSON.stringify(keys)), _FUNC_DIGESTS["tier_scale_key"], "_tier_scale_key 基线")
	var colors := []
	for c in ["#FF8800", " #abc123 ", "", "nope", Color(0.1, 0.2, 0.3, 0.4), 12, null]:
		colors.append(VfxRecipeNorm._color_of(c, Color("#FFF3DC")).to_html(true))
	assert_eq(_hash(JSON.stringify(colors)), _FUNC_DIGESTS["color_of"], "_color_of 基线")
	var offsets := []
	for o in [[], [1], [300, -300], [12, -4], "nope", Vector2(5, 6), [1.5, 2.5, 3.5], null]:
		var v := VfxRecipeNorm._offset_of(o)
		offsets.append([v.x, v.y])
	assert_eq(_hash(JSON.stringify(offsets)), _FUNC_DIGESTS["offset_of"], "_offset_of 基线")
	var isc := []
	for c in ["#ff8800", "#zzz", "ff8800", "", Color.WHITE, 5]:
		isc.append(VfxRecipeNorm._is_color(c))
	assert_eq(_hash(JSON.stringify(isc)), _FUNC_DIGESTS["is_color"], "_is_color 基线")
	var ids := []
	for s in [
		"flame", "  skill_a  ", "", "a/b", "a\\b", "a:b", "a.b", "x".repeat(49), "x".repeat(48)
	]:
		ids.append(VfxRecipeNorm._safe_id(s))
	assert_eq(_hash(JSON.stringify(ids)), _FUNC_DIGESTS["safe_id"], "_safe_id 基线")


func test_all_data_vfx_normalize_sha256_baseline() -> void:
	var dir := DirAccess.open(VFX_DIR)
	assert_true(dir != null, "能打开 data/vfx")
	var names: Array = []
	for name in dir.get_files():
		if name.ends_with(".json"):
			names.append(name)
	names.sort()
	assert_eq(names.size(), _FILE_DIGESTS.size(), "data/vfx/*.json 数量与基线一致")
	for name in names:
		var raw: Variant = GameAssets.json(VFX_DIR + "/" + name)
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var norm := VfxRecipe.normalize(raw)
		assert_eq(_hash(JSON.stringify(norm)), _FILE_DIGESTS[name], "normalize(%s) 逐字节基线" % name)


func test_same_params_identical_and_bad_values_fall_back() -> void:
	var sample := BOUNDARY_LAYERS[3]
	assert_eq(
		VfxRecipeNorm._normalize_layer(sample), VfxRecipeNorm._normalize_layer(sample), "同参两次归一化一致"
	)
	var empty := VfxRecipeNorm._normalize_layer({})
	assert_eq(empty["kind"], "blade", "缺 kind 回落 blade")
	assert_eq(empty["blend"], "add", "缺 blend 回落 add")
	assert_eq(empty["ease"], "out_quad", "缺 ease 回落 out_quad")
	assert_eq(empty["life_ms"], 120, "缺 life_ms 回落 120")
	assert_eq(empty["color"], Color("#FFF3DC"), "缺 color 回落默认色")
	# 越界夹取
	var clamped := BOUNDARY_LAYERS[1]
	var layer := VfxRecipeNorm._normalize_layer(clamped)
	assert_eq(layer["start_ms"], 0, "start_ms 负值夹到 0")
	assert_eq(layer["life_ms"], 800, "life_ms 超上限夹到 800")
	assert_eq(layer["color"], Color("#FF8800"), "color 去空白后解析")
	assert_eq(layer["core_color"], Color("#bbaadd"), "core_color 按 3 位 hex 解析（保持拆分前行为）")
	var mist := VfxRecipeNorm._normalize_layer(BOUNDARY_LAYERS[3])
	assert_eq(mist["lobes"], 8, "lobes 夹到上限")
	assert_eq(mist["drift_x"], -160.0, "drift_x 夹到 -160")
	assert_almost_eq(float(mist["flatten"]), 0.15, 0.0001, "flatten 夹到下限")
	var impact := VfxRecipeNorm._normalize_impact(BOUNDARY_IMPACTS[2])
	assert_eq(impact["hitflash_ms"], 200, "hitflash_ms 夹到 200")
	assert_almost_eq(float(impact["jitter_px"]), 9.0, 0.0001, "jitter_px 夹到 9")
	assert_eq(impact["float_delay_ms"], 0, "缺 float_delay_ms 为 0")
	# 未知 tier 键丢弃、非字典/非数值字段剔除
	var scale := VfxRecipeNorm._normalize_tier_scale(BOUNDARY_TIER_SCALES[2])
	assert_eq(scale.keys(), ["tier3"], "未知键 4/bad 丢弃")
	assert_eq((scale["tier3"] as Dictionary).keys(), ["extra_delay_ms"], "非数值 size_mult 丢弃")
	assert_eq(VfxRecipeNorm._normalize_tier_scale("not_a_dict"), {}, "非字典 tier_scale 回落空表")
	assert_eq(VfxRecipeNorm._normalize_tier_scale([]), {}, "数组 tier_scale 回落空表")
	var alt := VfxRecipeNorm._normalize_tier_scale(BOUNDARY_TIER_SCALES[7])
	assert_eq(alt.keys(), ["tier2"], "大小写键归一为 tier2")
	assert_eq(VfxRecipeNorm._offset_of("nope"), Vector2.ZERO, "坏 offset 回落零向量")
	assert_false(VfxRecipeNorm._is_color("ff8800"), "无 # 的颜色不认")
	assert_eq(VfxRecipeNorm._safe_id("a/b"), "", "含分隔符 id 不认")


func test_thin_delegates_and_const_aliases_same_source() -> void:
	assert_eq(
		VfxRecipe._normalize_layer(BOUNDARY_LAYERS[1]),
		VfxRecipeNorm._normalize_layer(BOUNDARY_LAYERS[1]),
		"_normalize_layer 薄委托同源"
	)
	assert_eq(
		VfxRecipe._normalize_impact(BOUNDARY_IMPACTS[1]),
		VfxRecipeNorm._normalize_impact(BOUNDARY_IMPACTS[1]),
		"_normalize_impact 薄委托同源"
	)
	assert_eq(
		VfxRecipe._normalize_tier_scale(BOUNDARY_TIER_SCALES[1]),
		VfxRecipeNorm._normalize_tier_scale(BOUNDARY_TIER_SCALES[1]),
		"_normalize_tier_scale 薄委托同源"
	)
	assert_eq(VfxRecipe._tier_scale_key(" Tier3 "), VfxRecipeNorm._tier_scale_key(" Tier3 "))
	assert_eq(VfxRecipe._optional_ms(-3), VfxRecipeNorm._optional_ms(-3), "_optional_ms 薄委托同源")
	assert_eq(
		VfxRecipe._color_of("#FF8800", Color.WHITE),
		VfxRecipeNorm._color_of("#FF8800", Color.WHITE),
		"_color_of 薄委托同源"
	)
	assert_eq(
		VfxRecipe._offset_of([12, -4]), VfxRecipeNorm._offset_of([12, -4]), "_offset_of 薄委托同源"
	)
	assert_eq(VfxRecipe._is_color("#ff8800"), VfxRecipeNorm._is_color("#ff8800"))
	assert_eq(VfxRecipe._safe_id("flame"), VfxRecipeNorm._safe_id("flame"))
	for pair in [
		["LAYER_LIFE_MIN_MS", VfxRecipe.LAYER_LIFE_MIN_MS, VfxRecipeNorm.LAYER_LIFE_MIN_MS],
		["LAYER_LIFE_MAX_MS", VfxRecipe.LAYER_LIFE_MAX_MS, VfxRecipeNorm.LAYER_LIFE_MAX_MS],
		["MAX_HITSTOP_MS", VfxRecipe.MAX_HITSTOP_MS, VfxRecipeNorm.MAX_HITSTOP_MS],
		["MAX_SHAKE_PX", VfxRecipe.MAX_SHAKE_PX, VfxRecipeNorm.MAX_SHAKE_PX],
		["MAX_HITFLASH_MS", VfxRecipe.MAX_HITFLASH_MS, VfxRecipeNorm.MAX_HITFLASH_MS],
		["MAX_JITTER_PX", VfxRecipe.MAX_JITTER_PX, VfxRecipeNorm.MAX_JITTER_PX],
		["MAX_JITTER_DEG", VfxRecipe.MAX_JITTER_DEG, VfxRecipeNorm.MAX_JITTER_DEG],
		["MAX_IMPACT_OFFSET_Y", VfxRecipe.MAX_IMPACT_OFFSET_Y, VfxRecipeNorm.MAX_IMPACT_OFFSET_Y],
		["BLEND_ADD", VfxRecipe.BLEND_ADD, VfxRecipeNorm.BLEND_ADD],
		["DEFAULT_COLOR", VfxRecipe.DEFAULT_COLOR, VfxRecipeNorm.DEFAULT_COLOR],
		["SQUASH_MIN", VfxRecipe.SQUASH_MIN, VfxRecipeNorm.SQUASH_MIN],
		["RAYS_MAX", VfxRecipe.RAYS_MAX, VfxRecipeNorm.RAYS_MAX],
		["MOTES_MAX", VfxRecipe.MOTES_MAX, VfxRecipeNorm.MOTES_MAX],
		["SPAN_MIN_DEG", VfxRecipe.SPAN_MIN_DEG, VfxRecipeNorm.SPAN_MIN_DEG],
		["LOBES_MAX", VfxRecipe.LOBES_MAX, VfxRecipeNorm.LOBES_MAX],
		["FLATTEN_MIN", VfxRecipe.FLATTEN_MIN, VfxRecipeNorm.FLATTEN_MIN],
		["TURNS_MAX", VfxRecipe.TURNS_MAX, VfxRecipeNorm.TURNS_MAX],
		["DRIFT_X_MAX", VfxRecipe.DRIFT_X_MAX, VfxRecipeNorm.DRIFT_X_MAX],
	]:
		assert_eq(pair[1], pair[2], "常量别名同源：%s" % pair[0])


func test_load_recipe_and_normalize_share_the_norm_block() -> void:
	VfxRecipe.clear_cache()
	var recipe := VfxRecipe.load_recipe("skill_yawn")
	assert_false(recipe.is_empty(), "skill_yawn 配方可读")
	var raw: Dictionary = GameAssets.json(VFX_DIR + "/skill_yawn.json")
	var expect := VfxRecipe.normalize(raw)
	assert_eq(recipe, expect, "load_recipe 返回 normalize 结果")
	var layers: Array = recipe.get("layers", [])
	assert_true(layers.size() > 0, "配方有层")
	for entry in layers:
		assert_eq(entry, VfxRecipeNorm._normalize_layer(entry), "已归一化层与新块幂等一致")
	assert_eq(
		VfxRecipe.owns_hit_feedback("skill_yawn"),
		VfxRecipe.owns_hit_feedback("skill_yawn"),
		"owns_hit_feedback 可重复调用"
	)
	assert_true(VfxRecipe.owns_hit_feedback("impact_burst"), "impact_burst 声明了受击反馈")


func test_source_contract_and_line_budget() -> void:
	var recipe_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(RECIPE_SRC))
	var norm_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(NORM_SRC))
	assert_ne(recipe_src, "", "读到 vfx_recipe.gd")
	assert_ne(norm_src, "", "读到 vfx_recipe_norm.gd")
	assert_true(
		recipe_src.split("\n").size() <= 300,
		"vfx_recipe.gd 应 ≤300 行（现 %d）" % recipe_src.split("\n").size()
	)
	assert_true(norm_src.contains("class_name VfxRecipeNorm"), "helper 声明 class_name VfxRecipeNorm")
	assert_true(norm_src.contains("extends RefCounted"), "VfxRecipeNorm 是纯 RefCounted")
	# 宿主保留编排与薄委托
	for kept in [
		"static func path_for(",
		"static func has_recipe(",
		"static func load_recipe(",
		"static func clear_cache(",
		"static func is_valid_recipe(",
		"static func normalize(",
		"static func total_ms(",
		"static func impact_offset_y(",
		"static func owns_hit_feedback(",
		"static func end_ms(",
		"static func is_residue_layer(",
		"static func residue_layers(",
		"static func residue_end_ms(",
		"static func main_end_ms(",
		"static func residue_tail_ms(",
	]:
		assert_ne(recipe_src.find(kept), -1, "编排函数留在 VfxRecipe：%s" % kept)
	for delegate in [
		"static func _normalize_layer(",
		"static func _normalize_impact(",
		"static func _normalize_tier_scale(",
		"static func _tier_scale_key(",
		"static func _optional_ms(",
		"static func _color_of(",
		"static func _offset_of(",
		"static func _is_color(",
		"static func _safe_id(",
	]:
		assert_ne(recipe_src.find(delegate), -1, "VfxRecipe 保留薄委托：%s" % delegate)
	for binding in [
		"VfxRecipeNorm._normalize_layer(entry)",
		"VfxRecipeNorm._normalize_impact(entry)",
		"VfxRecipeNorm._normalize_tier_scale(value)",
		"VfxRecipeNorm._tier_scale_key(raw)",
		"VfxRecipeNorm._optional_ms(value)",
		"VfxRecipeNorm._color_of(value, fallback)",
		"VfxRecipeNorm._offset_of(value)",
		"VfxRecipeNorm._is_color(value)",
		"VfxRecipeNorm._safe_id(vfx_id)",
		"const LAYER_LIFE_MIN_MS := VfxRecipeNorm.LAYER_LIFE_MIN_MS",
		"const MAX_PEAK_ALPHA := 0.78",
		'const DIR := "res://data/vfx"',
	]:
		assert_ne(recipe_src.find(binding), -1, "薄委托/常量别名指向 VfxRecipeNorm：%s" % binding)
	# 迁出实现不再留在宿主
	var recipe_code: Array[String] = []
	for line in recipe_src.split("\n"):
		if (line as String).strip_edges().begins_with("#"):
			continue
		recipe_code.append(line)
	var recipe_body := "\n".join(recipe_code)
	for gone in ['"lobes": clampi(', '"offset_y":\n', "raw_value", "Color.from_string("]:
		assert_eq(recipe_body.find(gone), -1, "已迁出实现不再留在 VfxRecipe：%s" % gone)
	# helper 不反向引用宿主、不碰节点
	var norm_code: Array[String] = []
	for line in norm_src.split("\n"):
		if (line as String).strip_edges().begins_with("#"):
			continue
		norm_code.append(line)
	var norm_body := "\n".join(norm_code)
	var re := RegEx.new()
	re.compile("\\bVfxRecipe\\b")
	assert_null(re.search(norm_body), "VfxRecipeNorm 不反向引用 VfxRecipe")
	for forbidden in ["queue_redraw(", "draw_texture(", "extends Control", "extends Node"]:
		assert_eq(norm_body.find(forbidden), -1, "VfxRecipeNorm 不碰节点：%s" % forbidden)
	for moved in [
		"static func _normalize_layer(",
		"static func _normalize_impact(",
		"static func _normalize_tier_scale(",
		"static func _tier_scale_key(",
		"static func _optional_ms(",
		"static func _color_of(",
		"static func _offset_of(",
		"static func _is_color(",
		"static func _safe_id(",
	]:
		assert_ne(norm_src.find(moved), -1, "helper 承接：%s" % moved)
