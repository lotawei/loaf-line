extends GutTest

## 24 只池内技能的「元素家族 + 签名」配方矩阵（docs/design/skill-vfx-matrix.md）：
## 数据契约（data/skills vfx → data/vfx/skill_<skill_id>.json → VfxLibrary 注册）、
## 7 个元素家族每种 ≥2、每份配方 ≥2 种不同 kind、锚点/色盘/时长/峰值 alpha 在限、
## 暂停冻结（同 progress 重画一致）、3★ 比 1★ 更强。

const ROSTER_PATH := "res://data/roster/pool_24.json"
const SKILL_DIR := "res://data/skills"
const VFX_DIR := "res://data/vfx"
const ELEMENT_FAMILIES := ["fire", "ice", "water", "smoke", "mist", "poison", "stun"]
const ALL_FAMILIES := ["fire", "ice", "water", "smoke", "mist", "poison", "stun", "mixed"]
## 出手者→敌方前排的定向技能：除命中点层外，还要有一层挂在出手者（谁在施法）
const DIRECTED_SKILLS := ["wet_towel", "yawn", "chorus_distract"]
const ANCHORS := ["hit", "start"]
const MIN_TOTAL_MS := 550
const MAX_TOTAL_MS := 1100
const MIN_KINDS := 2


func _roster() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROSTER_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	return (parsed as Dictionary).get("units", [])


func _raw_recipe(vfx_id: String) -> Dictionary:
	var path := "%s/%s.json" % [VFX_DIR, vfx_id]
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _entries() -> Array:
	var out: Array = []
	var catalog := UnitCatalog.new()
	catalog.load_all()
	for raw_id in _roster():
		var unit_id := str(raw_id)
		var unit: Dictionary = catalog.get_unit(unit_id)
		var skill_id := str(unit.get("skill_id", ""))
		var skill: Dictionary = catalog.get_skill(skill_id)
		var vfx_id := str(skill.get("vfx", ""))
		(
			out
			. append(
				{
					"unit_id": unit_id,
					"skill_id": skill_id,
					"vfx_id": vfx_id,
					"raw": _raw_recipe(vfx_id),
					"recipe": VfxRecipe.load_recipe(vfx_id),
				}
			)
		)
	return out


func _skill_recipe_ids() -> Array:
	var ids: Array = []
	var dir := DirAccess.open(VFX_DIR)
	if dir == null:
		return ids
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if (
			not dir.current_is_dir()
			and file_name.begins_with("skill_")
			and file_name.ends_with(".json")
		):
			ids.append(file_name.trim_suffix(".json"))
		file_name = dir.get_next()
	dir.list_dir_end()
	ids.sort()
	return ids


func _is_hex(value: Variant) -> bool:
	var text := str(value).strip_edges()
	return text.begins_with("#") and Color.html_is_valid(text)


func _max_radius(effect: VfxEffect) -> float:
	var best := 0.0
	for layer in effect.layers():
		best = maxf(best, maxf(layer._radius_to, layer._spread_px))
	return best


func _effect(vfx_id: String, star: int) -> VfxEffect:
	var effect := VfxEffect.new()
	effect.setup(vfx_id, Vector2(30, 120), Vector2(150, 140), Vector2(150, 140), star)
	return effect


func test_pool_24_units_all_point_to_their_own_skill_recipe_file() -> void:
	VfxRecipe.clear_cache()
	var entries := _entries()
	assert_eq(entries.size(), 24, "池内 24 只都要被读到")
	var seen := {}
	for entry in entries:
		var unit_id := str(entry["unit_id"])
		var skill_id := str(entry["skill_id"])
		var vfx_id := str(entry["vfx_id"])
		var raw: Dictionary = entry["raw"]
		assert_eq(vfx_id, "skill_%s" % skill_id, "%s 的 vfx 应指向自己的独立配方" % unit_id)
		assert_true(
			VfxLibrary.has_vfx(vfx_id), "%s 的 vfx=%s 必须在 VfxLibrary.IDS" % [unit_id, vfx_id]
		)
		assert_true(VfxRecipe.has_recipe(vfx_id), "%s 缺 data/vfx/%s.json" % [unit_id, vfx_id])
		assert_false((entry["recipe"] as Dictionary).is_empty(), "%s 配方要能加载并 normalize" % vfx_id)
		assert_false(seen.has(vfx_id), "%s 复用了别只的技能配方" % unit_id)
		seen[vfx_id] = true
		assert_eq(str(raw.get("skill_id", "")), skill_id, "%s 配方的 skill_id 要对上" % vfx_id)
		assert_eq(str(raw.get("unit_id", "")), unit_id, "%s 配方的 unit_id 要对上" % vfx_id)
	assert_eq(seen.size(), 24, "24 个配方 id 互不重复")


func test_recipe_files_are_24_unique_and_declare_family() -> void:
	var ids := _skill_recipe_ids()
	assert_eq(ids.size(), 24, "data/vfx 下应有 24 份 skill_<skill_id>.json")
	var counts := {}
	for vfx_id in ids:
		var raw := _raw_recipe(str(vfx_id))
		assert_false(raw.is_empty(), "%s.json 要能解析" % vfx_id)
		assert_eq(str(raw.get("id", "")), str(vfx_id), "%s 的 id 必须与文件名一致" % vfx_id)
		var family := str(raw.get("family", ""))
		assert_true(ALL_FAMILIES.has(family), "%s 的 family=%s 不在家族表里" % [vfx_id, family])
		counts[family] = int(counts.get(family, 0)) + 1
	for family in ELEMENT_FAMILIES:
		assert_gte(int(counts.get(family, 0)), 2, "元素家族 %s 至少被 2 个技能使用" % family)
	assert_eq(int(counts.get("mixed", 0)), 4, "非元素/混合 4 只")


func test_every_recipe_composes_at_least_two_distinct_kinds() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		var recipe: Dictionary = entry["recipe"]
		var kinds := {}
		for layer in recipe.get("layers", []):
			var kind := str((layer as Dictionary).get("kind", ""))
			assert_true(VfxRecipe.KINDS.has(kind), "%s 含未注册 kind %s" % [vfx_id, kind])
			kinds[kind] = true
		assert_gte(kinds.size(), MIN_KINDS, "%s 至少 2 种不同形态，不能只是换色同一种光" % vfx_id)
		assert_gte((recipe.get("layers", []) as Array).size(), 3, "%s 至少 3 层才有层次" % vfx_id)


func test_every_layer_has_palette_and_sane_anchor() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		var skill_id := str(entry["skill_id"])
		var anchors := {}
		for layer in entry["raw"].get("layers", []) as Array:
			var def: Dictionary = layer
			var label := "%s 的 %s 层" % [vfx_id, str(def.get("kind", "?"))]
			assert_true(_is_hex(def.get("color", "")), "%s 缺 color 色盘" % label)
			assert_true(_is_hex(def.get("core_color", "")), "%s 缺 core_color 色盘" % label)
			var anchor := str(def.get("anchor", ""))
			assert_true(ANCHORS.has(anchor), "%s anchor=%s 只能是 hit/start" % [label, anchor])
			assert_true(
				str(def.get("blend", "")) in VfxRecipe.BLENDS, "%s blend 只能是 add/mix" % label
			)
			anchors[anchor] = true
		if DIRECTED_SKILLS.has(skill_id):
			assert_true(anchors.has("start"), "%s 是定向技能，要有一层挂在出手者" % vfx_id)
			assert_true(anchors.has("hit"), "%s 是定向技能，命中点必须有层" % vfx_id)
		else:
			assert_true(
				anchors.has("hit") and not anchors.has("start"), "%s 自身技能全部锚在 hit（自己身上）" % vfx_id
			)


func test_every_recipe_bounds_total_ms_and_peak_alpha() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		var recipe: Dictionary = entry["recipe"]
		var total := int(recipe.get("total_ms", 0))
		assert_between(total, MIN_TOTAL_MS, MAX_TOTAL_MS, "%s 总时长要在 550~1100ms" % vfx_id)
		for layer in recipe.get("layers", []):
			var def: Dictionary = layer
			var label := "%s 的 %s 层" % [vfx_id, str(def.get("kind", "?"))]
			assert_gte(int(def.get("start_ms", -1)), 0, "%s 错拍不能为负" % label)
			assert_between(
				int(def.get("life_ms", 0)),
				VfxRecipe.LAYER_LIFE_MIN_MS,
				VfxRecipe.LAYER_LIFE_MAX_MS,
				"%s 时长越界" % label
			)
			assert_lte(VfxRecipe.end_ms(def), total, "%s 超出总时长" % label)
			assert_lte(
				float(def.get("alpha_from", 0.0)),
				VfxRecipe.MAX_PEAK_ALPHA + 0.0001,
				"%s 峰值超过 MAX_PEAK_ALPHA" % label
			)


func test_impact_block_is_light_and_never_takes_over_hit_feedback() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		var impact: Dictionary = (entry["recipe"] as Dictionary).get("impact", {})
		assert_eq(int(impact.get("hitstop_ms", 0)), 0, "%s 技能特效不许顿帧" % vfx_id)
		assert_gte(float(impact.get("squash", 1.0)), 0.99, "%s 不许压扁卡片" % vfx_id)
		assert_almost_eq(float(impact.get("shake_px", 0.0)), 0.0, 0.0001, "%s 不许震屏" % vfx_id)
		assert_false(VfxRecipe.owns_hit_feedback(vfx_id), "%s 不接管受击反馈通道" % vfx_id)


func test_pause_freezes_progress_and_same_progress_redraws_identically() -> void:
	VfxRecipe.clear_cache()
	var effect := _effect("skill_wet_towel", 2)
	add_child_autofree(effect)
	effect.set_process(false)
	var first := effect.layers()[0]
	first.set_progress(0.42)
	var before := first.progress
	for _i in 3:
		await get_tree().process_frame
	assert_eq(first.progress, before, "关掉 process（暂停）后进度必须冻住")
	var a: Dictionary = first._shape_params()
	first.set_progress(0.42)
	var b: Dictionary = first._shape_params()
	assert_eq(a, b, "同一 progress 重画参数完全一致（暂停冻结 / 截图可复现）")
	first.set_progress(-0.01)
	assert_false(first.visible, "还没轮到不画")
	first.set_progress(1.01)
	assert_false(first.visible, "演完不画")
	first.set_progress(0.0)
	assert_true(first.visible, "起点可见")


func test_star3_is_stronger_than_star1_for_every_skill_recipe() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		var one := _effect(vfx_id, 1)
		var two := _effect(vfx_id, 2)
		var three := _effect(vfx_id, 3)
		assert_lt(one.life_sec(), two.life_sec(), "%s 2★ 应比 1★ 久" % vfx_id)
		assert_lt(two.life_sec(), three.life_sec(), "%s 3★ 应比 2★ 久" % vfx_id)
		assert_gt(three.layers().size(), two.layers().size(), "%s 3★ 多一层余韵" % vfx_id)
		assert_gt(_max_radius(three), _max_radius(one), "%s 3★ 尺寸乘区应大于 1★" % vfx_id)
		for effect in [one, two, three]:
			assert_lte(
				VfxRecipe.total_ms(effect.recipe),
				VfxRecipe.MAX_TOTAL_MS,
				"%s 星级缩放后总时长也不能超上限" % vfx_id
			)
			for layer in effect.layers():
				assert_lte(
					layer.peak_alpha(),
					VfxRecipe.MAX_PEAK_ALPHA + 0.001,
					"%s 的 %s 层 3★ 不许糊白" % [vfx_id, layer.name]
				)
			effect.free()
