extends GutTest

## 元素系语义粒子（冰 / 水 / 火 / 烟 / 雾 / 毒 / 眩晕）：
## 7 套演示配方能加载并 normalize、11 个新 kind 有专属画法且命令全是有限数、
## 同一 progress 重画完全一致（暂停冻结 / 截图可复现）、3★ 乘区比 1★ 大、
## 旧 16 种 kind 与旧配方字段不变。

const ELEMENTS := [
	"elem_fire",
	"elem_ice",
	"elem_water",
	"elem_smoke",
	"elem_mist",
	"elem_poison",
	"elem_stun",
]
const EXPECT_KINDS := {
	"elem_fire": ["flame", "ember", "flash"],
	"elem_ice": ["shard", "frost_ring", "ember", "flash"],
	"elem_water": ["ripple", "splash", "droplet"],
	"elem_smoke": ["smoke"],
	"elem_mist": ["mist"],
	"elem_poison": ["miasma", "bubble", "pool"],
	"elem_stun": ["dizzy", "ember", "flash"],
}
const NEW_KINDS := [
	"flame",
	"ember",
	"shard",
	"frost_ring",
	"ripple",
	"splash",
	"smoke",
	"miasma",
	"bubble",
	"dizzy",
	"mist",
]
const OLD_KINDS := [
	"blade",
	"flash",
	"residue",
	"burst",
	"mote",
	"ring",
	"pool",
	"link",
	"mark",
	"note",
	"cloud",
	"droplet",
	"plus",
	"bolt",
	"dome",
	"wedge",
]
const FROM := Vector2(20, 120)
const TO := Vector2(140, 140)
const HIT := Vector2(140, 140)


## 记录绘制命令的假画布：VfxShapes 只调用这四个方法，headless 下也能验形状。
class DrawSpy:
	extends RefCounted

	var cmds: Array = []

	func draw_circle(
		pos: Vector2,
		radius: float,
		color: Color,
		_filled: bool = true,
		_width: float = -1.0,
		_antialiased: bool = false
	) -> void:
		cmds.append({"op": "circle", "pos": pos, "r": radius, "color": color})

	func draw_colored_polygon(points: PackedVector2Array, color: Color) -> void:
		cmds.append({"op": "poly", "points": points, "color": color})

	func draw_polyline(
		points: PackedVector2Array, color: Color, width: float = -1.0, _antialiased: bool = false
	) -> void:
		cmds.append({"op": "polyline", "points": points, "color": color, "w": width})

	func draw_line(
		from: Vector2, to: Vector2, color: Color, width: float = -1.0, _antialiased: bool = false
	) -> void:
		cmds.append({"op": "line", "from": from, "to": to, "color": color, "w": width})


func _effect(vfx_id: String, star: int = 0) -> VfxEffect:
	var effect := VfxEffect.new()
	effect.setup(vfx_id, FROM, TO, HIT, star)
	return effect


func _first_layer(effect: VfxEffect, kind: String) -> VfxLayer:
	for layer in effect.layers():
		if layer.kind == kind:
			return layer
	return null


func _all_finite(spy: DrawSpy) -> bool:
	var ok := true
	for cmd in spy.cmds:
		if not ok:
			break
		for key in ["pos", "from", "to"]:
			if cmd.has(key) and not (cmd[key] as Vector2).is_finite():
				ok = false
		for key in ["r", "w"]:
			if cmd.has(key) and not is_finite(float(cmd[key])):
				ok = false
		if cmd.has("points"):
			for pt in cmd["points"]:
				if not (pt as Vector2).is_finite():
					ok = false
		if cmd.has("color"):
			var c: Color = cmd["color"]
			if not (is_finite(c.r) and is_finite(c.g) and is_finite(c.b) and is_finite(c.a)):
				ok = false
	return ok


func _bbox(spy: DrawSpy) -> Rect2:
	var first := true
	var box := Rect2()
	for cmd in spy.cmds:
		var pts: Array = []
		if cmd.has("points"):
			for pt in cmd["points"]:
				pts.append(pt)
		elif cmd.has("pos"):
			var r := float(cmd.get("r", 0.0))
			var p: Vector2 = cmd["pos"]
			pts.append(p - Vector2(r, r))
			pts.append(p + Vector2(r, r))
		elif cmd.has("from"):
			pts.append(cmd["from"])
			pts.append(cmd["to"])
		for pt in pts:
			var v: Vector2 = pt
			if first:
				box = Rect2(v, Vector2.ZERO)
				first = false
			else:
				box = box.expand(v)
	return box


func _ops(spy: DrawSpy) -> Dictionary:
	var counts := {}
	for cmd in spy.cmds:
		var op := str(cmd.get("op", ""))
		counts[op] = int(counts.get(op, 0)) + 1
	return counts


func _spy_for(layer: VfxLayer, t: float) -> DrawSpy:
	layer.set_progress(t)
	var spy := DrawSpy.new()
	VfxShapes.draw_kind(layer.kind, spy, layer._shape_params())
	return spy


func test_recipe_files_load_normalize_and_cover_semantic_kinds() -> void:
	VfxRecipe.clear_cache()
	for vfx_id in ELEMENTS:
		assert_true(VfxRecipe.has_recipe(vfx_id), "%s 必须有配方文件" % vfx_id)
		var recipe := VfxRecipe.load_recipe(vfx_id)
		assert_false(recipe.is_empty(), "%s 配方应能加载且通过校验" % vfx_id)
		assert_eq(str(recipe.get("id", "")), vfx_id, "%s 的 id 必须与文件名一致" % vfx_id)
		var total := int(recipe.get("total_ms", 0))
		assert_between(total, 600, 1100, "%s 总时长要在 600~1100ms 看清形态" % vfx_id)
		var kinds := []
		for layer in recipe.get("layers", []):
			var kind := str(layer.get("kind", ""))
			kinds.append(kind)
			assert_true(VfxRecipe.KINDS.has(kind), "%s 含未注册 kind %s" % [vfx_id, kind])
			assert_gte(int(layer.get("start_ms", 0)), 0, "%s 错拍不能为负" % vfx_id)
			assert_between(
				int(layer.get("life_ms", 0)),
				VfxRecipe.LAYER_LIFE_MIN_MS,
				VfxRecipe.LAYER_LIFE_MAX_MS,
				"%s 的 %s 层时长越界" % [vfx_id, kind]
			)
			assert_lte(VfxRecipe.end_ms(layer), total, "%s 的 %s 层超出总时长" % [vfx_id, kind])
			assert_lte(
				float(layer.get("alpha_from", 0.0)),
				VfxRecipe.MAX_PEAK_ALPHA + 0.0001,
				"%s 的 %s 层峰值超过 MAX_PEAK_ALPHA" % [vfx_id, kind]
			)
		for wanted in EXPECT_KINDS[vfx_id]:
			assert_true(kinds.has(str(wanted)), "%s 缺少语义层 %s" % [vfx_id, str(wanted)])


func test_new_kinds_registered_and_old_kinds_untouched() -> void:
	for kind in NEW_KINDS:
		assert_true(VfxRecipe.KINDS.has(kind), "VfxRecipe.KINDS 缺 %s" % kind)
		assert_true(VfxShapes.is_element_kind(kind), "VfxShapes 不认 %s" % kind)
	for kind in OLD_KINDS:
		assert_true(VfxRecipe.KINDS.has(kind), "旧 kind %s 不能被删" % kind)
		assert_false(VfxShapes.is_element_kind(kind), "旧 kind %s 不该走元素画法" % kind)
	assert_eq(VfxRecipe.KINDS.size(), OLD_KINDS.size() + NEW_KINDS.size(), "kind 总数必须是旧 16 + 新 11")
	assert_eq(VfxLayer.KIND_FLAME, "flame")
	assert_eq(VfxLayer.KIND_EMBER, "ember")
	assert_eq(VfxLayer.KIND_SHARD, "shard")
	assert_eq(VfxLayer.KIND_FROST_RING, "frost_ring")
	assert_eq(VfxLayer.KIND_RIPPLE, "ripple")
	assert_eq(VfxLayer.KIND_SPLASH, "splash")
	assert_eq(VfxLayer.KIND_SMOKE, "smoke")
	assert_eq(VfxLayer.KIND_MIASMA, "miasma")
	assert_eq(VfxLayer.KIND_BUBBLE, "bubble")
	assert_eq(VfxLayer.KIND_DIZZY, "dizzy")
	assert_eq(VfxLayer.KIND_MIST, "mist")


func test_new_recipe_fields_are_clamped_and_defaults_keep_old_recipes_working() -> void:
	var wild := (
		VfxRecipe
		. normalize(
			{
				"id": "wild",
				"layers":
				[
					{
						"kind": "smoke",
						"life_ms": 100,
						"lobes": 999,
						"flatten": -5.0,
						"turns": 99.0,
						"drift_x": 9999.0,
					}
				],
			}
		)
	)
	var layer: Dictionary = (wild.get("layers", []) as Array)[0]
	assert_eq(int(layer.get("lobes", 0)), VfxRecipe.LOBES_MAX, "lobes 要夹到上限")
	assert_almost_eq(
		float(layer.get("flatten", 0.0)), VfxRecipe.FLATTEN_MIN, 0.0001, "flatten 要夹到下限"
	)
	assert_almost_eq(float(layer.get("turns", 0.0)), VfxRecipe.TURNS_MAX, 0.0001, "turns 要夹到上限")
	assert_almost_eq(
		float(layer.get("drift_x", 0.0)), VfxRecipe.DRIFT_X_MAX, 0.0001, "drift_x 要夹到上限"
	)
	var low := VfxRecipe.normalize(
		{"id": "low", "layers": [{"kind": "bubble", "life_ms": 100, "lobes": 0, "turns": 0}]}
	)
	var low_layer: Dictionary = (low.get("layers", []) as Array)[0]
	assert_eq(int(low_layer.get("lobes", 0)), VfxRecipe.LOBES_MIN)
	assert_almost_eq(float(low_layer.get("turns", 0.0)), VfxRecipe.TURNS_MIN, 0.0001)
	var legacy := VfxRecipe.normalize({"id": "old", "layers": [{"kind": "blade", "life_ms": 100}]})
	var legacy_layer: Dictionary = (legacy.get("layers", []) as Array)[0]
	assert_eq(int(legacy_layer.get("lobes", 0)), 3, "旧配方缺省 lobes=3")
	assert_almost_eq(float(legacy_layer.get("flatten", 0.0)), 0.45, 0.0001, "旧配方缺省 flatten=.45")
	assert_almost_eq(float(legacy_layer.get("turns", 0.0)), 1.5, 0.0001, "旧配方缺省 turns=1.5")
	assert_almost_eq(float(legacy_layer.get("drift_x", 1.0)), 0.0, 0.0001, "旧配方缺省 drift_x=0")
	assert_true(VfxRecipe.is_valid_recipe({"layers": [{"kind": "flame", "life_ms": 100}]}))
	assert_true(VfxRecipe.is_valid_recipe({"layers": [{"kind": "dizzy", "life_ms": 100}]}))
	assert_false(VfxRecipe.is_valid_recipe({"layers": [{"kind": "lava", "life_ms": 100}]}))
	for vfx_id in ["slash_arc", "impact_burst", "yawn_puff", "wet_slash"]:
		assert_false(VfxRecipe.load_recipe(vfx_id).is_empty(), "旧配方 %s 仍要能加载" % vfx_id)


func test_element_effects_build_layers_anchored_on_hit() -> void:
	for vfx_id in ELEMENTS:
		var effect := _effect(vfx_id)
		assert_eq(effect.kind, vfx_id)
		assert_false(effect.recipe.is_empty(), "%s 应走配方路径" % vfx_id)
		var layers := effect.layers()
		var defs: Array = effect.recipe.get("layers", [])
		assert_eq(layers.size(), defs.size(), "%s 配方几层就几个层节点" % vfx_id)
		assert_gt(layers.size(), 0)
		for i in layers.size():
			var layer := layers[i]
			var def: Dictionary = defs[i]
			assert_eq(layer.anchor, "hit", "%s 的 %s 层要挂在命中点" % [vfx_id, layer.kind])
			assert_eq(layer._origin, HIT + (def.get("offset", Vector2.ZERO) as Vector2))
			assert_lte(layer.peak_alpha(), VfxRecipe.MAX_PEAK_ALPHA + 0.0001)
			assert_gt(layer.life_ms, 0)
		effect.free()


func test_element_shapes_draw_commands_are_finite_and_deterministic() -> void:
	for vfx_id in ELEMENTS:
		var effect := _effect(vfx_id)
		var seen := 0
		for layer in effect.layers():
			if not VfxShapes.is_element_kind(layer.kind):
				continue
			seen += 1
			for t in [0.0, 0.5, 0.9]:
				layer.set_progress(t)
				var spy := DrawSpy.new()
				VfxShapes.draw_kind(layer.kind, spy, layer._shape_params())
				assert_gt(spy.cmds.size(), 0, "%s 的 %s 层在 t=%.2f 没画任何东西" % [vfx_id, layer.kind, t])
				assert_true(
					_all_finite(spy), "%s 的 %s 层在 t=%.2f 出现 NaN/Inf" % [vfx_id, layer.kind, t]
				)
				var again := DrawSpy.new()
				VfxShapes.draw_kind(layer.kind, again, layer._shape_params())
				assert_eq(
					spy.cmds, again.cmds, "%s 的 %s 层同一 progress 必须画出同一结果" % [vfx_id, layer.kind]
				)
			layer.set_progress(1.0)
			var end_spy := DrawSpy.new()
			VfxShapes.draw_kind(layer.kind, end_spy, layer._shape_params())
			assert_true(_all_finite(end_spy), "%s 的 %s 层末帧不许出 NaN" % [vfx_id, layer.kind])
		assert_gt(seen, 0, "%s 至少要有一层元素 kind" % vfx_id)
		effect.free()


func test_element_shapes_have_distinct_silhouettes_and_motion() -> void:
	## 不是换色圆：火向上舌、水弧/涟漪压扁、冰硬切面、烟软团上升、雾横向宽扁、毒雾+气泡、眩晕绕轨道星。
	var fire := _effect("elem_fire")
	var flame := _first_layer(fire, "flame")
	var flame_spy := _spy_for(flame, 0.5)
	var flame_box := _bbox(flame_spy)
	assert_true(_ops(flame_spy).has("poly"), "火舌要画叶形多边形")
	assert_lt(flame_box.position.y, flame._origin.y - 15.0, "火舌要向上伸")
	fire.free()

	var ice := _effect("elem_ice")
	var shard := _first_layer(ice, "shard")
	var shard_spy := _spy_for(shard, 0.5)
	assert_gte(int(_ops(shard_spy).get("poly", 0)), 2 * shard._motes, "每块冰晶至少两片切面")
	shard_spy = _spy_for(shard, 0.15)
	var early_box := _bbox(shard_spy)
	shard_spy = _spy_for(shard, 0.7)
	var late_box := _bbox(shard_spy)
	assert_gt(late_box.size.x, early_box.size.x, "冰晶要向外飞散")
	var frost := _first_layer(ice, "frost_ring")
	var frost_spy := _spy_for(frost, 0.5)
	assert_true(_ops(frost_spy).has("polyline"), "霜环要画椭圆环")
	var frost_box := _bbox(frost_spy)
	assert_lt(frost_box.size.y, frost_box.size.x * 0.75, "霜环要压扁贴地")
	ice.free()

	var water := _effect("elem_water")
	var ripple := _first_layer(water, "ripple")
	var ripple_spy := _spy_for(ripple, 0.5)
	var ripple_ops := _ops(ripple_spy)
	assert_true(ripple_ops.has("polyline"), "水波要画同心环")
	assert_false(ripple_ops.has("circle"), "水波纹不是圆点")
	var ripple_box := _bbox(ripple_spy)
	assert_lt(ripple_box.size.y, ripple_box.size.x * 0.75, "水波要压扁成地面透视")
	var splash := _first_layer(water, "splash")
	var splash_spy := _spy_for(splash, 0.5)
	var splash_ops := _ops(splash_spy)
	assert_true(splash_ops.has("line"), "水花要带拖尾")
	assert_true(splash_ops.has("circle"), "水花是水滴不是射线")
	water.free()

	var smoke := _effect("elem_smoke")
	var smoke_layer := _first_layer(smoke, "smoke")
	var smoke_spy := _spy_for(smoke_layer, 0.5)
	assert_true(_ops(smoke_spy).has("poly"), "烟团是不规则软块")
	assert_lt(_bbox(smoke_spy).position.y, smoke_layer._origin.y - 10.0, "烟要向上腾")
	smoke.free()

	var mist := _effect("elem_mist")
	var mist_layer := _first_layer(mist, "mist")
	var mist_spy := _spy_for(mist_layer, 0.5)
	var mist_box := _bbox(mist_spy)
	assert_true(_ops(mist_spy).has("poly"), "雾是扁平软团")
	assert_gt(mist_box.size.x, mist_box.size.y * 1.3, "薄雾要横向更宽")
	var mist_late := _spy_for(mist_layer, 0.8)
	assert_gt(_bbox(mist_late).get_center().x, mist_box.get_center().x, "薄雾要横向飘移")
	mist.free()

	var poison := _effect("elem_poison")
	var miasma := _first_layer(poison, "miasma")
	var miasma_box := _bbox(_spy_for(miasma, 0.5))
	assert_true(miasma_box.size.x > 30.0, "毒雾要贴地向四周漫开")
	var bubble := _first_layer(poison, "bubble")
	var bubble_spy := _spy_for(bubble, 0.92)
	var bubble_ops := _ops(bubble_spy)
	assert_true(bubble_ops.has("circle"), "气泡本体是圆泡")
	assert_true(bubble_ops.has("polyline"), "气泡末段要炸成圆环")
	poison.free()

	var stun := _effect("elem_stun")
	var dizzy := _first_layer(stun, "dizzy")
	var dizzy_early := _spy_for(dizzy, 0.2)
	var dizzy_late := _spy_for(dizzy, 0.5)
	assert_true(_ops(dizzy_early).has("poly"), "眩晕是星形不是圆点")
	var star_poly: PackedVector2Array = PackedVector2Array()
	for cmd in dizzy_early.cmds:
		if str(cmd.get("op", "")) == "poly":
			star_poly = cmd["points"]
			break
	assert_gte(star_poly.size(), 10, "五角星至少 10 个顶点")
	assert_ne(dizzy_early.cmds[0], dizzy_late.cmds[0], "眩晕星要绕轨道移动")
	var dizzy_box := _bbox(dizzy_early)
	assert_lt(dizzy_box.size.y, dizzy_box.size.x, "眩晕轨道是扁椭圆（绕头顶）")
	stun.free()


func test_pause_and_progress_window_freeze_layer() -> void:
	var def: Dictionary = (VfxRecipe.load_recipe("elem_fire").get("layers", []) as Array)[1]
	var a := VfxLayer.new()
	var b := VfxLayer.new()
	a.setup(def, PackedVector2Array(), Vector2(100, 120))
	b.setup(def, PackedVector2Array(), Vector2(100, 120))
	a.set_progress(0.42)
	b.set_progress(0.42)
	var spy_a := DrawSpy.new()
	var spy_b := DrawSpy.new()
	VfxShapes.draw_kind("flame", spy_a, a._shape_params())
	VfxShapes.draw_kind("flame", spy_b, b._shape_params())
	assert_eq(spy_a.cmds, spy_b.cmds, "同参数两层同一进度必须完全一致")
	a.set_progress(-0.01)
	assert_false(a.visible, "还没轮到不画")
	a.set_progress(1.01)
	assert_false(a.visible, "演完不画")
	a.set_progress(0.0)
	assert_true(a.visible, "起点可见")
	a.free()
	b.free()
	var effect := _effect("elem_stun")
	add_child_autofree(effect)
	effect.set_process(false)
	var before := effect.layers()[0].progress
	for _i in 4:
		await get_tree().process_frame
	assert_eq(effect.layers()[0].progress, before, "关掉 process（暂停）后进度必须冻住")
	effect.layers()[0].set_progress(0.5)
	var frozen := DrawSpy.new()
	VfxShapes.draw_kind(effect.layers()[0].kind, frozen, effect.layers()[0]._shape_params())
	for _i in 4:
		await get_tree().process_frame
	var after := DrawSpy.new()
	VfxShapes.draw_kind(effect.layers()[0].kind, after, effect.layers()[0]._shape_params())
	assert_eq(frozen.cmds, after.cmds, "暂停期间停在当前采样帧，不自己走时间")


func test_star3_tier_scale_is_bigger_than_star1_for_every_element() -> void:
	VfxRecipe.clear_cache()
	for vfx_id in ELEMENTS:
		var one := _effect(vfx_id, 1)
		var two := _effect(vfx_id, 2)
		var three := _effect(vfx_id, 3)
		assert_lt(one.life_sec(), two.life_sec(), "%s 2★ 应比 1★ 久" % vfx_id)
		assert_lt(two.life_sec(), three.life_sec(), "%s 3★ 应比 2★ 久" % vfx_id)
		assert_gt(three.layers().size(), two.layers().size(), "%s 3★ 多一层余韵" % vfx_id)
		assert_gt(_max_radius(three), _max_radius(one), "%s 3★ 尺寸/位移乘区应大于 1★" % vfx_id)
		assert_gt(_total_motes(three), _total_motes(one), "%s 3★ 粒子数应多于 1★" % vfx_id)
		for effect in [one, two, three]:
			assert_lte(VfxRecipe.total_ms(effect.recipe), VfxRecipe.MAX_TOTAL_MS)
			for layer in effect.layers():
				assert_lte(
					layer.peak_alpha(),
					VfxRecipe.MAX_PEAK_ALPHA + 0.001,
					"%s 的 %s 层 3★ 不许糊白" % [vfx_id, layer.name]
				)
			effect.free()


func _max_radius(effect: VfxEffect) -> float:
	var best := 0.0
	for layer in effect.layers():
		best = maxf(best, maxf(layer._radius_to, layer._spread_px))
	return best


func _total_motes(effect: VfxEffect) -> int:
	var total := 0
	for layer in effect.layers():
		total += layer._motes + layer._lobes
	return total
