extends GutTest

## vfx-recipe-query-extract 契约：VfxRecipe 的校验与查询块（is_valid_recipe / total_ms /
## impact_offset_y / end_ms / is_residue_layer / residue_layers / residue_end_ms / main_end_ms /
## residue_tail_ms）原样迁到 VfxRecipeQuery（view/vfx_recipe_query.gd，全 static 纯函数、入参只有
## 字典/数值/字符串、不碰节点、不反向引用 VfxRecipe，可前向依赖叶子 helper VfxRecipeNorm）；
## KINDS/BLENDS/EASES/RESIDUE_KINDS 常量真值迁 helper、宿主留 const 别名；vfx_recipe.gd 留编排
## 与同名 static 薄委托。查询输出对 data/vfx/*.json 全量配方与拆分前逐字节一致（探针基线锁在
## PROBE_SHA）。

const RECIPE_SRC := "res://view/vfx_recipe.gd"
const QUERY_SRC := "res://view/vfx_recipe_query.gd"
const VFX_DIR := "res://data/vfx"
## 拆分前探针采集：76 份 data/vfx/*.json 的 is_valid_recipe + total_ms(原始/归一) + impact_offset_y(原始/归一)
## + residue_layers kinds + residue_end_ms/main_end_ms/residue_tail_ms 输出 JSON 的 sha256
const PROBE_SHA := "62dca0606408f9f6f9c805a0ea790a10c1830bc17a9c122c9fc981ef50f016bd"


func _hash(text: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode()


func _sample_recipe() -> Dictionary:
	return {
		"id": "probe",
		"total_ms": 200,
		"layers":
		[
			{"kind": "flash", "start_ms": 0, "life_ms": 60},
			{"kind": "blade", "start_ms": 40, "life_ms": 180},
			{"kind": "ripple", "start_ms": 120, "life_ms": 300},
		],
		"impact": {"offset_y": 999.0},
	}


func test_all_data_vfx_query_probe_sha256_baseline() -> void:
	var dir := DirAccess.open(VFX_DIR)
	assert_true(dir != null, "能打开 data/vfx")
	var names: Array = []
	for name in dir.get_files():
		if name.ends_with(".json"):
			names.append(name)
	names.sort()
	var out := []
	for name in names:
		var raw: Variant = GameAssets.json(VFX_DIR + "/" + name)
		if typeof(raw) != TYPE_DICTIONARY:
			out.append([name, "non-dict"])
			continue
		var recipe: Dictionary = raw
		var norm := VfxRecipe.normalize(recipe)
		var rl := VfxRecipe.residue_layers(norm)
		var rl_kinds := []
		for e in rl:
			rl_kinds.append(str(e.get("kind", "")))
		(
			out
			. append(
				[
					name,
					VfxRecipe.is_valid_recipe(recipe),
					VfxRecipe.total_ms(recipe),
					VfxRecipe.total_ms(norm),
					VfxRecipe.impact_offset_y(recipe),
					VfxRecipe.impact_offset_y(norm),
					rl_kinds,
					VfxRecipe.residue_end_ms(norm),
					VfxRecipe.main_end_ms(norm),
					VfxRecipe.residue_tail_ms(norm),
				]
			)
		)
	assert_eq(names.size(), 76, "data/vfx/*.json 有 76 份配方")
	assert_eq(_hash(JSON.stringify(out)), PROBE_SHA, "78 份配方查询探针逐字节基线")


func test_is_valid_recipe_edges() -> void:
	assert_true(VfxRecipeQuery.is_valid_recipe(_sample_recipe()), "合法配方通过")
	assert_false(VfxRecipeQuery.is_valid_recipe({}), "空字典缺 layers 拒绝")
	assert_false(VfxRecipeQuery.is_valid_recipe({"layers": []}), "空 layers 拒绝")
	assert_false(VfxRecipeQuery.is_valid_recipe({"layers": "nope"}), "非数组 layers 拒绝")
	assert_false(VfxRecipeQuery.is_valid_recipe({"layers": [1]}), "层不是字典拒绝")
	var bad_cases := [
		{"kind": "unknown"},
		{"kind": "flash", "blend": "nope"},
		{"kind": "flash", "ease": "nope"},
		{"kind": "flash", "life_ms": 5},
		{"kind": "flash", "life_ms": 9999},
		{"kind": "flash", "start_ms": -1},
		{"kind": "flash", "color": "not-a-color"},
	]
	for bad in bad_cases:
		assert_false(
			VfxRecipeQuery.is_valid_recipe({"layers": [bad]}), "坏层应拒绝：%s" % JSON.stringify(bad)
		)
	assert_true(
		VfxRecipeQuery.is_valid_recipe(
			{"layers": [{"kind": "flash", "life_ms": 20, "start_ms": 0}]}
		),
		"缺省 blend/ease/color 用默认值通过"
	)
	assert_true(
		VfxRecipeQuery.is_valid_recipe(
			{"layers": [{"kind": "mist", "life_ms": 120, "color": "#ff8800"}]}
		),
		"合法 hex 颜色通过"
	)


func test_timing_and_offset_queries() -> void:
	var recipe := _sample_recipe()
	assert_eq(VfxRecipeQuery.total_ms(recipe), 420, "total_ms 被最后一层末端抬高（120+300）")
	assert_eq(VfxRecipeQuery.total_ms({"total_ms": 500, "layers": []}), 500, "空层回落到声明 total_ms")
	assert_eq(VfxRecipeQuery.end_ms({"start_ms": 40, "life_ms": 180}), 220, "end_ms = start + life")
	assert_almost_eq(VfxRecipeQuery.impact_offset_y(recipe), 48.0, 0.0001, "impact_offset_y 夹到 +48")
	assert_almost_eq(
		VfxRecipeQuery.impact_offset_y({"impact": {"offset_y": -999.0}}),
		-48.0,
		0.0001,
		"impact_offset_y 夹到 -48"
	)
	assert_eq(VfxRecipeQuery.impact_offset_y({"impact": "nope"}), 0.0, "非字典 impact 回落 0")
	assert_eq(VfxRecipeQuery.impact_offset_y({}), 0.0, "缺 impact 回落 0")


func test_residue_and_main_layers() -> void:
	var recipe := VfxRecipe.normalize(_sample_recipe())
	assert_true(VfxRecipeQuery.is_residue_layer({"kind": "ripple"}), "ripple 是余韵层")
	assert_false(VfxRecipeQuery.is_residue_layer({"kind": "blade"}), "blade 不是余韵层")
	var rl := VfxRecipeQuery.residue_layers(recipe)
	assert_eq(rl.size(), 1, "样例只有一层余韵")
	assert_eq(str((rl[0] as Dictionary).get("kind", "")), "ripple", "余韵层是 ripple")
	assert_eq(VfxRecipeQuery.residue_end_ms(recipe), 420, "余韵最晚结束 120+300")
	assert_eq(VfxRecipeQuery.main_end_ms(recipe), 220, "主击最晚结束 40+180")
	assert_eq(VfxRecipeQuery.residue_tail_ms(recipe), 200, "余韵尾巴 = 420 - 220")
	var only_residue := {"layers": [{"kind": "pool", "start_ms": 0, "life_ms": 100}]}
	assert_eq(VfxRecipeQuery.main_end_ms(only_residue), 0, "全是余韵层时 main_end_ms 返回 0")
	assert_eq(VfxRecipeQuery.residue_end_ms({}), 0, "无层 residue_end_ms 返回 0")


func test_thin_delegates_and_const_aliases_same_source() -> void:
	var recipe := _sample_recipe()
	assert_eq(
		VfxRecipe.is_valid_recipe(recipe),
		VfxRecipeQuery.is_valid_recipe(recipe),
		"is_valid_recipe 同源"
	)
	assert_eq(VfxRecipe.total_ms(recipe), VfxRecipeQuery.total_ms(recipe), "total_ms 同源")
	assert_eq(
		VfxRecipe.impact_offset_y(recipe),
		VfxRecipeQuery.impact_offset_y(recipe),
		"impact_offset_y 同源"
	)
	assert_eq(VfxRecipe.end_ms({"start_ms": 3, "life_ms": 4}), 7, "end_ms 薄委托同源")
	assert_eq(
		VfxRecipe.is_residue_layer({"kind": "mist"}),
		VfxRecipeQuery.is_residue_layer({"kind": "mist"}),
		"is_residue_layer 同源"
	)
	assert_eq(
		VfxRecipe.residue_layers(recipe), VfxRecipeQuery.residue_layers(recipe), "residue_layers 同源"
	)
	assert_eq(
		VfxRecipe.residue_end_ms(recipe), VfxRecipeQuery.residue_end_ms(recipe), "residue_end_ms 同源"
	)
	assert_eq(VfxRecipe.main_end_ms(recipe), VfxRecipeQuery.main_end_ms(recipe), "main_end_ms 同源")
	assert_eq(
		VfxRecipe.residue_tail_ms(recipe),
		VfxRecipeQuery.residue_tail_ms(recipe),
		"residue_tail_ms 同源"
	)
	for pair in [
		["KINDS", VfxRecipe.KINDS, VfxRecipeQuery.KINDS],
		["BLENDS", VfxRecipe.BLENDS, VfxRecipeQuery.BLENDS],
		["EASES", VfxRecipe.EASES, VfxRecipeQuery.EASES],
		["RESIDUE_KINDS", VfxRecipe.RESIDUE_KINDS, VfxRecipeQuery.RESIDUE_KINDS],
		["BLEND_ADD", VfxRecipe.BLEND_ADD, VfxRecipeNorm.BLEND_ADD],
		["BLEND_MIX", VfxRecipe.BLEND_MIX, VfxRecipeQuery.BLEND_MIX],
		["LAYER_LIFE_MIN_MS", VfxRecipe.LAYER_LIFE_MIN_MS, VfxRecipeNorm.LAYER_LIFE_MIN_MS],
		["LAYER_LIFE_MAX_MS", VfxRecipe.LAYER_LIFE_MAX_MS, VfxRecipeNorm.LAYER_LIFE_MAX_MS],
	]:
		assert_eq(pair[1], pair[2], "常量别名同源：%s" % pair[0])
	assert_eq(VfxRecipeQuery.KINDS.size(), 27, "KINDS 闭集 27 项")
	assert_eq(VfxRecipeQuery.RESIDUE_KINDS.size(), 11, "RESIDUE_KINDS 闭集 11 项")


func test_source_contract_and_line_budget() -> void:
	var recipe_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(RECIPE_SRC))
	var query_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(QUERY_SRC))
	assert_ne(recipe_src, "", "读到 vfx_recipe.gd")
	assert_ne(query_src, "", "读到 vfx_recipe_query.gd")
	assert_true(
		recipe_src.split("\n").size() <= 215,
		"vfx_recipe.gd 应 ≤215 行（现 %d）" % recipe_src.split("\n").size()
	)
	assert_true(
		query_src.split("\n").size() <= 180,
		"vfx_recipe_query.gd 应 ≤180 行（现 %d）" % query_src.split("\n").size()
	)
	assert_true(
		query_src.contains("class_name VfxRecipeQuery"), "helper 声明 class_name VfxRecipeQuery"
	)
	assert_true(query_src.contains("extends RefCounted"), "VfxRecipeQuery 是纯 RefCounted")
	for kept in [
		"static func path_for(",
		"static func has_recipe(",
		"static func load_recipe(",
		"static func clear_cache(",
		"static func normalize(",
		"static func owns_hit_feedback(",
	]:
		assert_ne(recipe_src.find(kept), -1, "编排函数留在 VfxRecipe：%s" % kept)
	for delegate in [
		"static func is_valid_recipe(",
		"static func total_ms(",
		"static func impact_offset_y(",
		"static func end_ms(",
		"static func is_residue_layer(",
		"static func residue_layers(",
		"static func residue_end_ms(",
		"static func main_end_ms(",
		"static func residue_tail_ms(",
	]:
		assert_ne(recipe_src.find(delegate), -1, "VfxRecipe 保留薄委托：%s" % delegate)
	for binding in [
		"VfxRecipeQuery.is_valid_recipe(raw)",
		"VfxRecipeQuery.total_ms(recipe)",
		"VfxRecipeQuery.impact_offset_y(recipe)",
		"VfxRecipeQuery.end_ms(layer)",
		"VfxRecipeQuery.is_residue_layer(layer)",
		"VfxRecipeQuery.residue_layers(recipe)",
		"VfxRecipeQuery.residue_end_ms(recipe)",
		"VfxRecipeQuery.main_end_ms(recipe)",
		"VfxRecipeQuery.residue_tail_ms(recipe)",
		"const KINDS := VfxRecipeQuery.KINDS",
		"const BLENDS := VfxRecipeQuery.BLENDS",
		"const EASES := VfxRecipeQuery.EASES",
		"const RESIDUE_KINDS := VfxRecipeQuery.RESIDUE_KINDS",
	]:
		assert_ne(recipe_src.find(binding), -1, "薄委托/常量别名指向 VfxRecipeQuery：%s" % binding)
	# helper 承接迁移函数、不反向引用宿主、不碰节点
	for moved in [
		"static func is_valid_recipe(",
		"static func total_ms(",
		"static func impact_offset_y(",
		"static func end_ms(",
		"static func is_residue_layer(",
		"static func residue_layers(",
		"static func residue_end_ms(",
		"static func main_end_ms(",
		"static func residue_tail_ms(",
		"const KINDS := [",
		"const RESIDUE_KINDS := [",
	]:
		assert_ne(query_src.find(moved), -1, "helper 承接：%s" % moved)
	var query_code: Array[String] = []
	for line in query_src.split("\n"):
		if (line as String).strip_edges().begins_with("#"):
			continue
		query_code.append(line)
	var query_body := "\n".join(query_code)
	var re := RegEx.new()
	re.compile("\\bVfxRecipe\\b")
	assert_null(re.search(query_body), "VfxRecipeQuery 不反向引用 VfxRecipe")
	for forbidden in ["queue_redraw(", "draw_texture(", "extends Control", "extends Node"]:
		assert_eq(query_body.find(forbidden), -1, "VfxRecipeQuery 不碰节点：%s" % forbidden)
	# 迁出实现不再留在宿主
	var recipe_code: Array[String] = []
	for line in recipe_src.split("\n"):
		if (line as String).strip_edges().begins_with("#"):
			continue
		recipe_code.append(line)
	var recipe_body := "\n".join(recipe_code)
	for gone in [
		"if not KINDS.has(", "if not BLENDS.has(", "if not EASES.has(", '"dizzy",\n\t"mist",'
	]:
		assert_eq(recipe_body.find(gone), -1, "已迁出实现/真值不再留在 VfxRecipe：%s" % gone)
