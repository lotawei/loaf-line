extends GutTest

## 底座组件（core/）：GameAssets / RngStreams / GameScheduler / GameEvents / StageService，
## 以及迁移后的 StageCatalog / VfxRecipe / UnitArtFlat / GameRouter / RunLoop 默认关卡行为。

const STAGE_INDEX := "res://data/stages/runs/index.json"
const STAGE_ONE := "res://data/stages/runs/stage_1.json"
const CORGI_TEX := "res://art/units_flat/units/corgi_wiggle.png"
const APP_SCENE := "res://view/app_shell.tscn"
const BGM_AUDIO := "res://art/audio/bgm_nap_meadow.ogg"
const TMP_BAD_JSON := "user://game_assets_test_bad.json"
const TMP_NON_DICT_JSON := "user://game_assets_test_nondict.json"
const TMP_OK_JSON := "user://game_assets_test_ok.json"
const TMP_MISSING_JSON := "user://game_assets_test_missing_never.json"
const TMP_MISSING_TEX := "user://game_assets_test_missing_never.png"
const TMP_PATHS := [TMP_BAD_JSON, TMP_NON_DICT_JSON, TMP_OK_JSON, TMP_MISSING_JSON]

var _original_loader: Callable = Callable()


func before_all() -> void:
	## 触发 StageCatalog 加载，让它的 _static_init 注册 StageService 后端。
	StageCatalog.new().load_stage_index()
	_original_loader = StageService._loader


func before_each() -> void:
	GameAssets.clear_cache()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StageService.configure_loader(_original_loader)
	StageService.reset_for_tests()
	_remove_tmp_files()


func after_each() -> void:
	StageService.configure_loader(_original_loader)
	StageService.reset_for_tests()
	GameRouter.reset_for_tests()
	GameEvents.clear()
	GameAssets.clear_cache()
	_remove_tmp_files()


func _remove_tmp_files() -> void:
	for path in TMP_PATHS:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(abs_path)


func _write_tmp(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file, "临时文件应可写：%s" % path)
	file.store_string(text)
	file.close()


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


# ---------------- GameAssets ----------------


func test_assets_json_normalizes_relative_and_res_paths() -> void:
	assert_eq(GameAssets.normalize_path("data/stages/runs/index.json"), STAGE_INDEX)
	assert_eq(GameAssets.normalize_path("res://data/stages/runs/index.json"), STAGE_INDEX)
	assert_eq(GameAssets.normalize_path("  data/a.json  "), "res://data/a.json")
	assert_eq(GameAssets.normalize_path(""), "")
	var parsed := GameAssets.json("data/stages/runs/index.json")
	assert_eq(parsed, {"schema_version": 1.0, "stages": ["stage_1", "stage_2", "stage_1_hard"]})
	assert_true(GameAssets.exists("data/stages/runs/index.json"))
	assert_true(GameAssets.exists(STAGE_ONE))
	assert_false(GameAssets.exists("data/no_such_file.json"))
	assert_false(GameAssets.exists(""))


func test_assets_json_cache_returns_deep_copy() -> void:
	var first := GameAssets.json(STAGE_ONE)
	assert_eq(str(first.get("id", "")), "stage_1")
	first["id"] = "mutated"
	(first["rounds"] as Array).clear()
	var second := GameAssets.json(STAGE_ONE)
	assert_eq(str(second.get("id", "")), "stage_1", "改返回副本不得污染缓存")
	assert_gt((second["rounds"] as Array).size(), 0, "嵌套数组也须是深拷贝")
	var third := GameAssets.json(STAGE_ONE)
	assert_eq(third, second, "缓存命中返回内容一致")


func test_assets_json_missing_returns_empty_and_reports_once() -> void:
	_remove_tmp_files()
	assert_eq(GameAssets.json(TMP_MISSING_JSON), {})
	assert_eq(GameAssets.json(TMP_MISSING_JSON), {}, "再次调用仍返回 {}")
	assert_eq(get_errors().size(), 1, "同一路径缺失只 push_error 一次")
	assert_push_error("GameAssets")


func test_assets_json_bad_and_non_dict_return_empty_and_report_once() -> void:
	_write_tmp(TMP_BAD_JSON, "{ not valid json")
	_write_tmp(TMP_NON_DICT_JSON, "[1, 2, 3]")
	assert_eq(GameAssets.json(TMP_BAD_JSON), {})
	assert_eq(GameAssets.json(TMP_BAD_JSON), {})
	assert_eq(GameAssets.json(TMP_NON_DICT_JSON), {})
	assert_eq(GameAssets.json(TMP_NON_DICT_JSON), {})
	assert_eq(get_errors().size(), 2, "坏 JSON 与根非字典各只报一次")
	assert_push_error("GameAssets")
	assert_push_error("GameAssets")


func test_assets_json_valid_tmp_file_reads_dictionary() -> void:
	_write_tmp(TMP_OK_JSON, '{"id": "ok", "n": 3}')
	assert_eq(GameAssets.json(TMP_OK_JSON), {"id": "ok", "n": 3.0})
	assert_eq(get_errors().size(), 0)


func test_assets_texture_scene_audio_load_and_cache() -> void:
	var tex := GameAssets.texture("art/units_flat/units/corgi_wiggle.png")
	assert_not_null(tex)
	assert_eq(tex.get_width(), 512)
	var tex_again := GameAssets.texture(CORGI_TEX)
	assert_eq(tex.get_instance_id(), tex_again.get_instance_id(), "贴图走缓存")
	assert_null(GameAssets.texture(TMP_MISSING_TEX))
	assert_null(GameAssets.texture(""))
	var packed := GameAssets.scene("view/app_shell.tscn")
	assert_not_null(packed)
	assert_eq(packed.get_instance_id(), GameAssets.scene(APP_SCENE).get_instance_id())
	assert_null(GameAssets.scene("view/no_such_scene.tscn"))
	var bgm := GameAssets.audio("art/audio/bgm_nap_meadow.ogg")
	assert_not_null(bgm)
	assert_true(bgm is AudioStream)
	assert_eq(bgm.get_instance_id(), GameAssets.audio(BGM_AUDIO).get_instance_id())
	assert_null(GameAssets.audio("art/audio/no_such.ogg"))


func test_assets_preload_manifest_loads_by_extension_and_reports_progress() -> void:
	var progress: Array = []
	var paths := [
		"data/stages/runs/index.json",
		"art/units_flat/units/corgi_wiggle.png",
		"view/app_shell.tscn",
		"art/audio/bgm_nap_meadow.ogg",
		TMP_MISSING_TEX,
	]
	var loaded := GameAssets.preload_manifest(
		paths, func(done: int, total: int) -> void: progress.append("%d/%d" % [done, total])
	)
	assert_eq(loaded.size(), paths.size())
	assert_true(typeof(loaded[STAGE_INDEX]) == TYPE_DICTIONARY)
	assert_true(loaded[CORGI_TEX] is Texture2D)
	assert_true(loaded[APP_SCENE] is PackedScene)
	assert_true(loaded[BGM_AUDIO] is AudioStream)
	assert_null(loaded[TMP_MISSING_TEX], "缺失项为 null 且不中断其它项")
	assert_eq(progress, ["1/5", "2/5", "3/5", "4/5", "5/5"])
	assert_eq(get_errors().size(), 0)


func test_assets_clear_cache_forgets_cache_and_error_dedupe() -> void:
	GameAssets.json(STAGE_ONE)
	_write_tmp(TMP_BAD_JSON, "{oops")
	assert_eq(GameAssets.json(TMP_BAD_JSON), {})
	assert_eq(get_errors().size(), 1)
	assert_push_error("GameAssets")
	GameAssets.clear_cache()
	## 清缓存后同一坏路径会再报一次（说明错误去重记录也被重置）
	assert_eq(GameAssets.json(TMP_BAD_JSON), {})
	assert_eq(get_errors().size(), 2)
	assert_push_error("GameAssets")
	var stage_again := GameAssets.json(STAGE_ONE)
	assert_eq(str(stage_again.get("id", "")), "stage_1")


# ---------------- 迁移旧读取点 ----------------


func test_stage_catalog_outputs_match_old_behavior() -> void:
	var catalog := StageCatalog.new()
	assert_eq(catalog.load_stage_index(), ["stage_1", "stage_2", "stage_1_hard"])
	var stage := catalog.load_run_stage("stage_1")
	assert_false(stage.is_empty())
	assert_eq(str(stage.get("id", "")), "stage_1")
	catalog.load_all()
	assert_eq(catalog.stage_ids().size(), 8, "data/stages 根目录 8 个组合测试关")


func test_vfx_recipe_reads_and_caches_via_assets() -> void:
	VfxRecipe.clear_cache()
	assert_true(VfxRecipe.has_recipe("impact_burst"))
	assert_false(VfxRecipe.has_recipe("no_such_vfx_id"))
	var recipe := VfxRecipe.load_recipe("impact_burst")
	assert_false(recipe.is_empty())
	assert_eq(str(recipe.get("id", "")), "impact_burst")
	assert_eq(VfxRecipe.load_recipe("impact_burst"), recipe, "二次读取命中缓存内容一致")
	assert_eq(VfxRecipe.load_recipe("no_such_vfx_id"), {})
	VfxRecipe.clear_cache()
	assert_false(VfxRecipe.load_recipe("impact_burst").is_empty(), "清缓存后可重新读")


func test_unit_art_flat_reads_via_assets() -> void:
	UnitArtFlat._textures.clear()
	UnitArtFlat._parts_doc.clear()
	assert_true(UnitArtFlat.has_art("corgi_wiggle"))
	assert_false(UnitArtFlat.has_art("no_such_unit"))
	var tex := UnitArtFlat.load_composite("corgi_wiggle")
	assert_not_null(tex)
	assert_eq(tex.get_width(), 512)
	assert_not_null(tex.get_image())
	assert_eq(tex.get_instance_id(), UnitArtFlat.load_composite("corgi_wiggle").get_instance_id())
	var parts := UnitArtFlat.parts_doc()
	assert_true(parts.has("units"))
	assert_true(UnitArtFlat.unit_meta("corgi_wiggle").size() > 0)


# ---------------- RngStreams ----------------


func test_rng_stream_deterministic_and_pinned_seed() -> void:
	assert_eq(RngStreams.derive_seed(12345, "shop"), 1165024109, "派生算法须跨版本稳定")
	var a := RngStreams.stream(12345, "shop")
	var b := RngStreams.stream(12345, "shop")
	var seq_a: Array = []
	var seq_b: Array = []
	for i in 16:
		seq_a.append(RngStreams.next_int(a, 0, 999))
		seq_b.append(RngStreams.next_int(b, 0, 999))
	assert_eq(seq_a, seq_b, "同 master + 同名称 → 同序列")


func test_rng_streams_independent_by_name_and_master() -> void:
	assert_ne(RngStreams.derive_seed(12345, "shop"), RngStreams.derive_seed(12345, "battle"))
	assert_ne(RngStreams.derive_seed(12345, "slot"), RngStreams.derive_seed(54321, "slot"))
	var shop := RngStreams.stream(7, "shop")
	var battle := RngStreams.stream(7, "battle")
	var fresh_battle := RngStreams.stream(7, "battle")
	for i in 10:
		RngStreams.next_int(shop, 0, 100)
	assert_eq(
		RngStreams.next_int(battle, 0, 100),
		RngStreams.next_int(fresh_battle, 0, 100),
		"消费 shop 流不影响 battle 流"
	)
	var empty_name_1 := RngStreams.stream(7, "")
	var empty_name_2 := RngStreams.stream(7, "")
	assert_eq(
		RngStreams.next_int(empty_name_1, 0, 999999), RngStreams.next_int(empty_name_2, 0, 999999)
	)


func test_rng_next_int_bounds_and_edge_cases() -> void:
	var rng := RngStreams.stream(99, "bounds")
	for i in 200:
		var value := RngStreams.next_int(rng, 3, 7)
		assert_true(value >= 3 and value <= 7, "闭区间内：%d" % value)
	assert_eq(RngStreams.next_int(rng, 5, 5), 5, "lo == hi 直接返回")
	var swapped := RngStreams.stream(99, "swap")
	var normal := RngStreams.stream(99, "swap")
	var swapped_value := RngStreams.next_int(swapped, 9, 2)
	var normal_value := RngStreams.next_int(normal, 2, 9)
	assert_eq(swapped_value, normal_value, "参数反了自动交换")
	assert_true(swapped_value >= 2 and swapped_value <= 9)
	assert_eq(RngStreams.next_int(null, 4, 10), 4, "空 rng 不崩")


# ---------------- GameScheduler ----------------


func test_scheduler_schedule_delay_and_due_order() -> void:
	var sched := GameScheduler.new()
	var fired: Array = []
	sched.schedule(0.2, func() -> void: fired.append("b"))
	sched.schedule(0.2, func() -> void: fired.append("c"))
	sched.schedule(0.1, func() -> void: fired.append("a"))
	sched.schedule(0.3, func() -> void: fired.append("d"))
	assert_true(sched.has_pending())
	assert_eq(sched.pending_count(), 4)
	assert_eq(sched.advance(0.1), 1)
	assert_eq(fired, ["a"])
	assert_eq(sched.advance(0.15), 2, "同帧两个到期回调按入队顺序")
	assert_eq(fired, ["a", "b", "c"])
	assert_eq(sched.advance(0.05), 1)
	assert_eq(fired, ["a", "b", "c", "d"])
	assert_false(sched.has_pending())
	assert_almost_eq(sched.now(), 0.3, 0.00001)


func test_scheduler_multiple_due_in_one_advance() -> void:
	var sched := GameScheduler.new()
	var fired: Array = []
	sched.schedule(0.06, func() -> void: fired.append("c"))
	sched.schedule(0.02, func() -> void: fired.append("a"))
	sched.schedule(0.04, func() -> void: fired.append("b"))
	assert_eq(sched.advance(1.0), 3)
	assert_eq(fired, ["a", "b", "c"])
	assert_almost_eq(sched.now(), 1.0, 0.00001)


func test_scheduler_zero_and_negative_delay_fire_next_advance() -> void:
	var sched := GameScheduler.new()
	var hits: Array = []
	sched.schedule(0.0, func() -> void: hits.append("zero"))
	sched.schedule(-2.0, func() -> void: hits.append("neg"))
	assert_eq(sched.advance(0.0), 0, "dt=0 不推进")
	assert_eq(sched.advance(0.001), 2)
	assert_eq(hits, ["zero", "neg"])


func test_scheduler_cancel_and_cancel_tag() -> void:
	var sched := GameScheduler.new()
	var hits: Array = []
	var id_one := sched.schedule(0.5, func() -> void: hits.append("one"), "ui")
	var id_two := sched.schedule(0.5, func() -> void: hits.append("two"), "ui")
	sched.schedule(0.5, func() -> void: hits.append("fx"), "fx")
	assert_eq(sched.cancel(id_one), true)
	assert_eq(sched.cancel(id_one), false, "重复取消返回 false")
	assert_eq(sched.cancel(0), false)
	assert_eq(sched.cancel_tag("ui"), 1, "只剩 id_two 带 ui 标签")
	assert_eq(sched.pending_count(), 1)
	sched.advance(1.0)
	assert_eq(hits, ["fx"])
	assert_eq(sched.cancel(id_two), false)
	assert_false(sched.has_pending())
	assert_eq(sched.cancel_tag("nothing"), 0)


func test_scheduler_paused_and_speed() -> void:
	var sched := GameScheduler.new()
	var hits: Array = []
	sched.schedule(1.0, func() -> void: hits.append("x"))
	assert_eq(sched.advance(0.5, 1.0, true), 0, "暂停不推进不触发")
	assert_almost_eq(sched.now(), 0.0, 0.00001)
	assert_eq(sched.advance(0.25), 0)
	assert_almost_eq(sched.now(), 0.25, 0.00001)
	assert_eq(sched.advance(0.375, 2.0, false), 1, "倍速 2×：0.375*2=0.75，累计 1.0 到期")
	assert_eq(hits, ["x"])
	assert_almost_eq(sched.now(), 1.0, 0.00001)
	assert_eq(sched.advance(1.0, 0.0, false), 0, "speed<=0 不推进")
	assert_eq(sched.advance(1.0, -1.0, false), 0)


func test_scheduler_repeating_finite_and_infinite() -> void:
	var sched := GameScheduler.new()
	var counts := {"finite": 0, "infinite": 0}
	sched.schedule_repeating(0.25, func() -> void: counts["finite"] += 1, 3, "f")
	var inf_id := sched.schedule_repeating(0.25, func() -> void: counts["infinite"] += 1, -1, "i")
	assert_eq(sched.schedule_repeating(0.25, func() -> void: pass, 0), 0, "0 次不排程")
	assert_eq(sched.advance(0.2), 0)
	assert_eq(sched.advance(0.05), 2, "t=0.25 两个周期任务各触发一次")
	assert_eq(counts["finite"], 1)
	assert_eq(counts["infinite"], 1)
	sched.advance(0.25)
	sched.advance(0.5)
	assert_eq(counts["finite"], 3, "总执行次数 = repeat_count")
	assert_eq(counts["infinite"], 4, "无限任务 0.75 / 1.0 继续")
	assert_eq(sched.pending_count(), 1, "有限任务已结束，只剩无限任务")
	assert_true(sched.cancel(inf_id))
	assert_eq(sched.advance(1.0), 0)
	assert_false(sched.has_pending())


func test_scheduler_callback_can_schedule_and_cancel() -> void:
	var sched := GameScheduler.new()
	var log: Array = []
	var ids := {"b": 0}
	sched.schedule(
		0.1,
		func() -> void:
			log.append("a")
			sched.schedule(0.05, func() -> void: log.append("late"))
			sched.cancel(int(ids["b"]))
	)
	ids["b"] = sched.schedule(0.1, func() -> void: log.append("b"))
	assert_eq(sched.advance(0.2), 2, "回调内取消 b、新排的 0.05 延迟任务同口触发")
	assert_eq(log, ["a", "late"])
	assert_false(sched.has_pending())


func test_scheduler_repeating_can_cancel_itself_in_callback() -> void:
	var sched := GameScheduler.new()
	var hits: Array = []
	var state := {"id": 0}
	state["id"] = sched.schedule_repeating(
		0.1,
		func() -> void:
			hits.append("tick")
			sched.cancel(int(state["id"]))
	)
	assert_eq(sched.advance(0.5), 1)
	assert_eq(hits, ["tick"])
	assert_false(sched.has_pending(), "回调里取消自己后不再重排")


func test_scheduler_invalid_callable_and_throwing_callback_isolated() -> void:
	var sched := GameScheduler.new()
	var hits: Array = []
	assert_eq(sched.schedule(0.1, Callable()), 0, "无效 Callable 不排程")
	assert_eq(sched.schedule_repeating(0.1, Callable()), 0)
	assert_false(sched.has_pending())
	sched.schedule(0.1, Callable(self, "_throwing_callback"))
	sched.schedule(0.1, func() -> void: hits.append("after"))
	assert_eq(sched.advance(0.2), 2, "抛错回调不阻断同批后续回调")
	assert_eq(hits, ["after"])
	assert_false(sched.has_pending())
	for err in get_errors():
		err.handled = true


func _throwing_callback() -> void:
	var nothing: Variant = null
	nothing.call_no_such_method()


func test_scheduler_clear_and_reset() -> void:
	var sched := GameScheduler.new()
	var hits: Array = []
	sched.schedule(0.5, func() -> void: hits.append("old"))
	sched.advance(0.2)
	assert_almost_eq(sched.now(), 0.2, 0.00001)
	sched.clear()
	assert_false(sched.has_pending())
	assert_almost_eq(sched.now(), 0.2, 0.00001, "clear 只清任务不清时间")
	sched.schedule(0.1, func() -> void: hits.append("x"))
	assert_eq(sched.advance(0.1), 1)
	sched.reset()
	assert_eq(sched.now(), 0.0, "reset 时间归零")
	sched.schedule(0.3, func() -> void: hits.append("fresh"))
	assert_eq(sched.advance(0.3), 1)
	assert_eq(hits, ["x", "fresh"])


# ---------------- GameEvents ----------------


func test_events_subscribe_emit_unsubscribe() -> void:
	var log: Array = []
	var h1 := GameEvents.subscribe(
		&"ping",
		func(payload: Dictionary) -> void: log.append("a:%s" % str(payload.get("n", 0))),
		"ui"
	)
	var h2 := GameEvents.subscribe(
		&"ping", func(payload: Dictionary) -> void: log.append("b:%s" % str(payload.get("n", 0)))
	)
	assert_true(h1 > 0 and h2 > 0 and h1 != h2)
	assert_eq(GameEvents.subscriber_count(&"ping"), 2)
	assert_eq(GameEvents.emit(&"ping", {"n": 1}), 2)
	assert_eq(log, ["a:1", "b:1"])
	assert_eq(GameEvents.unsubscribe(h1), true)
	assert_eq(GameEvents.unsubscribe(h1), false, "重复退订返回 false")
	assert_eq(GameEvents.unsubscribe(0), false)
	assert_eq(GameEvents.emit(&"ping", {"n": 2}), 1)
	assert_eq(log, ["a:1", "b:1", "b:2"])
	assert_eq(GameEvents.emit(&"none", {}), 0)
	assert_eq(GameEvents.subscribe(&"ping", Callable()), 0, "无效 Callable 不订阅")


func test_events_unsubscribe_during_emit_is_safe() -> void:
	var log: Array = []
	var handles := {"a": 0, "b": 0, "c": 0}
	handles["a"] = GameEvents.subscribe(
		&"go",
		func(_payload: Dictionary) -> void:
			log.append("a")
			GameEvents.unsubscribe(int(handles["a"]))
			GameEvents.unsubscribe(int(handles["b"]))
	)
	handles["b"] = GameEvents.subscribe(&"go", func(_payload: Dictionary) -> void: log.append("b"))
	handles["c"] = GameEvents.subscribe(&"go", func(_payload: Dictionary) -> void: log.append("c"))
	assert_eq(GameEvents.emit(&"go", {}), 2, "b 在轮到自己前被退订，应跳过")
	assert_eq(log, ["a", "c"], "退订自己与后续订阅者不崩、不串")
	assert_eq(GameEvents.subscriber_count(&"go"), 1)
	assert_eq(GameEvents.subscriber_count(), 1)


func test_events_subscribe_during_emit_waits_next_emit() -> void:
	var log: Array = []
	GameEvents.subscribe(
		&"tick",
		func(_payload: Dictionary) -> void:
			log.append("first")
			GameEvents.subscribe(&"tick", func(_p: Dictionary) -> void: log.append("second"))
	)
	assert_eq(GameEvents.emit(&"tick"), 1)
	assert_eq(log, ["first"], "回调里新订阅不参与本次 emit")
	assert_eq(GameEvents.subscriber_count(&"tick"), 2)
	assert_eq(GameEvents.emit(&"tick"), 2)
	assert_eq(log, ["first", "first", "second"])


func test_events_isolated_by_name_and_clear() -> void:
	var log: Array = []
	GameEvents.subscribe(&"a", func(_p: Dictionary) -> void: log.append("a"))
	GameEvents.subscribe(&"b", func(_p: Dictionary) -> void: log.append("b"))
	assert_eq(GameEvents.emit(&"a"), 1)
	assert_eq(log, ["a"])
	GameEvents.clear()
	assert_eq(GameEvents.subscriber_count(), 0)
	assert_eq(GameEvents.emit(&"a"), 0)
	assert_eq(GameEvents.emit(&"b"), 0)


func test_router_emits_route_changed_on_success_only() -> void:
	var events: Array = []
	GameEvents.subscribe(
		&"route_changed", func(payload: Dictionary) -> void: events.append(payload.duplicate(true))
	)
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	assert_eq(GameRouter.to_scene("debug_vfx", {"star": 2}), OK)
	assert_eq(events.size(), 1)
	assert_eq(events[0]["route"], "debug_vfx")
	assert_eq(events[0]["previous"], "")
	assert_eq(events[0]["args"], {"star": 2})
	assert_eq(events[0]["via"], "to_scene")
	assert_eq(GameRouter.back(), OK)
	assert_eq(events.size(), 2)
	assert_eq(events[1]["route"], "main")
	assert_eq(events[1]["previous"], "debug_vfx")
	assert_eq(events[1]["via"], "back")
	GameRouter.to_scene("no_such_route")
	assert_push_error("未知路由")
	assert_eq(events.size(), 2, "失败导航不发 route_changed")


# ---------------- StageService ----------------


func test_stage_service_lists_default_and_meta() -> void:
	assert_eq(StageService.stage_ids(), ["stage_1", "stage_2", "stage_1_hard"])
	assert_eq(StageService.default_stage_id(), "stage_1")
	assert_eq(StageService.current_stage_id(), "stage_1")
	assert_true(StageService.has_stage("stage_1"))
	assert_true(StageService.has_stage("stage_2"))
	assert_false(StageService.has_stage("stage_ghost"))
	assert_false(StageService.has_stage(""))
	var metas := StageService.all_stage_meta()
	assert_eq(metas.size(), 3)
	assert_eq(metas[0]["id"], "stage_1")
	assert_eq(metas[0]["name"], "午睡公园·第一站")
	assert_eq(metas[0]["order"], 1)
	assert_eq(metas[0]["unlocked"], true)
	assert_eq(metas[1]["id"], "stage_2")
	assert_eq(metas[1]["order"], 2)
	assert_eq(metas[1]["unlocked"], false, "第二关默认锁定，需通关第一关解锁")
	assert_eq(metas[2]["id"], "stage_1_hard")
	assert_eq(metas[2]["hard"], true)
	assert_eq(metas[2]["unlock_after"], "stage_1")
	assert_eq(metas[2]["unlocked"], false, "困难关默认锁定，通关 stage_1 解锁")
	var unlocked_meta := StageService.all_stage_meta({"unlocked_stages": ["stage_2"]})
	assert_eq(unlocked_meta[1]["unlocked"], true)
	assert_eq(StageService.load_stage("stage_ghost"), {}, "未知关卡返回空字典且不报错")
	assert_eq(get_errors().size(), 0)


func test_stage_service_load_cache_and_delegation() -> void:
	StageService.clear_cache()
	var first := StageService.load_stage("stage_1")
	assert_false(first.is_empty())
	assert_eq(str(first.get("id", "")), "stage_1")
	first["id"] = "mutated"
	var second := StageService.load_stage("stage_1")
	assert_eq(str(second.get("id", "")), "stage_1", "返回深拷贝，不污染缓存")
	var calls := {"n": 0}
	StageService.configure_loader(
		func(stage_id: String) -> Dictionary:
			calls["n"] += 1
			return {"id": stage_id, "name": "桩关", "order": 2}
	)
	StageService.clear_cache()
	var stub_a := StageService.load_stage("stage_1")
	var stub_b := StageService.load_stage("stage_1")
	assert_eq(calls["n"], 1, "同一关第二次命中 StageService 缓存，不再调后端")
	assert_eq(stub_a["name"], "桩关")
	assert_eq(stub_b["name"], "桩关")
	assert_false(StageService.is_unlocked("stage_1", {}), "order=2 的模拟第二关默认未解锁")
	assert_true(
		StageService.is_unlocked("stage_1", {"unlocked_stages": ["stage_1"]}),
		"meta.unlocked_stages 含该 id 时解锁"
	)


func test_stage_service_select_and_reset() -> void:
	assert_true(StageService.select("stage_1"))
	assert_eq(StageService.current_stage_id(), "stage_1")
	assert_true(StageService.select("stage_2"))
	assert_eq(StageService.current_stage_id(), "stage_2")
	assert_false(StageService.select("stage_ghost"), "未知关卡不可选")
	assert_false(StageService.select(""))
	assert_eq(StageService.current_stage_id(), "stage_2", "失败选择不改当前关")
	StageService.reset_for_tests()
	assert_eq(StageService.current_stage_id(), "stage_1")


func test_stage_service_unlock_pure_and_next_stage() -> void:
	var meta := {}
	assert_true(StageService.is_unlocked("stage_1", meta))
	assert_false(StageService.is_unlocked("stage_2", meta))
	assert_false(StageService.is_unlocked("", meta))
	var unlocked := StageService.unlock_stage(meta, "stage_2")
	assert_eq(unlocked, {"unlocked_stages": ["stage_2"]})
	assert_eq(meta, {}, "unlock_stage 不改原 meta")
	assert_eq(StageService.is_unlocked("stage_2", unlocked), true)
	assert_eq(StageService.unlock_stage(unlocked, "stage_2"), {"unlocked_stages": ["stage_2"]})
	assert_eq(
		StageService.unlock_stage({"unlocked_stages": ["stage_x"]}, "stage_2"),
		{"unlocked_stages": ["stage_x", "stage_2"]}
	)
	assert_eq(StageService.unlock_stage(meta, ""), {})
	assert_eq(StageService.next_stage_id("stage_1"), "stage_2", "索引里 stage_1 的下一关是 stage_2")
	assert_eq(StageService.next_stage_id("stage_2"), "", "最后一关没有下一关")
	assert_eq(StageService.next_stage_id("stage_1", ["stage_1", "stage_2"]), "stage_2")
	assert_eq(StageService.next_stage_id("stage_2", ["stage_1", "stage_2"]), "")
	assert_eq(StageService.next_stage_id("ghost", ["stage_1", "stage_2"]), "")
	assert_eq(StageService.next_stage_id("", ["stage_1", "stage_2"]), "")
	assert_eq(StageService.route_args("stage_1"), {"stage_id": "stage_1"})
	assert_eq(StageService.route_args("stage_2"), {"stage_id": "stage_2"})
	assert_eq(StageService.route_args("stage_ghost"), {})


func test_run_loop_default_stage_is_stage_1_and_explicit_wins() -> void:
	var catalog := _catalog()
	var stage := StageCatalog.new().load_run_stage("stage_1")
	var round_count := (stage.get("rounds", []) as Array).size()
	var run := RunLoop.new(catalog)
	assert_eq(run._stage_tables.stage_id(), "stage_1", "默认仍加载 stage_1")
	assert_eq(run._stage_tables.round_cap(), round_count, "关长度仍等于 rounds.length")
	var explicit := RunLoop.new(catalog, "stage_1")
	assert_eq(explicit._stage_tables.stage_id(), "stage_1")
	assert_eq(explicit._stage_tables.round_cap(), round_count)
	run.start_run(1)
	assert_eq(run._round_index, 1)
	assert_eq(run._hearts, 5, "stage_1 覆盖 5 心基线不变")
	assert_eq(run._phase, RunLoop.Phase.SHOP)
