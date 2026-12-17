extends GutTest

## 三层配方特效：data/vfx/<id>.json 驱动层数、时长、混合模式、颜色与命中冲击。
## 只测能测的部分：配方可加载与校验、层节点带加色材质、缺失时回退旧实现不崩、
## 顿帧/屏震是数据且收尾一定把 Engine.time_scale 拉回 1.0。像素长什么样留给截图对比。

const SLASH_ID := "slash_arc"
const RECIPE_PATH := "res://data/vfx/slash_arc.json"
const LAYER_KINDS := ["flash", "blade", "residue"]


func _raw_recipe() -> Dictionary:
	var text := FileAccess.get_file_as_string(RECIPE_PATH)
	assert_ne(text, "", "必须存在 %s" % RECIPE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "配方必须是 JSON 对象")
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _arc_point(i: int) -> Vector2:
	return Vector2(float(i) * 8.0, float(i) * 2.0)


func _make_recipe_effect() -> VfxEffect:
	return VfxLibrary.make(SLASH_ID, Vector2(10, 10), Vector2(120, 60))


func test_recipe_file_loads_with_at_least_three_layers() -> void:
	assert_true(VfxRecipe.has_recipe(SLASH_ID), "slash_arc 必须有配方文件")
	var recipe := VfxRecipe.load_recipe(SLASH_ID)
	assert_false(recipe.is_empty(), "配方应能加载")
	var layers: Array = recipe.get("layers", [])
	assert_gte(layers.size(), 3, "三层配方：闪光 + 刀身 + 残留")
	var kinds := []
	for layer in layers:
		kinds.append(str(layer.get("kind", "")))
	for wanted in LAYER_KINDS:
		assert_true(kinds.has(wanted), "配方缺少 %s 层" % wanted)


func test_every_layer_has_bounded_timing() -> void:
	var recipe := VfxRecipe.load_recipe(SLASH_ID)
	for layer in recipe.get("layers", []):
		var life := int(layer.get("life_ms", 0))
		var start := int(layer.get("start_ms", -1))
		assert_gte(life, VfxRecipe.LAYER_LIFE_MIN_MS, "层时长不能短到看不见")
		assert_lte(life, VfxRecipe.LAYER_LIFE_MAX_MS, "单层不能赖在屏幕上")
		assert_gte(start, 0, "start_ms 必须非负")


func test_total_ms_covers_the_last_layer_end() -> void:
	var raw := _raw_recipe()
	var last_end := 0
	for layer in raw.get("layers", []):
		last_end = maxi(last_end, int(layer.get("start_ms", 0)) + int(layer.get("life_ms", 0)))
	assert_gte(int(raw.get("total_ms", 0)), last_end, "total_ms 不能短于最后一层结束")
	var recipe := VfxRecipe.load_recipe(SLASH_ID)
	assert_gte(VfxRecipe.total_ms(recipe), last_end)


func test_impact_block_exists_and_hitstop_is_safe() -> void:
	var recipe := VfxRecipe.load_recipe(SLASH_ID)
	assert_true(recipe.has("impact"), "命中冲击必须写在配方里")
	var impact: Dictionary = recipe.get("impact", {})
	assert_true(impact.has("hitstop_ms"), "要有顿帧")
	assert_lte(int(impact.get("hitstop_ms", 0)), VfxRecipe.MAX_HITSTOP_MS, "顿帧过久会卡手感")
	assert_gt(int(impact.get("hitstop_ms", 0)), 0, "顿帧必须真的存在")
	assert_gt(float(impact.get("shake_px", 0.0)), 0.0, "要有屏震")
	assert_gt(float(impact.get("shake_ms", 0.0)), 0.0)
	assert_lt(float(impact.get("squash", 1.0)), 1.0, "受击卡片要压扁回弹")
	assert_gt(float(impact.get("squash", 1.0)), 0.7, "压太扁会像缩放 bug")


func test_recipe_effect_builds_one_additive_layer_per_recipe_layer() -> void:
	var effect := _make_recipe_effect()
	assert_false(effect.recipe.is_empty(), "slash_arc 应走配方路径")
	var layers := effect.layers()
	assert_eq(layers.size(), VfxRecipe.load_recipe(SLASH_ID).get("layers", []).size())
	for layer in layers:
		var mat := layer.material as CanvasItemMaterial
		assert_not_null(mat, "%s 层必须有独立材质才能单独设混合模式" % layer.name)
		assert_eq(mat.blend_mode, CanvasItemMaterial.BLEND_MODE_ADD, "层要用加色混合")
		assert_gt(layer.life_ms, 0)
		assert_gte(layer.start_ms, 0)
		assert_ne(layer.color, Color.WHITE, "颜色必须来自数据")
	assert_almost_eq(effect.life_sec(), 0.44, 0.001, "总时长来自 total_ms")
	effect.free()


func test_layers_are_staggered_in_time() -> void:
	var effect := _make_recipe_effect()
	var starts := []
	for layer in effect.layers():
		starts.append(layer.start_ms)
	var late := 0
	for start in starts:
		late = maxi(late, int(start))
	assert_gt(late, 0, "至少有一层要错拍起（闪光/刀身同时、残留后到）")
	assert_gt(starts.size(), 1, "多层才有层次")
	effect.free()


func test_yawn_and_belly_now_use_recipe_layers() -> void:
	## 哈欠 / 翻肚已升到 data/vfx 配方；缺配方的非法路径仍安全回退。
	assert_true(VfxRecipe.has_recipe("skill_yawn"), "哈欠应有元素家族配方")
	assert_true(VfxRecipe.has_recipe("belly_flop"), "翻肚应有配方")
	assert_true(VfxRecipe.load_recipe("not_a_real_vfx_id_xxx").is_empty(), "缺文件返回空字典而不是崩")
	var effect := VfxLibrary.make("skill_yawn", Vector2.ZERO, Vector2(80, 0))
	assert_not_null(effect, "有配方要出画面")
	assert_false(effect.recipe.is_empty(), "哈欠走配方")
	assert_gt(effect.layers().size(), 0, "配方模式应有层节点")
	assert_gt(effect.life_sec(), 0.0)
	effect.free()


func test_broken_recipe_data_is_rejected_not_crashed() -> void:
	var broken := {"id": SLASH_ID, "layers": [{"kind": "blade", "life_ms": 0}]}
	assert_false(VfxRecipe.is_valid_recipe(broken), "时长非法的配方要拒绝")
	var empty_layers := {"id": SLASH_ID, "total_ms": 100, "layers": []}
	assert_false(VfxRecipe.is_valid_recipe(empty_layers), "没有层的配方等于没配方")
	var effect := VfxLibrary.make(SLASH_ID, Vector2.ZERO, Vector2(60, 0))
	assert_gt(effect.life_sec(), 0.0)
	effect.free()


func test_shake_offset_decays_over_time() -> void:
	var early := VfxImpact.shake_offset(0.1, 8.0)
	var mid := VfxImpact.shake_offset(0.5, 8.0)
	var late := VfxImpact.shake_offset(1.0, 8.0)
	assert_gt(early.length(), mid.length(), "屏震幅度必须递减，不能常量跳")
	assert_almost_eq(late.length(), 0.0, 0.001, "收尾必须归零")
	assert_lte(early.length(), 8.0, "不超过配方给的幅度")


func test_hitstop_is_clamped_and_always_restored() -> void:
	assert_eq(VfxImpact.clamp_hitstop(5), 5)
	assert_eq(VfxImpact.clamp_hitstop(500), VfxImpact.MAX_HITSTOP_MS, "再大也不能卡住游戏")
	assert_eq(VfxImpact.clamp_hitstop(-3), 0)
	var host := Node2D.new()
	add_child_autofree(host)
	VfxImpact.hitstop(host, 20)
	assert_almost_eq(Engine.time_scale, VfxImpact.HITSTOP_SCALE, 0.001, "顿帧要压住时间")
	await wait_seconds(0.35)
	assert_almost_eq(Engine.time_scale, 1.0, 0.001, "顿帧结束必须恢复 1.0")


func test_shake_actually_moves_and_returns_canvas_to_zero() -> void:
	var player := VfxPlayer.new()
	add_child_autofree(player)
	player.request_shake(6.0, 0.1)
	var moved := false
	for i in 20:
		player.tick_shake(0.016)
		if get_viewport().canvas_transform.origin.length() > 0.01:
			moved = true
	assert_true(moved, "屏震必须真的推动画面，而不是只改个数字")
	assert_almost_eq(player.shake_progress(), 1.0, 0.001)
	assert_eq(get_viewport().canvas_transform.origin, Vector2.ZERO, "震完画布必须归位")


func test_hit_squashes_card_and_restores_it_even_if_freed_midway() -> void:
	var panel := PanelContainer.new()
	panel.size = Vector2(40, 40)
	add_child_autofree(panel)
	var effect := VfxLibrary.make(SLASH_ID, Vector2.ZERO, Vector2(80, 0))
	effect.impact_target = panel
	add_child_autofree(effect)
	effect._age = 0.1
	effect._tick_recipe(0.0)
	assert_true(effect._impact_fired, "过 at_ms 必须触发冲击")
	assert_lt(panel.scale.x, 1.0, "命中瞬间卡片要被压扁")
	effect.queue_free()
	await wait_process_frames(2)
	assert_almost_eq(panel.scale.x, 1.0, 0.001, "特效中途被回收也必须还原卡片")
	## 顿帧的收尾靠不吃 time_scale 的计时器；这里用帧数等，不用秒数（0.05 倍速下秒数会失真）
	for i in 12:
		await get_tree().process_frame
	assert_almost_eq(Engine.time_scale, 1.0, 0.001, "顿帧不许把时间缩放留在地上")


func test_every_flash_layer_is_anchored_to_the_hit_end() -> void:
	## 缺陷回归：以前的起手白光挂在出手者身上，峰值时「光束往下、光圈在上方角色腹部」。
	## 光圈/白闪只许挂 hit 端，且不许带偏移，否则圆圈又跟光束终点分家。
	var recipe := VfxRecipe.load_recipe(SLASH_ID)
	var flashes := 0
	for layer in recipe.get("layers", []):
		if str(layer.get("kind", "")) != "flash":
			continue
		flashes += 1
		assert_eq(str(layer.get("anchor", "")), "hit", "光圈层必须挂受击端，不许挂在出手者身上")
		assert_eq(layer.get("offset", Vector2.ZERO), Vector2.ZERO, "命中光圈不许偏出光束终点")
	assert_gte(flashes, 2, "命中至少要有光晕 + 光圈两层")


func test_hit_layers_draw_on_the_victim_not_the_attacker() -> void:
	var from := Vector2(10, 10)
	var to := Vector2(120, 60)
	var hit := Vector2(200, 300)
	var dy := VfxRecipe.impact_offset_y(VfxRecipe.load_recipe(SLASH_ID))
	var expect := hit + Vector2(0.0, dy)
	var effect := VfxLibrary.make(SLASH_ID, from, to, hit)
	assert_eq(effect.hit_pos, expect, "命中圆心取受击卡中心再加配方偏移")
	var midpoint := (from + to) * 0.5
	var flashes := 0
	for layer in effect.layers():
		if layer.kind != VfxLayer.KIND_FLASH:
			continue
		flashes += 1
		assert_eq(layer.anchor, "hit")
		assert_eq(layer._origin, expect, "圆圈必须画在受击者身上")
		assert_ne(layer._origin, from, "不许画在出手者身上")
		assert_ne(layer._origin, midpoint, "也不许画在两者中点")
	assert_gte(flashes, 2)
	effect.free()


func test_impact_offset_shifts_ring_and_beam_end_together() -> void:
	## 光圈要下移避开脸部，但光束终点必须跟圆心挪同一个量，否则又变回「不同心」。
	var recipe := VfxRecipe.load_recipe(SLASH_ID)
	var dy := VfxRecipe.impact_offset_y(recipe)
	assert_gt(dy, 0.0, "slash_arc 的光圈必须向下偏移，别盖住眼睛")
	var from := Vector2(10, 10)
	var to := Vector2(120, 60)
	var card := Vector2(200, 300)
	var effect := VfxLibrary.make(SLASH_ID, from, to, card)
	var shift := Vector2(0.0, dy)
	assert_almost_eq(effect.hit_pos.distance_to(card), dy, 0.001, "圆心到卡片中心 = offset_y")
	assert_eq(effect.to_pos - to, shift, "光束终点必须挪同一个量")
	assert_eq(effect.to_pos - to, effect.hit_pos - card, "圆心与终点的偏移必须完全相等")
	assert_eq(effect.from_pos, from, "出手端不许动")
	for layer in effect.layers():
		if layer.kind == VfxLayer.KIND_FLASH:
			assert_eq(layer._origin, effect.hit_pos, "光圈圆心与光束终点必须同一点")
	effect.free()


func test_hit_anchor_falls_back_to_to_global_without_a_victim_card() -> void:
	## 受击者被打飞 / 卡片没了：光圈退回 to_global（同样带偏移），而不是回到出手者。
	var dy := VfxRecipe.impact_offset_y(VfxRecipe.load_recipe(SLASH_ID))
	var shift := Vector2(0.0, dy)
	var player := VfxPlayer.new()
	add_child_autofree(player)
	var orphan := player.play(SLASH_ID, Vector2.ZERO, Vector2(0, 120), null)
	assert_eq(orphan.hit_pos, Vector2(0, 120) + shift, "没有受击卡就退回 to_global")
	var panel := PanelContainer.new()
	panel.position = Vector2(40, 200)
	panel.size = Vector2(40, 40)
	add_child_autofree(panel)
	var anchored := player.play(SLASH_ID, Vector2.ZERO, Vector2(0, 120), panel)
	assert_eq(anchored.hit_pos, Vector2(60, 220) + shift, "有受击卡就以卡片中心为圆心再加偏移")


func test_peak_alpha_stays_under_the_cap() -> void:
	## 峰值糊白是「加色层叠太猛」：单层 alpha 与刀宽都受约束，别只调观感数字。
	var effect := _make_recipe_effect()
	var blade: VfxLayer = null
	for layer in effect.layers():
		assert_lte(
			layer.peak_alpha(),
			VfxRecipe.MAX_PEAK_ALPHA,
			"%s 层峰值 alpha 超过 %.2f 会把像素角色糊白" % [layer.name, VfxRecipe.MAX_PEAK_ALPHA]
		)
		if layer.kind == "blade":
			blade = layer
	assert_not_null(blade, "配方必须有刀身层")
	assert_lte(blade._width_from, 11.0, "刀宽上限 11（Phase 1.5：7→11；再加宽会把角色盖住）")
	effect.free()


func test_invalid_target_side_never_lands_on_another_card() -> void:
	## sim 用 target_side = -1 表示「没有受击者」；以前会按 -1 取到一张己方卡。
	var pos_of := func(side: int, slot: int) -> Vector2:
		return Vector2(float(side * 100 + slot * 10), float(side))
	var ev := {
		"type": "pounce",
		"side": Battle.Side.ENEMY,
		"slot": Board.Slot.FRONT_LEFT,
		"target_side": -1,
		"target_slot": -1,
	}
	assert_false(VfxPlayer.valid_cell(-1, Board.Slot.FRONT_LEFT))
	assert_false(VfxPlayer.valid_cell(Battle.Side.ENEMY, Board.SLOT_COUNT))
	var pts := VfxPlayer.endpoints(ev, pos_of)
	assert_eq(pts[1], pts[0], "没有受击者就退回出手者落点")


func test_impact_fires_in_recipe_mode_only() -> void:
	var effect := _make_recipe_effect()
	assert_true(effect.recipe.has("impact"), "配方模式带冲击块")
	## 哈欠已升配方；软光类 impact 仍应存在（hitstop=0），与斩击冲击链区分
	var yawn := VfxLibrary.make("skill_yawn", Vector2.ZERO, Vector2(40, 0))
	assert_false(yawn.recipe.is_empty(), "哈欠已走配方")
	assert_eq(int(yawn.recipe.get("impact", {}).get("hitstop_ms", -1)), 0, "哈欠不许顿帧")
	effect.free()
	yawn.free()


## 战斗打击感 Phase 1.5：普攻刀弧更宽更长 + 出手→命中速度线 + 暴揍眼的光晕（数据契约，改观感只动 JSON）。
func test_slash_arc_phase15_bolder_blade_speed_line_and_bigger_hit_flash() -> void:
	var recipe := VfxRecipe.load_recipe(SLASH_ID)
	var blade_layer: Dictionary = {}
	var hit_flash: Dictionary = {}
	var speed_line: Dictionary = {}
	for layer in recipe.get("layers", []):
		var kind := str(layer.get("kind", ""))
		if kind == "blade" and blade_layer.is_empty():
			blade_layer = layer
		elif kind == "link":
			speed_line = layer
		elif kind == "flash" and hit_flash.is_empty():
			hit_flash = layer
	assert_false(blade_layer.is_empty(), "刀身层必须在")
	assert_almost_eq(float(blade_layer.get("width_from", 0.0)), 11.0, 0.01, "刀宽 7→11")
	assert_almost_eq(float(blade_layer.get("alpha_from", 0.0)), 0.78, 0.01, "刀身 alpha .6→.78")
	assert_almost_eq(float(blade_layer.get("trail", 0.0)), 0.7, 0.01, "拖尾 .5→.7")
	assert_eq(int(blade_layer.get("life_ms", 0)), 160, "刀身寿命 130→160ms")
	assert_false(speed_line.is_empty(), "必须有一层从出手者到命中点的速度线（link 语义层）")
	assert_eq(str(speed_line.get("anchor", "")), "start", "速度线从出手者画到命中点")
	assert_false(hit_flash.is_empty(), "命中光晕层必须在")
	assert_almost_eq(float(hit_flash.get("radius_to", 0.0)), 32.0, 0.01, "命中光晕半径 20→32")
	assert_almost_eq(float(hit_flash.get("alpha_from", 0.0)), 0.55, 0.01, "命中光晕 alpha .3→.55")
	var impact: Dictionary = recipe.get("impact", {})
	var burst: Dictionary = VfxRecipe.load_recipe("impact_burst").get("impact", {})
	assert_almost_eq(
		float(impact.get("offset_y", 0.0)), 16.0, 0.01, "offset_y 与 impact_burst 对齐（16）"
	)
	assert_almost_eq(
		float(impact.get("squash", 1.0)),
		float(burst.get("squash", 0.0)),
		0.001,
		"同一张受击卡两次 squash 必须同值，不互相打架"
	)
