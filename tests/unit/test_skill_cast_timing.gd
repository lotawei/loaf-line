extends GutTest

## 技能施法 Phase 2：前摇 → 命中 → 余韵的时序契约。
## 1) 24 只技能都能解析 windup（配方 cast_windup_ms > anim phases.strike.from_ms > 默认 320），
##    且 0 < windup <= 450；
## 2) 前摇期只出横幅 / rig skill / 蓄力环：主 VFX、前探、血条、飘字、3★ tell 都留到 strike；
## 3) 延迟期间 cancel / 切相位不留 pending、不留孤儿节点；暂停冻结前摇、倍速加速前摇；
## 4) 技能拍节拍门控 = 前摇 + 主特效，封顶 1.4s；非技能拍仍是基础拍长；
## 5) 24 份技能配方都有余韵层（anchor=hit，结束时间晚于主击层，总长 <= 1200ms）。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const ROSTER_PATH := "res://data/roster/pool_24.json"
const CHARGE_FAMILIES := ["fire", "ice", "water", "smoke", "mist", "poison", "stun", "mixed"]
const CASTER := Board.Slot.FRONT_LEFT
const CASTER_KEY := "%d:%d" % [Battle.Side.PLAYER, CASTER]
const ENEMY_FRONT := Board.Slot.FRONT_LEFT
const ENEMY_KEY := "%d:%d" % [Battle.Side.ENEMY, ENEMY_FRONT]
const MIN_RESIDUE_TAIL_MS := 80
const MIN_RESIDUE_LIFE_MS := 300
## 前摇可读窗口：太短读不出蓄力，太长吞拍（数据侧 3 只非 strike 分段用配方覆盖到 300）
const MIN_WINDUP_MS := 300


func _roster_ids() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROSTER_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	return (parsed as Dictionary).get("units", [])


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _entries() -> Array:
	var out: Array = []
	var catalog := _catalog()
	for raw_id in _roster_ids():
		var unit: Dictionary = catalog.get_unit(str(raw_id))
		var skill_id := str(unit.get("skill_id", ""))
		var skill: Dictionary = catalog.get_skill(skill_id)
		var vfx_id := str(skill.get("vfx", ""))
		(
			out
			. append(
				{
					"unit_id": str(raw_id),
					"skill_id": skill_id,
					"vfx_id": vfx_id,
					"raw": _raw_recipe(vfx_id),
					"recipe": VfxRecipe.load_recipe(vfx_id),
				}
			)
		)
	return out


func _raw_recipe(vfx_id: String) -> Dictionary:
	var path := "res://data/vfx/%s.json" % vfx_id
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _effects_of_kind(demo: Node, kind: String) -> Array:
	var out: Array = []
	for child in demo._vfx.get_children():
		var effect := child as VfxEffect
		if effect != null and effect.kind == kind and not effect.is_queued_for_deletion():
			out.append(effect)
	return out


func _effects_with_prefix(demo: Node, prefix: String) -> Array:
	var out: Array = []
	for child in demo._vfx.get_children():
		var effect := child as VfxEffect
		if (
			effect != null
			and effect.kind.begins_with(prefix)
			and not effect.is_queued_for_deletion()
		):
			out.append(effect)
	return out


func _hp_label(demo: Node, side: int, slot: int) -> String:
	var slots: Dictionary = demo._enemy_slots if side == Battle.Side.ENEMY else demo._player_slots
	var panel: PanelContainer = slots.get(slot, null)
	if panel == null:
		return ""
	var hp_l: Label = panel.get_node_or_null("VBoxContainer/Hp")
	return hp_l.text if hp_l != null else ""


func _cleanup(demo: Node) -> void:
	if demo == null or not is_instance_valid(demo):
		return
	demo._playback.cancel_cast()
	demo._vfx.clear_live()
	demo._set_speed(1.0)
	VfxImpact.release()


## 开一场真实战斗：我方 otter_towel / snore_cotton / whale_float 放在前排，敌方换成撑得住的蜗牛。
func _stage_battle(unit_id: String, star: int = 1) -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	run.debug("add_bench", {"unit_id": unit_id, "star": star, "skip_merge": true})
	assert_true(run.place_from_bench(0, CASTER), "能把我方棋子放到前排")
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	await get_tree().process_frame
	await get_tree().process_frame
	demo._playing = false
	demo.set_process(false)
	demo._playback.cancel_cast()
	var battle: Battle = run.battle()
	assert_not_null(battle, "应进入战斗")
	var def: Dictionary = demo._catalog.get_unit("snail_wait")
	var skill: Dictionary = demo._catalog.get_skill(str(def.get("skill_id", "")))
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		battle.place_with_skill(Battle.Side.ENEMY, int(slot), "snail_wait", -1, skill)
		var enemy: Combatant = battle.get_combatant(Battle.Side.ENEMY, int(slot))
		if enemy != null:
			enemy.max_hp = 99
			enemy.hp = 99
	demo._playback.refresh_cards()
	await get_tree().process_frame
	await get_tree().process_frame
	demo._event_cursor = battle.events().size()
	return demo


## 让水獭真的放一次湿毛巾（as_action），把这一拍事件交给播放层。
func _cast_wet_towel(demo: Node) -> void:
	var battle: Battle = demo._run.battle()
	var caster: Combatant = battle.get_combatant(Battle.Side.PLAYER, CASTER)
	assert_not_null(caster, "前提：水獭在场")
	battle._skills.perform_as_action(caster)
	demo._playback.drain_events()


# —— 1) 前摇时长解析 ——————————————————————————————————————————————


func test_windup_resolves_for_all_24_and_stays_in_range() -> void:
	VfxRecipe.clear_cache()
	SkillCastTiming.clear_cache()
	var entries := _entries()
	assert_eq(entries.size(), 24, "池内 24 只都要被读到")
	for entry in entries:
		var skill_id := str(entry["skill_id"])
		var recipe: Dictionary = entry["recipe"]
		assert_false(recipe.is_empty(), "%s 配方应能加载" % skill_id)
		var windup := SkillCastTiming.windup_ms(skill_id, recipe)
		assert_gte(windup, MIN_WINDUP_MS, "%s 前摇低于 300ms 读不出蓄力" % skill_id)
		assert_lte(windup, SkillCastTiming.MAX_WINDUP_MS, "%s 前摇超过 450ms" % skill_id)
		## 与数据对照：配方覆盖优先，否则 anim strike.from_ms，否则默认 320。
		var override := int((entry["raw"] as Dictionary).get("cast_windup_ms", 0))
		var anim_ms := SkillCastTiming.anim_strike_ms(skill_id)
		if override > 0:
			assert_eq(windup, mini(override, SkillCastTiming.MAX_WINDUP_MS), "%s 用配方覆盖" % skill_id)
		elif anim_ms > 0:
			assert_eq(windup, anim_ms, "%s 应取 anim phases.strike.from_ms" % skill_id)
		else:
			assert_eq(windup, SkillCastTiming.DEFAULT_WINDUP_MS, "%s 无 strike 段应回落 320" % skill_id)


func test_windup_priority_recipe_over_anim_over_default() -> void:
	SkillCastTiming.clear_cache()
	## wet_towel 的 anim strike.from_ms = 330
	assert_eq(SkillCastTiming.anim_strike_ms("wet_towel"), 330)
	assert_eq(SkillCastTiming.windup_ms("wet_towel", {}), 330, "没有配方覆盖时取 anim")
	assert_eq(SkillCastTiming.windup_ms("wet_towel", {"cast_windup_ms": 111}), 111, "配方覆盖压过 anim")
	assert_eq(SkillCastTiming.windup_ms("wet_towel", {"cast_windup_ms": 0}), 330, "<=0 的覆盖当没写")
	assert_eq(
		SkillCastTiming.windup_ms("wet_towel", {"cast_windup_ms": 9999}),
		SkillCastTiming.MAX_WINDUP_MS,
		"越界覆盖夹到 450"
	)
	assert_eq(
		SkillCastTiming.windup_ms("no_such_skill_xyz", {}),
		SkillCastTiming.DEFAULT_WINDUP_MS,
		"没有 anim / 配方时回落默认 320"
	)
	## 三只 phases 名字不是 strike 的技能用配方显式对齐自己的分段
	for pair in [
		["tail_guard", 300],
		["yawn", 340],
		["lay_flat", 420],
		["head_in_sand", 300],
		["still_counter", 300]
	]:
		var recipe := VfxRecipe.load_recipe("skill_%s" % str(pair[0]))
		assert_eq(
			SkillCastTiming.windup_ms(str(pair[0]), recipe),
			int(pair[1]),
			"%s 用 recipe.cast_windup_ms" % str(pair[0])
		)
		assert_eq(
			int(recipe.get("cast_windup_ms", 0)), int(pair[1]), "normalize 必须保留 cast_windup_ms"
		)


func test_beat_hold_formula_matches_windup_plus_main_and_caps() -> void:
	assert_almost_eq(SkillCastTiming.beat_hold_sec(330, 800), 1.13, 0.0001, "前摇 + 主特效")
	assert_almost_eq(
		SkillCastTiming.beat_hold_sec(450, 1100),
		SkillCastTiming.MAX_BEAT_HOLD_SEC,
		0.0001,
		"再长也封顶 1.4s"
	)
	assert_almost_eq(SkillCastTiming.beat_hold_sec(220, 400), 0.62, 0.0001)


# —— 2) 蓄力环配方 ————————————————————————————————————————————————


func test_charge_windup_recipes_exist_for_every_family_and_are_light() -> void:
	VfxRecipe.clear_cache()
	for family in CHARGE_FAMILIES:
		var vfx_id := SkillCastTiming.charge_vfx_id(family)
		assert_true(VfxRecipe.has_recipe(vfx_id), "%s 缺蓄力环配方 %s" % [family, vfx_id])
		var recipe := VfxRecipe.load_recipe(vfx_id)
		assert_false(recipe.is_empty(), "%s 配方应能加载" % vfx_id)
		assert_eq(str(recipe.get("family", "")), family, "%s family 字段要对上" % vfx_id)
		assert_lte(VfxRecipe.total_ms(recipe), 450, "%s 蓄力环不该拖过前摇上限" % vfx_id)
		assert_gte((recipe.get("layers", []) as Array).size(), 3, "%s 至少三层" % vfx_id)
		for entry in recipe.get("layers", []):
			var layer: Dictionary = entry
			assert_eq(str(layer.get("anchor", "")), "start", "%s 蓄力环只能挂在出手者脚下" % vfx_id)
			assert_true(VfxRecipe.KINDS.has(str(layer.get("kind", ""))), "%s 用了未注册 kind" % vfx_id)
			assert_lte(
				float(layer.get("alpha_from", 1.0)),
				VfxRecipe.MAX_PEAK_ALPHA + 0.0001,
				"%s 蓄力环不许糊白" % vfx_id
			)
		## 不需要进 VfxLibrary.IDS 也能直接播（数据配方 id）。
		var effect := VfxLibrary.make(vfx_id, Vector2(100, 120), Vector2(100, 120))
		assert_eq(effect.kind, vfx_id, "%s 应作为配方特效构造" % vfx_id)
		assert_gte(effect.layers().size(), 3, "%s 应生成层节点" % vfx_id)
		effect.free()


# —— 3) 余韵层审计 ————————————————————————————————————————————————


func test_every_skill_recipe_has_residue_layer_beyond_main_hit() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		var recipe: Dictionary = entry["recipe"]
		var residue := VfxRecipe.residue_layers(recipe)
		assert_gte(residue.size(), 1, "%s 至少要有一层余韵" % vfx_id)
		for raw in residue:
			var layer: Dictionary = raw
			var label := "%s 的余韵 %s 层" % [vfx_id, str(layer.get("kind", "?"))]
			assert_eq(str(layer.get("anchor", "")), "hit", "%s 要留在命中点 / 地面" % label)
			assert_gte(int(layer.get("life_ms", 0)), MIN_RESIDUE_LIFE_MS, "%s 寿命太短读不出余韵" % label)
			assert_lte(
				int(layer.get("life_ms", 0)), VfxRecipe.LAYER_LIFE_MAX_MS, "%s 超过单层寿命上限" % label
			)
			assert_lte(VfxRecipe.end_ms(layer), int(recipe.get("total_ms", 0)), "%s 超出总时长" % label)
		var main_end := VfxRecipe.main_end_ms(recipe)
		var residue_end := VfxRecipe.residue_end_ms(recipe)
		if main_end > 0:
			assert_gt(residue_end, main_end, "%s 余韵必须活过主击层" % vfx_id)
			assert_gte(
				VfxRecipe.residue_tail_ms(recipe),
				MIN_RESIDUE_TAIL_MS,
				"%s 余韵在主击层之后至少还留 %dms" % [vfx_id, MIN_RESIDUE_TAIL_MS]
			)
		assert_lte(
			int(recipe.get("total_ms", 0)), VfxRecipe.MAX_TOTAL_MS, "%s 总时长不许超过 1200ms" % vfx_id
		)


# —— 4) 播放层：前摇 → strike ————————————————————————————————————


func test_cast_starts_immediately_and_delays_hit_until_strike() -> void:
	VfxRecipe.clear_cache()
	SkillCastTiming.clear_cache()
	var demo := await _stage_battle("otter_towel")
	var hp_before := _hp_label(demo, Battle.Side.ENEMY, ENEMY_FRONT)
	_cast_wet_towel(demo)
	## —— 前摇起点：横幅高亮 / rig skill / 蓄力环立刻有；主特效 / 前探 / 血条 / 飘字都还没有
	assert_true(demo._playback.cast_pending(), "技能事件到达后应进入前摇 pending")
	assert_eq(demo._playback.pending_windup_ms(), 330, "湿毛巾前摇 = anim strike.from_ms 330")
	assert_eq(_effects_of_kind(demo, "skill_wet_towel").size(), 0, "主特效不许提前播")
	assert_eq(_effects_with_prefix(demo, SkillCastTiming.CHARGE_PREFIX).size(), 1, "出手者脚下应有一个蓄力环")
	assert_true(demo._fx.flash_left.has(CASTER_KEY), "技能横幅高亮立刻打上")
	assert_true(demo._lunge._tweens.is_empty(), "前探要等 strike")
	assert_eq(_hp_label(demo, Battle.Side.ENEMY, ENEMY_FRONT), hp_before, "前摇期血条不许先掉")
	assert_true(demo._float_text.is_empty(), "前摇期飘字不许先出")
	var sprite: TextureRect = demo._player_slots[CASTER].get_node("VBoxContainer/Sprite")
	var rig := UnitRig.of(sprite)
	assert_not_null(rig, "出水獭应有分件 rig")
	if rig != null:
		assert_eq(rig.state(), UnitRig.STATE_SKILL, "前摇起点立刻起播 rig skill 姿态")
	## —— 前摇中段：仍不提前
	assert_false(demo._playback.advance(0.2, 1.0), "200ms 还没到 strike")
	assert_true(demo._playback.cast_pending(), "仍在等前摇")
	assert_eq(demo._playback.pending_elapsed_ms(), 200.0, "按步进毫秒累计")
	assert_eq(_effects_of_kind(demo, "skill_wet_towel").size(), 0, "200ms 仍不许出主特效")
	assert_true(demo._lunge._tweens.is_empty(), "200ms 仍不许前探")
	assert_eq(_hp_label(demo, Battle.Side.ENEMY, ENEMY_FRONT), hp_before, "200ms 血条仍不许掉")
	## —— strike：主特效 / 前探 / 血条 / 飘字一起到位
	var fired: bool = demo._playback.advance(0.14, 1.0)
	assert_true(fired, "累计 340ms 到 strike")
	assert_false(demo._playback.cast_pending(), "strike 后 pending 清空")
	assert_eq(_effects_of_kind(demo, "skill_wet_towel").size(), 1, "strike 时才起播主特效")
	assert_true(demo._lunge._tweens.has(CASTER_KEY), "strike 时才开始技能前探")
	assert_ne(_hp_label(demo, Battle.Side.ENEMY, ENEMY_FRONT), hp_before, "strike 时血条才掉")
	assert_false(demo._float_text.is_empty(), "strike 时飘字才出")
	var main_effect: VfxEffect = _effects_of_kind(demo, "skill_wet_towel")[0]
	assert_lt(main_effect._age, 0.1, "主特效从 0 时间轴起播")
	_cleanup(demo)


func test_cancel_during_windup_leaves_no_pending_or_orphan() -> void:
	var demo := await _stage_battle("otter_towel")
	var hp_before := _hp_label(demo, Battle.Side.ENEMY, ENEMY_FRONT)
	_cast_wet_towel(demo)
	assert_true(demo._playback.cast_pending(), "前提：正在前摇")
	assert_gte(demo._vfx.get_child_count(), 1, "前提：蓄力环节点已生成")
	demo._playback.cancel_cast()
	assert_false(demo._playback.cast_pending(), "cancel 后 pending 必须清空")
	assert_eq(demo._vfx.get_child_count(), 0, "蓄力环节点必须一起回收，不留孤儿")
	assert_false(demo._playback.advance(1.0, 1.0), "cancel 后推时间不再触发 strike")
	assert_eq(_effects_of_kind(demo, "skill_wet_towel").size(), 0, "cancel 后主特效不会再冒出来")
	assert_eq(_hp_label(demo, Battle.Side.ENEMY, ENEMY_FRONT), hp_before, "cancel 后血条保持前摇前")
	assert_true(demo._float_text.is_empty(), "cancel 后飘字不残留")
	_cleanup(demo)


func test_phase_switch_during_windup_drops_pending_and_clears_vfx() -> void:
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	assert_true(demo._playback.cast_pending(), "前提：正在前摇")
	demo._run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	assert_false(demo._playback.cast_pending(), "切相位必须作废未到点的前摇")
	assert_eq(demo._vfx.get_child_count(), 0, "切相位后特效层必须清空")
	assert_eq(demo._playback.beat_hold_sec(), 0.0, "节拍门控时长也要归零")
	assert_false(demo._playback.advance(1.0, 1.0), "切相位后推时间不会再触发 strike")
	assert_eq(_effects_of_kind(demo, "skill_wet_towel").size(), 0, "没有跨相位残留主特效")
	_cleanup(demo)


func test_pause_freezes_windup_and_speed_scales_it() -> void:
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	demo._beat_timer = 0.0
	demo._playing = true
	demo._paused = true
	demo._process(0.5)
	assert_true(demo._playback.cast_pending(), "暂停时前摇保持")
	assert_eq(demo._playback.pending_elapsed_ms(), 0.0, "暂停冻结前摇计时")
	assert_eq(demo._beat_timer, 0.0, "暂停不推进拍计时")
	demo._paused = false
	demo._process(0.2)
	assert_eq(demo._playback.pending_elapsed_ms(), 200.0, "恢复后按 ×1 推进 200ms")
	assert_almost_eq(demo._beat_timer, 0.2, 0.0001)
	demo._set_speed(2.0)
	demo._process(0.1)
	assert_false(demo._playback.cast_pending(), "×2 时 100ms 实耗 = 200ms 演出时间，到 strike")
	assert_eq(_effects_of_kind(demo, "skill_wet_towel").size(), 1, "×2 也按同一时刻起播主特效")
	assert_false(
		demo._playback.beat_ready(demo._beat_timer, demo.BEAT_INTERVAL_SEC), "strike 到了也要等完技能拍门控"
	)
	_cleanup(demo)


func test_beat_gate_extends_for_skill_cast_only() -> void:
	VfxRecipe.clear_cache()
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	var hold: float = demo._playback.beat_hold_sec()
	assert_almost_eq(hold, (330.0 + 800.0) / 1000.0, 0.001, "门控 = 前摇 330 + 主特效 800 = 1.13s")
	assert_lte(hold, SkillCastTiming.MAX_BEAT_HOLD_SEC, "门控不超过 1.4s")
	assert_false(demo._playback.beat_ready(0.9, 0.9), "前摇未到点不许换下一拍")
	assert_false(demo._playback.beat_ready(1.4, 0.9), "pending 时拍计时再久也先等 strike")
	demo._playback.advance(0.33, 1.0)
	assert_false(demo._playback.cast_pending(), "前提：已到 strike")
	assert_false(demo._playback.beat_ready(0.9, 0.9), "技能拍 0.9s 还没到 1.13s 门控")
	assert_true(demo._playback.beat_ready(1.13, 0.9), "到门控时长才放下一拍")
	assert_true(demo._playback.beat_ready(1.2, 0.9))
	## 非技能拍：没有 hold，按基础拍长
	demo._playback.drain_events()
	assert_eq(demo._playback.beat_hold_sec(), 0.0, "新一拍没有技能就回到基础拍长")
	assert_true(demo._playback.beat_ready(0.9, 0.9), "基础 0.9s 即放行")
	_cleanup(demo)


func test_star3_tell_vfx_waits_for_strike() -> void:
	var demo := await _stage_battle("otter_towel", 3)
	_cast_wet_towel(demo)
	assert_true(demo._playback.cast_pending(), "3★ 湿毛巾同样先前摇")
	assert_eq(_effects_of_kind(demo, "dual_slash").size(), 0, "3★ 二段弧 tell 不许提前播")
	assert_true(demo._bubble_text.is_empty(), "技能气泡跟 strike 一起出")
	demo._playback.advance(0.33, 1.0)
	assert_false(demo._playback.cast_pending(), "到 strike")
	assert_eq(_effects_of_kind(demo, "dual_slash").size(), 1, "strike 时才补 3★ tell 二段弧")
	assert_true(demo._bubble_text.has(CASTER_KEY), "strike 时技能气泡落位")
	_cleanup(demo)
