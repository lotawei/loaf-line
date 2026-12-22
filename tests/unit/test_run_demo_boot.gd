extends GutTest

## run_demo 初始化接线拆到 view/run_demo_boot.gd 后的契约：
## boot 后各组件非空且在树、_idle_textures 建立、HUD 在画布最上层；
## viewport size_changed 与 canvas child_order_changed 已接线；start_or_resume 进 SHOP
## 且 _daily_date 跟随 pending_daily_date；start_daily() 入口仍可用；run_demo 字段契约不变。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	Sfx.muted = false
	StoryCopy.reset()
	UnitMotion.speed_scale = 1.0


func after_each() -> void:
	Sfx.muted = false
	UnitMotion.speed_scale = 1.0


func _demo(pending_daily: String = "") -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_daily_date = pending_daily
	add_child_autofree(demo)
	await get_tree().process_frame
	return demo


func test_boot_builds_all_components_in_tree() -> void:
	var demo := await _demo()
	for field in [
		"_catalog",
		"_run",
		"_save_bridge",
		"_hooks",
		"_feedback",
		"_shell",
		"_sfx",
		"_copy",
		"_shop_view",
		"_playback",
		"_phase",
		"_battle_exit",
		"_vfx",
		"_skill_info",
		"_top_menu",
		"_tutorial",
		"_synergy_bar",
		"_story_beats",
		"_story_beat_toast",
		"_root",
		"_canvas",
		"_hud_layer",
	]:
		assert_not_null(demo.get(field), "boot 后字段非空：%s" % field)
	assert_true(demo._sfx.is_inside_tree(), "Sfx 节点已挂在 demo 下")
	assert_true(demo._vfx.is_inside_tree(), "VfxPlayer 节点已挂在 demo 下")
	assert_true(demo._tutorial.is_inside_tree(), "_tutorial 已挂到 HUD 层")
	assert_true(
		demo._idle_textures.size() > 0, "_idle_textures 由 LineupCards.idle_texture_cache 建立"
	)
	assert_eq(demo._hud_layer.get_index(), demo._canvas.get_child_count() - 1, "HUD 层在画布最上层")
	assert_true(
		demo.get_viewport().size_changed.is_connected(demo._apply_safe_insets),
		"viewport size_changed 已接到 _apply_safe_insets"
	)


func test_boot_wires_viewport_size_changed_to_safe_insets() -> void:
	var demo := await _demo()
	var viewport := demo.get_viewport()
	assert_true(
		viewport.size_changed.is_connected(demo._apply_safe_insets),
		"viewport.size_changed 接到 demo._apply_safe_insets"
	)
	demo._canvas.set_safe_insets({"top": 77.0, "bottom": 0.0, "left": 0.0, "right": 0.0})
	viewport.size_changed.emit()
	var got: Dictionary = demo._canvas.safe_insets()
	assert_almost_eq(
		float(got["top"]),
		maxf(float(DisplayLayout.current_insets().get("top", 0.0)), 0.0),
		0.001,
		"size_changed 触发按当前真实安全区重算内缩"
	)


func test_boot_wires_canvas_child_order_changed() -> void:
	var demo := await _demo()
	var canvas: Control = demo._canvas
	var hud: Control = demo._hud_layer
	assert_true(
		canvas.child_order_changed.is_connected(demo._queue_keep_hud_on_top),
		"canvas.child_order_changed 接到 demo._queue_keep_hud_on_top"
	)
	var last: int = canvas.get_child_count() - 1
	canvas.move_child(hud, 0)
	assert_true(demo._hud_raise_queued, "挪子节点触发 HUD 置顶入队")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(demo._hud_raise_queued, "空闲帧执行后标记复位")
	assert_eq(hud.get_index(), last, "画布子节点顺序变化后 HUD 自动置顶")


func test_boot_start_or_resume_enters_shop_with_daily_date() -> void:
	var demo := await _demo()
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP, "默认进 SHOP")
	assert_eq(demo._daily_date, "", "无每日日期时 _daily_date 为空")
	var daily_demo := await _demo("2026-12-22")
	assert_eq(daily_demo._daily_date, "2026-12-22", "_daily_date 跟随 pending_daily_date")
	assert_eq(int(daily_demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP, "每日开局也进 SHOP")


func test_start_daily_entry_still_works() -> void:
	var demo := await _demo()
	demo.start_daily("2026-12-22", "bath_lifeguard", "stage_1")
	assert_eq(demo._daily_date, "2026-12-22", "start_daily 写入 _daily_date")
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP, "start_daily 后进 SHOP")
	assert_eq(str(demo._run._stage_id), "stage_1", "start_daily 关卡正确")
	demo.start_daily("2026-12-23", "park_ranger", "stage_2")
	assert_eq(demo._daily_date, "2026-12-23", "换日期换关卡可用")
	assert_eq(str(demo._run._stage_id), "stage_2", "start_daily 切换关卡表")


func test_run_demo_boot_delegates_and_field_contract() -> void:
	var demo := await _demo()
	assert_true(demo.has_method("_ready"), "run_demo._ready 生命周期回调仍在")
	assert_true(demo.has_method("start_daily"), "start_daily 入口仍在")
	assert_true(demo.has_method("restore_run"), "restore_run 入口仍在")
	for field in [
		"pending_daily_date",
		"pending_leader_id",
		"pending_resume_snapshot",
		"_daily_date",
		"_catalog",
		"_run",
		"_save_bridge",
		"_hooks",
		"_feedback",
		"_shell",
		"_sfx",
		"_vfx",
		"_idle_textures",
		"_skill_info",
		"_top_menu",
		"_tutorial",
		"_synergy_bar",
		"_story_beats",
		"_story_beat_toast",
	]:
		assert_true(field in demo, "外部字段契约仍在：%s" % field)
	var scr: Script = load("res://view/run_demo_boot.gd")
	var names: Array = []
	for m in scr.get_script_method_list():
		names.append(str(m.get("name", "")))
	assert_true(names.has("boot"), "RunDemoBoot.boot 存在")
	var source: String = (load("res://view/run_demo.gd") as Script).source_code
	assert_true(source.contains("RunDemoBoot.boot(self)"), "run_demo._ready 委托给 RunDemoBoot.boot")
