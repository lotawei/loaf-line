extends GutTest

## 生产时序接入 GameScheduler：战斗播放层的施法前摇（windup → strike）不再手写
## `elapsed_ms += dt`，改由 `GameScheduler` 排程；行为契约不变（暂停冻结 / 倍速缩放 /
## 步进到点 strike / cancel/flush 清任务），并且测试可以直接读调度器任务数验证。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const CASTER := Board.Slot.FRONT_LEFT


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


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


func _cleanup(demo: Node) -> void:
	if demo == null or not is_instance_valid(demo):
		return
	demo._playback.cancel_cast()
	demo._vfx.clear_live()
	demo._set_speed(1.0)
	VfxImpact.release()


func test_windup_is_scheduled_on_game_scheduler_and_fires_at_due() -> void:
	VfxRecipe.clear_cache()
	SkillCastTiming.clear_cache()
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	assert_true(demo._playback.cast_pending(), "前提：进入前摇")
	assert_eq(demo._playback.scheduler_pending_count(), 1, "前摇必须在 GameScheduler 上排一条任务")
	assert_false(demo._playback.advance(0.2, 1.0), "200ms 还没到 330ms")
	assert_eq(demo._playback.scheduler_pending_count(), 1, "未到点任务仍在")
	assert_eq(demo._playback.pending_elapsed_ms(), 200.0, "已过时间从调度器时间轴读出")
	assert_false(demo._playback.advance(0.129, 1.0), "329ms 仍差 1ms")
	assert_eq(demo._playback.pending_elapsed_ms(), 329.0, "329ms 精确回读")
	assert_true(demo._playback.advance(0.001, 1.0), "330ms 整到 strike")
	assert_false(demo._playback.cast_pending(), "strike 后 pending 清空")
	assert_eq(demo._playback.scheduler_pending_count(), 0, "到点任务从调度器移除")
	assert_false(demo._playback.advance(1.0, 1.0), "空 pending 再推不再触发")
	_cleanup(demo)


func test_scheduler_speed_scales_windup() -> void:
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	assert_false(demo._playback.advance(0.1, 2.0), "×2 下 100ms 实耗 = 200ms 演出时间")
	assert_eq(demo._playback.pending_elapsed_ms(), 200.0, "倍速由调度器统一缩放")
	assert_true(demo._playback.advance(0.065, 2.0), "再 65ms 实耗 = 130ms，累计 330ms 到点")
	assert_false(demo._playback.cast_pending(), "到 strike")
	_cleanup(demo)


func test_paused_process_does_not_advance_scheduler() -> void:
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	demo._playing = true
	demo._paused = true
	demo._process(0.5)
	assert_eq(demo._playback.pending_elapsed_ms(), 0.0, "暂停时调度器时间不前进")
	assert_eq(demo._playback.scheduler_pending_count(), 1, "暂停时任务仍挂着")
	demo._paused = false
	demo._process(0.2)
	assert_eq(demo._playback.pending_elapsed_ms(), 200.0, "恢复后继续从 0 走")
	_cleanup(demo)


func test_cancel_clears_scheduler_task() -> void:
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	demo._playback.advance(0.1, 1.0)
	assert_eq(demo._playback.scheduler_pending_count(), 1, "前提：任务在排")
	demo._playback.cancel_cast()
	assert_eq(demo._playback.scheduler_pending_count(), 0, "cancel 必须取消调度器任务")
	assert_false(demo._playback.advance(1.0, 1.0), "cancel 后推时间不再触发")
	_cleanup(demo)


func test_flush_then_new_cast_does_not_inherit_stale_task() -> void:
	var demo := await _stage_battle("otter_towel")
	_cast_wet_towel(demo)
	demo._playback.advance(0.1, 1.0)
	demo._playback.flush_cast()
	assert_false(demo._playback.cast_pending(), "flush 立刻落实")
	assert_eq(demo._playback.scheduler_pending_count(), 0, "flush 必须清掉旧排程")
	_cast_wet_towel(demo)
	assert_eq(demo._playback.scheduler_pending_count(), 1, "新前摇只排一条")
	assert_false(demo._playback.advance(0.2, 1.0), "旧任务残留不许提前打掉新前摇")
	assert_true(demo._playback.cast_pending(), "200ms 后新前摇仍在")
	assert_true(demo._playback.advance(0.13, 1.0), "330ms 到新 strike")
	_cleanup(demo)
