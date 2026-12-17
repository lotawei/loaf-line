extends GutTest

## 受击反馈链：配方 impact 块里的 hitflash / jitter / float_delay 决定「被打中的人怎么反应」。
## 这里验四件事：
##   1) 数据契约（字段在、范围合理，别写出会糊满屏或抖出界的数）；
##   2) impact 那一刻受击卡真的变亮、抖动、伤害数字入场，且收尾精确复原（不是「接近 0」）；
##   3) 特效中途被回收也照样复原，不许把卡片留在偏移/白光里；
##   4) 单一负责人：配方特效接管后，BattleFx 的旧命中闪白不许再闪第二遍。
## 白闪为什么用加色层而不是 modulate：CanvasItem.modulate 只能压暗（分量 >1 实测被夹到 1），
## 想让受击卡变亮只能在卡片上叠一层白色加色层——轮廓还在，背景不变白。

const ID := "impact_burst"
const KEY := "%d:%d" % [Battle.Side.ENEMY, Board.Slot.FRONT_LEFT]
const FLOAT_KEYS := [
	"hitflash_ms",
	"hitflash_alpha",
	"jitter_px",
	"jitter_deg",
	"jitter_ms",
	"float_delay_ms",
	"squash"
]


func _recipe() -> Dictionary:
	return VfxRecipe.load_recipe(ID)


func _impact() -> Dictionary:
	return _recipe().get("impact", {})


## 与 view/unit_card.gd 同路径的最小卡片：PanelContainer/VBoxContainer/Sprite(+Float)。
func _card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(120, 120)
	var col := VBoxContainer.new()
	col.name = "VBoxContainer"
	panel.add_child(col)
	var sprite := TextureRect.new()
	sprite.name = "Sprite"
	sprite.custom_minimum_size = Vector2(100, 100)
	sprite.size = Vector2(100, 100)
	col.add_child(sprite)
	var flo := Label.new()
	flo.name = "Float"
	flo.text = "7"
	flo.size = Vector2(100, 100)
	sprite.add_child(flo)
	panel.size = Vector2(120, 120)
	return panel


## 在 at_ms 那一刻触发冲击，返回特效；反馈链挂在 effect.hit_feedback() 上。
func _fire_impact(panel: Control) -> VfxEffect:
	var center := VfxPlayer.center_of(panel)
	var effect := VfxLibrary.make(ID, center + Vector2(-140, 0), center, center)
	effect.impact_target = panel
	add_child_autofree(effect)
	var at_ms := float(_impact().get("at_ms", 0))
	effect._age = (at_ms + 1.0) / 1000.0
	effect._tick_recipe(0.0)
	return effect


func test_recipe_declares_the_whole_hit_feedback_chain() -> void:
	var impact := _impact()
	for key in FLOAT_KEYS:
		assert_true(impact.has(key), "impact_burst 的 impact 块缺少 %s" % key)
	assert_gt(int(impact.get("hitflash_ms", 0)), 0, "受击白闪必须有正时长")
	assert_lte(int(impact.get("hitflash_ms", 0)), 200, "白闪超过 200ms 会盖住下一拍")
	assert_between(
		float(impact.get("hitflash_alpha", 0.0)), 0.5, 0.9, "白闪峰值要看得见又不糊成白块（Phase 1.5：.55→.85）"
	)
	assert_between(
		float(impact.get("jitter_px", 0.0)),
		4.0,
		9.0,
		"受击位移要 4~9px，少到 3px 在静态对比里看不出来（Phase 1.5：5→9）"
	)
	assert_gt(float(impact.get("jitter_deg", 0.0)), 0.0, "受击卡要歪一下，纯平移读不出「被撞歪」")
	assert_lte(float(impact.get("jitter_deg", 0.0)), 3.6, "歪斜超过 3.6° 会脱出格子像排版坏了（Phase 1.5：2.4→3.6）")
	assert_gt(int(impact.get("jitter_ms", 0)), 0, "抖动要有时长")
	assert_lte(int(impact.get("jitter_ms", 0)), 200, "抖动超过 200ms 会像卡住")
	assert_lte(int(impact.get("float_delay_ms", 0)), 60, "伤害数字最多比 impact 晚 60ms")
	assert_gte(int(impact.get("float_delay_ms", 0)), 0)
	assert_lt(float(impact.get("squash", 1.0)), 1.0, "受击卡要压扁回弹")


func test_recipe_fields_are_normalized_with_the_same_ranges() -> void:
	## 下游只读 normalize 后的数：越界值必须被夹回安全区间，而不是原样丢进画面。
	var raw: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/vfx/%s.json" % ID)
	)
	var raw_impact: Dictionary = raw["impact"]
	assert_almost_eq(
		float(_impact().get("hitflash_alpha", -1.0)),
		float(raw_impact.get("hitflash_alpha", 0.0)),
		0.0001,
		"合法值不许被 normalize 改掉"
	)
	assert_almost_eq(
		float(_impact().get("jitter_deg", -1.0)),
		float(raw_impact.get("jitter_deg", 0.0)),
		0.0001,
		"合法的歪斜度数不许被 normalize 改掉"
	)
	assert_almost_eq(
		float(_impact().get("jitter_px", -1.0)),
		float(raw_impact.get("jitter_px", 0.0)),
		0.0001,
		"合法的抖动幅度不许被 MAX_JITTER_PX 夹掉（Phase 1.5：5→9px 要原样进画面）"
	)
	assert_almost_eq(
		float(_impact().get("hitstop_ms", -1.0)),
		float(raw_impact.get("hitstop_ms", 0.0)),
		0.0001,
		"hitstop 80ms 正好顶到 MAX_HITSTOP_MS，不许被夹小"
	)
	var wild := (
		VfxRecipe
		. normalize(
			{
				"id": ID,
				"layers": [{"kind": "flash", "life_ms": 60}],
				"impact":
				{
					"hitflash_ms": 9999,
					"hitflash_alpha": 3.0,
					"jitter_px": 99.0,
					"jitter_deg": 99.0,
					"jitter_ms": 9999
				},
			}
		)
	)
	var impact: Dictionary = wild.get("impact", {})
	assert_lte(int(impact.get("hitflash_ms", 0)), 200, "越界白闪时长要被夹住")
	assert_lte(float(impact.get("hitflash_alpha", 0.0)), 1.0, "alpha 不能超过 1")
	assert_lte(float(impact.get("jitter_px", 0.0)), VfxRecipe.MAX_JITTER_PX, "越界抖动幅度要被夹住")
	assert_almost_eq(
		float(impact.get("jitter_deg", 0.0)),
		VfxRecipe.MAX_JITTER_DEG,
		0.0001,
		"越界歪斜必须夹到上界，不能原样丢进画面"
	)
	assert_lte(int(impact.get("jitter_ms", 0)), 200, "越界抖动时长要被夹住")


func test_flash_curve_peaks_on_the_recipe_value_and_ends_at_zero() -> void:
	var peak := float(_impact().get("hitflash_alpha", 0.0))
	assert_almost_eq(VfxHitFeedback.flash_alpha(0.0, peak), peak, 0.0001, "impact 那一帧就该是白闪峰值，不许等爬坡")
	var seen := 0.0
	for step in 21:
		seen = maxf(seen, VfxHitFeedback.flash_alpha(float(step) / 20.0, peak))
	assert_almost_eq(seen, peak, 0.01, "峰值必须正好是配方给的 hitflash_alpha")
	assert_almost_eq(VfxHitFeedback.flash_alpha(1.0, peak), 0.0, 0.0001, "白闪结束必须归零")
	assert_almost_eq(VfxHitFeedback.flash_alpha(1.6, peak), 0.0, 0.0001, "超窗也不许残留")


func test_jitter_curve_kicks_on_impact_and_lands_on_exact_zero() -> void:
	var px := float(_impact().get("jitter_px", 0.0))
	assert_gt(VfxHitFeedback.jitter_offset(0.0, px).length(), px * 0.5, "impact 那一帧就要有位移")
	assert_gt(
		VfxHitFeedback.jitter_offset(0.1, px).length(),
		VfxHitFeedback.jitter_offset(0.8, px).length(),
		"抖动幅度必须衰减"
	)
	assert_lte(VfxHitFeedback.jitter_offset(0.0, px).length(), px + 0.0001, "不许超过配方给的幅度")
	assert_eq(VfxHitFeedback.jitter_offset(1.0, px), Vector2.ZERO, "收尾必须是精确零，不许残留")
	assert_eq(VfxHitFeedback.jitter_offset(1.4, px), Vector2.ZERO)


## 歪斜与位移共用同一条衰减包络：impact 帧最歪，越往后越小，收尾精确 0。
func test_jitter_angle_kicks_on_impact_and_lands_on_exact_zero() -> void:
	var deg := float(_impact().get("jitter_deg", 0.0))
	var kick := VfxHitFeedback.jitter_angle(0.0, deg)
	assert_gt(absf(kick), 0.005, "impact 那一帧就要歪出看得见的角度（>0.005 rad）")
	assert_lte(absf(kick), deg_to_rad(deg) + 0.0001, "歪斜不许超过配方给的度数")
	assert_gt(
		absf(VfxHitFeedback.jitter_angle(0.1, deg)),
		absf(VfxHitFeedback.jitter_angle(0.8, deg)),
		"歪斜必须跟着同一包络衰减，不能常量歪着"
	)
	assert_eq(VfxHitFeedback.jitter_angle(1.0, deg), 0.0, "收尾必须是精确零角度，不许残留")
	assert_eq(VfxHitFeedback.jitter_angle(1.4, deg), 0.0)
	assert_eq(VfxHitFeedback.jitter_angle(0.3, 0.0), 0.0, "配方没给度数就一点都不许歪")


func test_impact_lights_the_card_then_cleans_it_up() -> void:
	var panel := _card()
	add_child_autofree(panel)
	panel.position = Vector2(40, 60)
	var effect := _fire_impact(panel)
	var chain := effect.hit_feedback()
	assert_not_null(chain, "配方带 hitflash 时必须拉起受击反馈链")

	var peak := float(_impact().get("hitflash_alpha", 0.0))
	assert_gt(chain.flash_strength(), 0.4, "受击卡在 impact 帧必须变亮")
	assert_almost_eq(chain.flash_strength(), peak, 0.0001, "impact 那一帧就是配方里的 hitflash_alpha")
	assert_eq(chain.active_flash_layers(), 1, "同一张卡只许有一层白闪，不许叠两层")
	var previous := chain.flash_strength()
	for step in 5:
		chain.advance(15.0)
		var now := chain.flash_strength()
		assert_lte(now, previous + 0.0001, "白闪必须只衰减不反弹")
		previous = now

	chain.advance(float(_impact().get("hitflash_ms", 0)) + 8.0)
	assert_almost_eq(chain.flash_strength(), 0.0, 0.0001, "hitflash_ms 之后必须归零")
	assert_eq(chain.active_flash_layers(), 0, "白闪层结束必须收掉，卡片上不许留白光")
	assert_eq(panel.modulate, Color(1, 1, 1, 1), "卡片自身 modulate 必须精确是 (1,1,1,1)")
	assert_eq(panel.self_modulate, Color(1, 1, 1, 1), "卡片自身 self_modulate 也不许被染色")


func test_jitter_shoves_the_card_and_returns_to_the_same_position() -> void:
	var panel := _card()
	add_child_autofree(panel)
	panel.position = Vector2(40, 60)
	var base := panel.position
	var effect := _fire_impact(panel)
	var chain := effect.hit_feedback()

	var moved := 0.0
	for step in 10:
		chain.advance(12.0)
		moved = maxf(moved, panel.position.distance_to(base))
	assert_gt(moved, 1.0, "受击卡必须有看得见的位移")
	assert_lte(moved, float(_impact().get("jitter_px", 0.0)) + 0.01, "位移不许超过配方幅度")

	chain.advance(float(_impact().get("jitter_ms", 0)) + 10.0)
	assert_eq(panel.position, base, "抖动结束卡片位置必须精确回到原值")
	assert_eq(panel.rotation, 0.0, "抖动结束卡片角度必须精确回正")


## 卡片真的「被撞歪」：impact 帧有角度，衰减着摆，收尾精确回正——不是常量歪着。
func test_jitter_tilts_the_card_and_returns_to_exact_upright() -> void:
	var panel := _card()
	add_child_autofree(panel)
	panel.position = Vector2(40, 60)
	var base := panel.position
	var deg := float(_impact().get("jitter_deg", 0.0))
	var effect := _fire_impact(panel)
	var chain := effect.hit_feedback()
	assert_gt(absf(panel.rotation), 0.005, "impact 帧卡片必须歪着（绝对值 > 0.005 rad）")

	var tilted := 0.0
	for step in 8:
		chain.advance(12.0)
		tilted = maxf(tilted, absf(panel.rotation))
	assert_gt(tilted, 0.005, "抖动期间要看得见角度")
	assert_lte(tilted, deg_to_rad(deg) + 0.001, "角度不许超过配方度数")
	assert_lt(absf(panel.rotation), deg_to_rad(deg) + 0.001, "抖到后段必须已经衰减下去")

	chain.advance(float(_impact().get("jitter_ms", 0)) + 10.0)
	assert_eq(panel.rotation, 0.0, "jitter_ms 之后 rotation 必须精确是 0.0")
	assert_eq(panel.position, base, "jitter_ms 之后 position 必须精确回到原值")


func test_float_number_enters_at_the_impact_frame() -> void:
	var panel := _card()
	add_child_autofree(panel)
	panel.position = Vector2(40, 60)
	var flo: Label = panel.find_child("Float", true, false)
	assert_not_null(flo, "卡片上要有伤害数字")
	var base_scale := flo.scale
	var base_modulate := flo.modulate
	var effect := _fire_impact(panel)
	var chain := effect.hit_feedback()

	chain.advance(float(_impact().get("float_delay_ms", 0)) + 20.0)
	assert_gt(flo.scale.x, base_scale.x + 0.05, "impact 之后伤害数字要「入场」放大")
	assert_lt(flo.modulate.a, base_modulate.a, "入场是淡入：起点不许直接满不透明")

	chain.advance(VfxHitFeedback.FLOAT_POP_MS + 20.0)
	assert_eq(flo.scale, base_scale, "数字入场演完必须精确复原缩放")
	assert_eq(flo.modulate, base_modulate, "数字入场演完必须精确复原颜色")


func test_float_delay_is_honoured_not_ignored() -> void:
	var panel := _card()
	add_child_autofree(panel)
	var delayed := {
		"hitflash_ms": 40,
		"hitflash_alpha": 0.6,
		"jitter_px": 0.0,
		"jitter_ms": 0,
		"float_delay_ms": 50,
		"squash": 1.0,
	}
	var chain := VfxHitFeedback.new()
	chain.start(delayed, panel)
	var flo: Label = panel.find_child("Float", true, false)
	var base_scale := flo.scale
	chain.advance(30.0)
	assert_eq(flo.scale, base_scale, "延迟没到，数字不许提前入场")
	chain.advance(40.0)
	assert_gt(flo.scale.x, base_scale.x + 0.05, "延迟到点，数字必须入场")
	chain.release()


func test_freeing_the_effect_midway_restores_everything() -> void:
	var panel := _card()
	add_child_autofree(panel)
	panel.position = Vector2(40, 60)
	var base_pos := panel.position
	var flo: Label = panel.find_child("Float", true, false)
	var base_scale := flo.scale
	var effect := _fire_impact(panel)
	var chain := effect.hit_feedback()
	chain.advance(12.0)
	assert_true(chain.flash_strength() > 0.0, "前置条件：白闪正在进行")
	assert_ne(panel.position, base_pos, "前置条件：抖动正在进行")
	assert_ne(panel.rotation, 0.0, "前置条件：卡片正歪着")

	effect.queue_free()
	await wait_process_frames(2)
	assert_eq(panel.position, base_pos, "中途回收也必须把卡片位置放回去")
	assert_eq(panel.rotation, 0.0, "中途回收也必须把卡片角度精确回正")
	assert_eq(panel.modulate, Color(1, 1, 1, 1), "中途回收也必须把卡片颜色放回去")
	assert_eq(flo.scale, base_scale, "中途回收也必须把伤害数字放回去")
	assert_almost_eq(Engine.time_scale, 1.0, 0.001, "顿帧也不许留在 0.05")


## 旧路径：配方没有 jitter_deg（本轮之前的数据）时行为一个字都不许变，只平移不旋转。
func test_legacy_recipe_without_jitter_deg_only_moves_the_card() -> void:
	var panel := _card()
	add_child_autofree(panel)
	panel.position = Vector2(40, 60)
	var base := panel.position
	var legacy := {
		"hitflash_ms": 60,
		"hitflash_alpha": 0.55,
		"jitter_px": 5.0,
		"jitter_ms": 140,
		"float_delay_ms": 0,
		"squash": 0.94,
	}
	var chain := VfxHitFeedback.new()
	add_child_autofree(chain)
	chain.start(legacy, panel)
	assert_eq(panel.rotation, 0.0, "老配方没有 jitter_deg，impact 帧不许歪")
	var moved := 0.0
	for step in 12:
		chain.advance(12.0)
		assert_eq(panel.rotation, 0.0, "老配方全程都不许歪")
		moved = maxf(moved, panel.position.distance_to(base))
	assert_gt(moved, 1.0, "老配方的位移行为不许退化")
	assert_lte(moved, 5.0 + 0.01, "位移仍不许超过配方幅度")
	chain.advance(20.0)
	assert_eq(panel.position, base, "老配方抖动结束位置精确回原值")
	assert_eq(panel.rotation, 0.0)


func test_recipe_owns_the_hit_channel_so_legacy_flash_yields() -> void:
	## 单一负责人：有 hitflash 的配方接管整条受击反馈，BattleFx 的旧命中闪白不再叠一层。
	assert_eq(VfxLibrary.hit_feedback_owner(), ID, "impact_burst 的配方应接管命中反馈通道")
	assert_true(VfxRecipe.owns_hit_feedback(ID), "配方声明了 hitflash 就是接管")
	assert_false(VfxRecipe.owns_hit_feedback("yawn_puff"), "没配方的特效不接管")
	assert_false(VfxRecipe.owns_hit_feedback("heal_rise"), "治疗没有 hitflash 字段，不接管")
	assert_false(VfxRecipe.owns_hit_feedback(""), "空 id 不接管")

	var fx := BattleFx.new()
	fx.push_hit_flash(KEY, 0.12)
	fx.push_flash(KEY, 0.32, "hit")
	assert_true(fx.hit_flash_left.is_empty(), "旧命中闪白不许和配方白闪叠成双闪")
	assert_true(fx.flash_left.is_empty(), "旧命中卡片染色同样必须让位")
	fx.push_flash(KEY, 0.32, "skill")
	assert_true(fx.flash_left.has(KEY), "技能高亮不是命中通道，必须原样保留")


func test_one_hit_flashes_the_card_exactly_once() -> void:
	var panel := _card()
	add_child_autofree(panel)
	panel.position = Vector2(40, 60)
	## 旧路径与配方同时走一遍：同一次命中只许闪一次。
	var fx := BattleFx.new()
	fx.push_hit_flash(KEY, 0.12)
	fx.push_flash(KEY, 0.32, "hit")
	var effect := _fire_impact(panel)
	var chain := effect.hit_feedback()
	chain.advance(12.0)

	assert_eq(chain.active_flash_layers(), 1, "配方这一侧只许有一层白闪")
	assert_eq(fx.hit_flash_left.size() + fx.flash_left.size(), 0, "旧路径这一侧一层都不许有")
	var flashes := 0
	for layer in effect.layers():
		if layer.visible and layer.kind == VfxLayer.KIND_FLASH:
			flashes += 1
	assert_gte(flashes, 1, "星爆自己的光圈层不算重复——它画在命中点，不染卡片")


func test_flash_layer_hangs_inside_the_sprite_under_the_number() -> void:
	## 白闪层要挂进立绘里（才跟着压扁/抖动/换帧走），并且排在伤害数字下面（数字不被糊掉）。
	var panel := _card()
	add_child_autofree(panel)
	var effect := _fire_impact(panel)
	var chain := effect.hit_feedback()
	chain.advance(5.0)
	var sprite: Control = panel.get_node("VBoxContainer/Sprite")
	var flash: TextureRect = sprite.get_node_or_null("HitFlash")
	assert_not_null(flash, "白闪层必须挂在立绘节点里")
	var flo: Control = sprite.get_node_or_null("Float")
	assert_lt(flash.get_index(), flo.get_index(), "白闪必须压在伤害数字下面，否则数字读不出来")
	var mat := flash.material as CanvasItemMaterial
	assert_not_null(mat, "白闪层要有自己的材质")
	assert_eq(mat.blend_mode, CanvasItemMaterial.BLEND_MODE_ADD, "白闪是加色层，不是盖一层白")
