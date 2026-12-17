extends GutTest

## 技能强度档：`data/vfx/tiers.json` 给同一套配方按星级套乘区（射线/颗粒数、尺寸、时长、额外层）。
## 这里验：表合法且三档齐全、星级→档位映射、缺表回退 tier2（= 配方原样）、
## tier1 < tier2 < tier3 单调递增、乘区不改配方本体、额外层也守得住 alpha 与时长上限。

const TABLE_PATH := "res://data/vfx/tiers.json"
const IMPACT := "impact_burst"
const FROM := Vector2(10, 10)
const TO := Vector2(120, 60)
const HIT := Vector2(300, 320)


func _raw_table() -> Dictionary:
	var text := FileAccess.get_file_as_string(TABLE_PATH)
	assert_ne(text, "", "必须存在 %s" % TABLE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "强度档表必须是 JSON 对象")
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _recipe() -> Dictionary:
	var recipe := VfxRecipe.load_recipe(IMPACT)
	assert_false(recipe.is_empty(), "前提：%s 有配方" % IMPACT)
	return recipe


func _scaled(star: int) -> Dictionary:
	return VfxTier.scaled_recipe_in(_recipe(), star, _raw_table())


func _count_layer(recipe: Dictionary) -> Dictionary:
	## 强度档乘在 wedge/burst 的 rays 上；重击配方已改用厚楔。
	for layer in recipe.get("layers", []):
		var kind := str(layer.get("kind", ""))
		if kind == "wedge" or kind == "burst":
			return layer
	return {}


func test_table_is_valid_and_carries_three_tiers() -> void:
	var raw := _raw_table()
	assert_true(VfxTier.is_valid_table(raw), "强度档表结构必须合法")
	var tiers: Dictionary = raw.get("tiers", {})
	for key in VfxTier.TIER_KEYS:
		assert_true(tiers.has(key), "缺 %s" % key)


func test_tier_numbers_are_in_the_safe_range() -> void:
	for key in VfxTier.TIER_KEYS:
		var entry: Dictionary = (_raw_table().get("tiers", {}) as Dictionary)[key]
		assert_true(VfxTier.is_valid_spec(entry), "%s 的乘区越界" % key)
		assert_between(float(entry.get("count_mult", 0.0)), VfxTier.COUNT_MIN, VfxTier.COUNT_MAX)
		assert_between(float(entry.get("size_mult", 0.0)), VfxTier.SIZE_MIN, VfxTier.SIZE_MAX)
		assert_between(
			float(entry.get("duration_mult", 0.0)), VfxTier.DURATION_MIN, VfxTier.DURATION_MAX
		)
		assert_between(
			int(entry.get("extra_layers", 0)), 0, VfxTier.EXTRA_LAYERS_MAX, "%s 额外层太多" % key
		)


func test_star_maps_to_tier() -> void:
	assert_eq(VfxTier.tier_key(1), "tier1")
	assert_eq(VfxTier.tier_key(2), "tier2")
	assert_eq(VfxTier.tier_key(3), "tier3")
	assert_eq(VfxTier.tier_key(0), "tier2", "不知道星级就按 2★ 现状演")
	assert_eq(VfxTier.tier_key(-4), "tier2")
	assert_eq(VfxTier.tier_key(9), "tier3", "越界星级夹到最高档，不崩")


func test_missing_table_falls_back_to_tier2() -> void:
	## 缺表 / 坏表：所有乘区 1.0（= 配方原样），不是 0 倍、也不是报错。
	assert_false(VfxTier.is_valid_table({}), "空表必须判为不合法")
	var base := _recipe()
	for star in [1, 2, 3]:
		var spec := VfxTier.spec_in({}, star)
		assert_almost_eq(float(spec["count_mult"]), 1.0, 0.001, "缺表时 %d★ 要回退 1.0" % star)
		assert_almost_eq(float(spec["size_mult"]), 1.0, 0.001)
		assert_almost_eq(float(spec["duration_mult"]), 1.0, 0.001)
		assert_eq(int(spec["extra_layers"]), 0)
		var scaled := VfxTier.scaled_recipe_in(base, star, {})
		assert_eq(scaled.get("layers", []).size(), base.get("layers", []).size(), "回退不许改层数")
		assert_eq(int(_count_layer(scaled).get("rays", 0)), 8, "回退就是配方原样 8 瓣厚楔（Phase 1.5）")
		assert_almost_eq(
			float(VfxRecipe.total_ms(scaled)), float(VfxRecipe.total_ms(base)), 0.001, "回退不改时长"
		)


func test_strength_grows_monotonically_with_star() -> void:
	var one := _scaled(1)
	var two := _scaled(2)
	var three := _scaled(3)
	var rays := [
		int(_count_layer(one).get("rays", 0)),
		int(_count_layer(two).get("rays", 0)),
		int(_count_layer(three).get("rays", 0)),
	]
	assert_lt(int(rays[0]), int(rays[1]), "2★ 瓣数必须比 1★ 多（%s）" % [rays])
	assert_lt(int(rays[1]), int(rays[2]), "3★ 瓣数必须比 2★ 多（%s）" % [rays])
	var sizes := [
		float(_count_layer(one).get("radius_to", 0.0)),
		float(_count_layer(two).get("radius_to", 0.0)),
		float(_count_layer(three).get("radius_to", 0.0)),
	]
	assert_lt(float(sizes[0]), float(sizes[1]), "环径必须逐档变大（%s）" % [sizes])
	assert_lt(float(sizes[1]), float(sizes[2]))
	var durations := [
		VfxRecipe.total_ms(one),
		VfxRecipe.total_ms(two),
		VfxRecipe.total_ms(three),
	]
	assert_lt(int(durations[0]), int(durations[1]), "时长必须逐档变长（%s）" % [durations])
	assert_lt(int(durations[1]), int(durations[2]))


func test_tier1_is_four_rays_and_tier3_is_twelve() -> void:
	## 厚楔配方 8 瓣（Phase 1.5：6→8）× 0.5 / 1.0 / 1.5 = 4 / 8 / 12。
	assert_eq(int(_count_layer(_scaled(1)).get("rays", 0)), 4, "1★ 四瓣厚楔")
	assert_eq(int(_count_layer(_scaled(2)).get("rays", 0)), 8, "2★ 八瓣厚楔")
	assert_eq(int(_count_layer(_scaled(3)).get("rays", 0)), 12, "3★ 十二瓣厚楔")


func test_tier3_adds_one_extra_impact_layer() -> void:
	var two := _scaled(2)
	var three := _scaled(3)
	assert_eq(three.get("layers", []).size(), two.get("layers", []).size() + 1, "3★ 要多一层晚到的冲击")
	var last: Dictionary = (three.get("layers", []) as Array).back()
	assert_gt(int(last.get("start_ms", 0)), 0, "额外层必须晚于主层起")


func test_scaling_never_mutates_the_recipe() -> void:
	var recipe := _recipe()
	var before := recipe.duplicate(true)
	VfxTier.scaled_recipe_in(recipe, 1, _raw_table())
	VfxTier.scaled_recipe_in(recipe, 3, _raw_table())
	assert_eq(recipe, before, "乘区只能产出新配方，原配方一个数都不许动")


func test_effects_built_with_star_follow_the_tier() -> void:
	var one := VfxLibrary.make(IMPACT, FROM, TO, HIT, 1)
	var two := VfxLibrary.make(IMPACT, FROM, TO, HIT, 2)
	var three := VfxLibrary.make(IMPACT, FROM, TO, HIT, 3)
	assert_lt(one.life_sec(), two.life_sec(), "1★ 应该比 2★ 收得快")
	assert_gt(three.life_sec(), two.life_sec(), "3★ 应该比 2★ 演得久")
	assert_gt(three.layers().size(), two.layers().size(), "3★ 多一层")
	var one_rays := 0
	for layer in one.layers():
		if layer.kind == VfxLayer.KIND_WEDGE or layer.kind == VfxLayer.KIND_BURST:
			one_rays = maxi(one_rays, layer._rays)
	assert_eq(one_rays, 4, "1★ 厚楔真的按 4 瓣演（8 瓣 × 0.5）")
	for effect in [one, two, three]:
		effect.free()


func test_unknown_star_keeps_the_current_look() -> void:
	## 老调用点（不知道星级）必须和 2★ 一模一样，既有观感不被顺手改掉。
	var unknown := VfxLibrary.make(IMPACT, FROM, TO, HIT)
	var two := VfxLibrary.make(IMPACT, FROM, TO, HIT, 2)
	assert_almost_eq(unknown.life_sec(), two.life_sec(), 0.001)
	assert_eq(unknown.layers().size(), two.layers().size())
	unknown.free()
	two.free()


func test_tiered_layers_stay_bounded() -> void:
	## 三档都不能糊白、不能拖过下一拍、不能把单层时长顶出安全区间。
	for star in [1, 2, 3]:
		var effect := VfxLibrary.make(IMPACT, FROM, TO, HIT, star)
		assert_lte(VfxRecipe.total_ms(effect.recipe), VfxRecipe.MAX_TOTAL_MS, "%d★ 总时长越界" % star)
		for layer in effect.layers():
			assert_between(
				layer.life_ms,
				VfxRecipe.LAYER_LIFE_MIN_MS,
				VfxRecipe.LAYER_LIFE_MAX_MS,
				"%d★ 的 %s 层时长越界" % [star, layer.name]
			)
			assert_lte(
				layer.peak_alpha(),
				VfxRecipe.MAX_PEAK_ALPHA + 0.001,
				"%d★ 的 %s 层会把角色糊白" % [star, layer.name]
			)
		effect.free()
