extends GutTest

## 三套特效（星爆 / 治疗 / 护盾）走和 slash_arc 同一套配方：data/vfx/<id>.json 决定层数、
## 错拍、时长、混合模式与命中冲击。这里只验数据契约与锚点：
## 文件在、层数够、时长和顿帧在安全区间、每层都锚在受击者、缺文件回退不崩、三套不互相覆盖。
## 像素长什么样交给截图，不在这里比颜色。

const PACKS := ["impact_burst", "heal_rise", "shield_ping"]
const MIN_LAYERS := 3
const FROM := Vector2(10, 10)
const TO := Vector2(120, 60)
const HIT := Vector2(300, 320)


func _recipe(id: String) -> Dictionary:
	return VfxRecipe.load_recipe(id)


func _layers(id: String) -> Array:
	return _recipe(id).get("layers", [])


func _kinds(id: String) -> Array:
	var out := []
	for layer in _layers(id):
		out.append(str(layer.get("kind", "")))
	return out


func test_every_pack_has_a_recipe_file_with_three_layers() -> void:
	for id in PACKS:
		assert_true(VfxRecipe.has_recipe(id), "%s 必须有 data/vfx/%s.json" % [id, id])
		var recipe := _recipe(id)
		assert_false(recipe.is_empty(), "%s 配方应能加载" % id)
		assert_eq(str(recipe.get("id", "")), id, "%s 文件里的 id 必须与文件名一致" % id)
		assert_gte(_layers(id).size(), MIN_LAYERS, "%s 至少三层" % id)


func test_layer_lifetimes_and_offsets_are_bounded() -> void:
	for id in PACKS:
		for layer in _layers(id):
			var life := int(layer.get("life_ms", 0))
			var start := int(layer.get("start_ms", -1))
			var label := "%s 的 %s 层" % [id, str(layer.get("kind", "?"))]
			assert_gte(life, VfxRecipe.LAYER_LIFE_MIN_MS, "%s 时长不能短到看不见" % label)
			assert_lte(life, VfxRecipe.LAYER_LIFE_MAX_MS, "%s 不能赖在屏幕上" % label)
			assert_gte(start, 0, "%s 的 start_ms 必须非负" % label)


func test_total_ms_covers_the_last_layer_end() -> void:
	for id in PACKS:
		var last_end := 0
		for layer in _layers(id):
			last_end = maxi(last_end, VfxRecipe.end_ms(layer))
		assert_gte(VfxRecipe.total_ms(_recipe(id)), last_end, "%s 的总时长不能短于最后一层" % id)


func test_hitstop_never_exceeds_the_cap() -> void:
	for id in PACKS:
		var impact: Dictionary = _recipe(id).get("impact", {})
		assert_true(impact.has("hitstop_ms"), "%s 要有 impact 块（用来定圆心）" % id)
		assert_lte(int(impact.get("hitstop_ms", 0)), VfxRecipe.MAX_HITSTOP_MS, "%s 顿帧过久会卡手感" % id)


func test_heal_and_shield_do_not_hit_the_card() -> void:
	## 治疗和格挡都不该「锤一下」：不顿帧、不压扁、不震屏。数据写错会直接读出拳感。
	for id in ["heal_rise", "shield_ping"]:
		var impact: Dictionary = _recipe(id).get("impact", {})
		assert_eq(int(impact.get("hitstop_ms", -1)), 0, "%s 不许顿帧" % id)
		assert_almost_eq(float(impact.get("squash", 0.0)), 1.0, 0.001, "%s 不许压卡片" % id)
		assert_almost_eq(float(impact.get("shake_px", -1.0)), 0.0, 0.001, "%s 不许震屏" % id)


func test_every_layer_is_anchored_on_the_victim() -> void:
	## 缺陷回归：光圈曾经挂在出手者身上。这三套全部锚 hit，不许有一层锚 start。
	for id in PACKS:
		for layer in _layers(id):
			assert_eq(
				str(layer.get("anchor", "start")),
				"hit",
				"%s 的 %s 层必须锚在受击者身上" % [id, str(layer.get("kind", "?"))]
			)


func test_built_layers_draw_on_the_victim_not_the_attacker() -> void:
	for id in PACKS:
		var effect := VfxLibrary.make(id, FROM, TO, HIT)
		assert_false(effect.recipe.is_empty(), "%s 应走配方路径" % id)
		var layers := effect.layers()
		assert_eq(layers.size(), _layers(id).size(), "%s 配方几层就几个层节点" % id)
		for layer in layers:
			assert_eq(layer.anchor, "hit")
			assert_eq(layer._origin, effect.hit_pos, "%s 的层必须画在命中圆心上" % id)
			assert_ne(layer._origin, effect.from_pos, "%s 的层不许画在出手者身上" % id)
		assert_ne(effect.hit_pos, FROM, "%s 的命中圆心不能是出手者" % id)
		effect.free()


func test_each_pack_carries_its_own_semantics() -> void:
	var burst := _kinds("impact_burst")
	assert_true(burst.has("wedge"), "重击要用厚楔，不是细星芒射线")
	assert_true(burst.has("flash"), "重击要有芯闪")
	var heal := _kinds("heal_rise")
	assert_true(heal.has("plus"), "治疗要用十字上浮，不是圆光点")
	assert_true(heal.has("flash"), "治疗要有柔光层")
	var shield := _kinds("shield_ping")
	assert_true(shield.has("dome"), "护盾要有穹顶泡")
	assert_true(shield.has("ring"), "护盾仍保留朝向半环")
	assert_eq(int(_layers("impact_burst")[1].get("rays", 0)), 8, "厚楔扇形 Phase 1.5 起 8 瓣")
	assert_eq(int(_layers("heal_rise")[1].get("motes", 0)), 6, "治疗固定 6 个十字")


func test_ring_faces_the_attacker() -> void:
	## 半环要撑在被打的那一侧：朝向由表现层按「受击者朝出手者」算，不看数据乱转。
	var effect := VfxLibrary.make("shield_ping", Vector2(0, 0), Vector2(0, 0), Vector2(200, 0))
	var rings := 0
	for layer in effect.layers():
		if layer.kind != VfxLayer.KIND_RING:
			continue
		rings += 1
		assert_almost_eq(layer.facing.x, -1.0, 0.001, "护盾要朝向左侧的出手者")
		assert_almost_eq(layer.facing.y, 0.0, 0.001)
	assert_gte(rings, 1)
	effect.free()


func test_packs_do_not_override_each_other() -> void:
	var seen := {}
	for id in PACKS:
		assert_true(VfxLibrary.has_vfx(id), "%s 必须在特效表里" % id)
		assert_ne(_kinds(id).size(), 0)
		var signature := (
			"%s|%d|%s" % [str(_recipe(id).get("id", "")), _layers(id).size(), _kinds(id)]
		)
		assert_false(seen.has(signature), "%s 的配方签名和别的特效撞了" % id)
		seen[signature] = id
	assert_eq(seen.size(), PACKS.size(), "三套配方必须各自独立")


func test_missing_recipe_falls_back_without_crash() -> void:
	## 1) 路径非法的 id 一律当「没配方」；2) 哈欠/翻肚已升配方，仍要能构造；
	## 3) 表里没有的 id 在库里回退到默认特效，绝不因为缺文件崩掉。
	for missing in ["", "impact_burst/../../etc/passwd"]:
		assert_false(VfxRecipe.has_recipe(missing), "%s 不该被当成有配方" % missing)
		assert_true(VfxRecipe.load_recipe(missing).is_empty(), "缺配方返回空字典而不是崩")
	assert_true(VfxRecipe.has_recipe("skill_yawn"), "哈欠已有配方文件")
	var yawn := VfxLibrary.make("skill_yawn", Vector2.ZERO, Vector2(80, 0))
	assert_false(yawn.recipe.is_empty(), "哈欠走配方层")
	assert_gt(yawn.layers().size(), 0)
	assert_gt(yawn.life_sec(), 0.0)
	yawn.free()
	var unknown := VfxLibrary.make("no_such_vfx", Vector2.ZERO, Vector2(80, 0))
	assert_not_null(unknown, "未知 id 也要出画面")
	assert_gt(unknown.life_sec(), 0.0)
	unknown.free()


func test_packs_never_bloom_past_the_alpha_cap() -> void:
	for id in PACKS:
		var effect := VfxLibrary.make(id, FROM, TO, HIT)
		for layer in effect.layers():
			assert_lte(
				layer.peak_alpha(),
				VfxRecipe.MAX_PEAK_ALPHA,
				"%s 的 %s 层峰值 alpha 会把角色糊白" % [id, layer.name]
			)
		effect.free()


## 战斗打击感 Phase 1.5：impact_burst 是「一眼看得见的命中冲击」——大芯闪 + 8 瓣厚楔 + 扩张大光环 + 整块 impact。
func test_impact_burst_phase15_is_a_visible_punch() -> void:
	var layers := _layers("impact_burst")
	assert_gte(layers.size(), 3, "至少三层：芯闪 / 厚楔 / 扩张环")
	var flash0: Dictionary = layers[0]
	var wedge: Dictionary = layers[1]
	var ring: Dictionary = layers[2]
	assert_eq(str(flash0.get("kind", "")), "flash")
	assert_almost_eq(float(flash0.get("radius_to", 0.0)), 40.0, 0.01, "芯闪半径 18→40")
	assert_almost_eq(float(flash0.get("alpha_from", 0.0)), 0.65, 0.01, "芯闪 alpha .4→.65")
	assert_eq(str(wedge.get("kind", "")), "wedge")
	assert_almost_eq(float(wedge.get("radius_to", 0.0)), 44.0, 0.01, "厚楔半径 28→44")
	assert_almost_eq(float(wedge.get("alpha_from", 0.0)), 0.75, 0.01, "厚楔 alpha .5→.75")
	assert_eq(int(wedge.get("rays", 0)), 8, "厚楔 6→8 瓣")
	assert_eq(str(ring.get("kind", "")), "flash")
	assert_almost_eq(float(ring.get("radius_to", 0.0)), 58.0, 0.01, "第三层扩张大光环 24→58")
	assert_almost_eq(float(ring.get("ring_alpha", 0.0)), 1.0, 0.001, "第三层画扩张环")
	var impact: Dictionary = _recipe("impact_burst").get("impact", {})
	assert_eq(int(impact.get("hitstop_ms", 0)), 80, "hitstop 45→80（顶到 MAX_HITSTOP_MS）")
	assert_almost_eq(float(impact.get("shake_px", 0.0)), 8.0, 0.01, "shake 4→8px")
	assert_eq(int(impact.get("shake_ms", 0)), 220, "shake 150→220ms")
	assert_eq(int(impact.get("hitflash_ms", 0)), 150, "hitflash 90→150ms")
	assert_almost_eq(float(impact.get("hitflash_alpha", 0.0)), 0.85, 0.01, "hitflash alpha .55→.85")
	assert_almost_eq(float(impact.get("jitter_px", 0.0)), 9.0, 0.01, "jitter 5→9px")
	assert_almost_eq(float(impact.get("jitter_deg", 0.0)), 3.6, 0.01, "jitter 2.4→3.6°")
	assert_almost_eq(float(impact.get("squash", 1.0)), 0.86, 0.001, "squash .92→.86")
	assert_almost_eq(float(impact.get("offset_y", 0.0)), 16.0, 0.01, "offset_y 12→16")
