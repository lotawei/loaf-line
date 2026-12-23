extends GutTest

## 施法前摇 / cast staging 块拆出（`view/battle_playback_cast.gd`，`BattlePlaybackCast`）后的契约：
## 1) `should_stage_cast` 判定：有 skill → 走前摇；battle_end / 纯普攻 → 不进；
## 2) `begin_cast` 起始：pending 状态（events / windup_ms / charge_effects）+ 调度器只排 1 条 cast 任务；
## 3) `advance` 步进与倍速：pending_elapsed_ms 从调度器时间轴读出，到点回 true 并清 pending；
## 4) `flush_cast` / `cancel_cast`：前者立刻落实并清调度器，后者丢 pending + 回收蓄力环 + beat_hold 归零；
## 5) pending_* 查询与调度器计数走 helper，与宿主薄委托同源；
## 6) 源码契约：host ≤400 行、保留薄委托与 CAST_TAG 别名、helper 不反向引用宿主。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const HOST_SCRIPT := "res://view/run_demo_battle_playback.gd"
const HELPER_SCRIPT := "res://view/battle_playback_cast.gd"
const CASTER := Board.Slot.FRONT_LEFT
const CASTER_KEY := "%d:%d" % [Battle.Side.PLAYER, CASTER]
const ENEMY_FRONT := Board.Slot.FRONT_LEFT


func _effects_of_kind(demo: Node, kind: String) -> Array:
	var out: Array = []
	for child in demo._vfx.get_children():
		var effect := child as VfxEffect
		if effect != null and effect.kind == kind and not effect.is_queued_for_deletion():
			out.append(effect)
	return out


func _cleanup(demo: Node) -> void:
	if demo == null or not is_instance_valid(demo):
		return
	demo._playback.cancel_cast()
	demo._vfx.clear_live()
	demo._set_speed(1.0)
	VfxImpact.release()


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


func _cast_wet_towel(demo: Node) -> void:
	var battle: Battle = demo._run.battle()
	var caster: Combatant = battle.get_combatant(Battle.Side.PLAYER, CASTER)
	assert_not_null(caster, "前提：水獭在场")
	battle._skills.perform_as_action(caster)
	demo._playback.drain_events()


func test_should_stage_cast_decides_skill_batch_only() -> void:
	assert_true(
		BattlePlaybackCast.should_stage_cast(
			[{"type": "tick"}, {"type": "skill", "skill_id": "x"}]
		),
		"带 skill 事件的批次走「前摇 → 命中」两段式"
	)
	assert_false(
		BattlePlaybackCast.should_stage_cast([{"type": "basic_attack"}, {"type": "hit"}]),
		"纯普攻/受击批次不进前摇"
	)
	assert_false(
		BattlePlaybackCast.should_stage_cast([{"type": "skill"}, {"type": "battle_end"}]),
		"终局（battle_end）立即结算，不拖拍"
	)
	assert_false(BattlePlaybackCast.should_stage_cast([]), "空批次不进前摇")


func test_begin_cast_sets_pending_state_and_keeps_strike_side() -> void:
	VfxRecipe.clear_cache()
	SkillCastTiming.clear_cache()
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	assert_true(demo._playback.cast_pending(), "技能事件到达后应进入前摇 pending")
	assert_true(BattlePlaybackCast.cast_pending(demo._playback), "helper 查询与宿主薄委托同源")
	assert_eq(demo._playback.pending_windup_ms(), 330, "湿毛巾前摇 = anim strike.from_ms 330")
	assert_eq(
		BattlePlaybackCast.pending_windup_ms(demo._playback), 330, "helper pending_windup_ms 同源"
	)
	assert_eq(demo._playback.scheduler_pending_count(), 1, "前摇只在 GameScheduler 上排一条 cast 任务")
	assert_eq(BattlePlaybackCast.scheduler_pending_count(demo._playback), 1, "helper 计数同源")
	var pending: Dictionary = demo._playback._pending
	var pending_events: Array = pending.get("events", [])
	assert_gte(pending_events.size(), 2, "pending 保存整批事件（含 tick 与 skill）")
	assert_true(
		(
			str((pending_events[1] as Dictionary).get("type", "")) == "skill"
			or str((pending_events[0] as Dictionary).get("type", "")) == "skill"
		),
		"待落地批次里有 skill 事件"
	)
	assert_eq(float(pending.get("windup_ms", 0.0)), 330.0, "pending.windup_ms = 前摇毫秒")
	var charges: Array = pending.get("charge_effects", [])
	assert_eq(charges.size(), 1, "出手者脚下蓄力环进 charge_effects")
	assert_almost_eq(demo._playback.beat_hold_sec(), 1.13, 0.001, "节拍门控 = 前摇 330 + 主特效 800")
	assert_eq(
		BattlePlaybackCast.beat_hold_sec(demo._playback),
		demo._playback.beat_hold_sec(),
		"helper beat_hold_sec 同源"
	)
	assert_true(demo._fx.flash_left.has(CASTER_KEY), "前摇起点立刻打上技能横幅高亮")
	assert_eq(_effects_of_kind(demo, "skill_wet_towel").size(), 0, "主特效留到 strike，前摇期不播")
	_cleanup(demo)


func test_advance_steps_elapsed_and_scales_with_speed() -> void:
	VfxRecipe.clear_cache()
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	assert_false(demo._playback.advance(0.1, 2.0), "×2 下 100ms 实耗 = 200ms 演出时间，未到 330ms")
	assert_eq(demo._playback.pending_elapsed_ms(), 200.0, "已过时间从调度器时间轴读出并含倍速")
	assert_eq(
		BattlePlaybackCast.pending_elapsed_ms(demo._playback), 200.0, "helper pending_elapsed_ms 同源"
	)
	assert_eq(demo._playback.scheduler_pending_count(), 1, "未到点任务仍挂着")
	var fired: bool = demo._playback.advance(0.065, 2.0)
	assert_true(fired, "再 65ms 实耗 = 130ms，累计 330ms 到 strike")
	assert_false(demo._playback.cast_pending(), "strike 后 pending 清空")
	assert_eq(demo._playback.pending_elapsed_ms(), 0.0, "空 pending 时 elapsed 归零")
	assert_eq(demo._playback.scheduler_pending_count(), 0, "到点任务从调度器移除")
	assert_eq(_effects_of_kind(demo, "skill_wet_towel").size(), 1, "strike 时才起播主特效")
	assert_false(demo._playback.advance(1.0, 1.0), "空 pending 再推不再触发")
	_cleanup(demo)


func test_flush_cast_presents_pending_and_clears_scheduler() -> void:
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	demo._playback.advance(0.1, 1.0)
	assert_eq(demo._playback.scheduler_pending_count(), 1, "前提：cast 任务还在排")
	demo._playback.flush_cast()
	assert_false(demo._playback.cast_pending(), "flush 立刻落实，pending 清空")
	assert_true(demo._playback._pending.is_empty(), "内部 _pending 归空字典")
	assert_eq(demo._playback.scheduler_pending_count(), 0, "flush 必须清掉旧排程")
	assert_eq(_effects_of_kind(demo, "skill_wet_towel").size(), 1, "flush 把 strike 侧主特效落实")
	demo._playback.flush_cast()
	assert_eq(_effects_of_kind(demo, "skill_wet_towel").size(), 1, "空 pending 再 flush 不重播")
	_cleanup(demo)


func test_cancel_cast_drops_pending_and_frees_charge_effects() -> void:
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	assert_true(demo._playback.cast_pending(), "前提：正在前摇")
	var charges: Array = demo._playback._pending.get("charge_effects", [])
	assert_eq(charges.size(), 1, "前提：蓄力环已生成")
	assert_gte(demo._vfx.get_child_count(), 1, "前提：蓄力环在特效层树里")
	demo._playback.cancel_cast()
	assert_false(demo._playback.cast_pending(), "cancel 后 pending 必须清空")
	assert_eq(demo._playback.scheduler_pending_count(), 0, "cancel 必须取消调度器任务")
	assert_eq(demo._vfx.get_child_count(), 0, "蓄力环节点一起回收，不留孤儿")
	assert_eq(demo._playback.beat_hold_sec(), 0.0, "节拍门控时长归零")
	assert_false(demo._playback.advance(1.0, 1.0), "cancel 后推时间不再触发 strike")
	assert_eq(_effects_of_kind(demo, "skill_wet_towel").size(), 0, "cancel 后主特效不会再冒出来")
	demo._playback.cancel_cast()
	assert_eq(demo._playback.beat_hold_sec(), 0.0, "空 pending 再 cancel 安全且仍归零")
	_cleanup(demo)


func _has_method(script_path: String, method_name: String) -> bool:
	var script: Script = load(script_path)
	if script == null:
		return false
	for info in script.get_script_method_list():
		if str(info.get("name", "")) == method_name:
			return true
	return false


func test_thin_delegates_and_source_contract() -> void:
	for method_name in [
		"should_stage_cast",
		"begin_cast",
		"present_cast_start",
		"play_cast_charge",
		"recipe_for_skill",
		"advance",
		"fire_pending",
		"flush_cast",
		"cancel_cast",
		"cast_pending",
		"pending_windup_ms",
		"pending_elapsed_ms",
		"scheduler_pending_count",
		"beat_hold_sec",
		"beat_ready",
		"present_batch",
		"play_vfx_tells",
	]:
		assert_true(
			_has_method(HELPER_SCRIPT, method_name), "BattlePlaybackCast.%s 迁出实现" % method_name
		)
	assert_eq(RunDemoBattlePlayback.CAST_TAG, BattlePlaybackCast.CAST_TAG, "CAST_TAG 常量别名同源")
	assert_eq(RunDemoBattlePlayback.CAST_TAG, "cast", "前摇排程标签仍是 cast")
	var src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(HOST_SCRIPT))
	assert_ne(src, "", "读到 view/run_demo_battle_playback.gd 源码")
	var lines := src.split("\n").size()
	assert_true(lines <= 400, "run_demo_battle_playback.gd 应 ≤400 行（现 %d）" % lines)
	for delegate in [
		"BattlePlaybackCast.advance(self, delta_sec, speed)",
		"BattlePlaybackCast.flush_cast(self)",
		"BattlePlaybackCast.cancel_cast(self)",
		"BattlePlaybackCast.cast_pending(self)",
		"BattlePlaybackCast.pending_windup_ms(self)",
		"BattlePlaybackCast.pending_elapsed_ms(self)",
		"BattlePlaybackCast.scheduler_pending_count(self)",
		"BattlePlaybackCast.beat_hold_sec(self)",
		"BattlePlaybackCast.beat_ready(self, beat_timer, base_interval)",
		"BattlePlaybackCast.fire_pending(self)",
		"BattlePlaybackCast.should_stage_cast(batch)",
		"BattlePlaybackCast.begin_cast(self, batch)",
		"BattlePlaybackCast.present_batch(self, batch, silent, false)",
	]:
		assert_true(src.contains(delegate), "run_demo_battle_playback.gd 薄委托：%s" % delegate)
	for gone in [
		"var windup_ms := 0",
		"var charges: Array = []",
		"_scheduler.schedule(hold_ms / 1000.0",
		"var caster_stars: Dictionary = {}",
		"var from_panel :=",
		"func _should_stage_cast",
		"func _begin_cast",
		"func _recipe_for_skill",
		"func _present_batch",
		"func _play_vfx_tells",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 run_demo_battle_playback.gd：%s" % gone)
	var helper_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(HELPER_SCRIPT))
	assert_ne(helper_src, "", "读到 view/battle_playback_cast.gd 源码")
	assert_false(helper_src.contains("RunDemoBattlePlayback"), "helper 不反向引用宿主 class_name")
	assert_false(helper_src.contains(": RunDemoBattlePlayback"), "helper 不写 host 类型")
	assert_true(helper_src.contains("const CAST_TAG"), "helper 定义 CAST_TAG 真值")
	assert_true(helper_src.contains("GameScheduler"), "前摇时间轴仍走 GameScheduler 注释契约")
