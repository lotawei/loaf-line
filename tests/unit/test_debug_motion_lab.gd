extends GutTest

## 分件动作调试台（debug_motion）：24 只池内棋子 4×6 整页列出，每格一份 UnitRig
## 循环演五态 / 单态循环；暂停 / 倍速 / 家族筛选 / 重播 / 返回 / 参数进入 / 离开释放
## 全部可在 headless 下精确验证。

const DEBUG_LAB := preload("res://view/debug/debug_motion_lab.tscn")
const ROSTER_PATH := "res://data/roster/pool_24.json"
const FAMILY_COUNTS := {
	"water": 5,
	"fire": 3,
	"ice": 2,
	"smoke": 3,
	"mist": 2,
	"poison": 3,
	"stun": 2,
	"mixed": 4,
}
const UNIT_ID := "otter_towel"
const IDLE_SHOW_MS := 900.0
const FAINT_HOLD_MS := 500.0


func before_each() -> void:
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	GameRouter.reset_for_tests()


func _pool_ids() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROSTER_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	return (parsed as Dictionary).get("units", [])


func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _open_lab() -> Control:
	var lab: Control = DEBUG_LAB.instantiate()
	add_child_autofree(lab)
	await get_tree().process_frame
	## 关掉页面自己的 _process：时间轴完全由 step_ms 驱动，测试确定。
	lab.set_process(false)
	lab.replay_all()
	return lab


func _duration(uid: String, state: String) -> float:
	var raw := UnitRig.anim_data(uid)
	var st: Dictionary = raw.get("states", {}).get(state, {})
	if state == "idle":
		return IDLE_SHOW_MS
	return float(st.get("duration_ms", 0.0))


func test_route_table_has_debug_motion_and_scene_exists() -> void:
	assert_true(GameRouter.has_route("debug_motion"), "路由表须含 debug_motion")
	assert_eq(GameRouter.scene_path("debug_motion"), "res://view/debug/debug_motion_lab.tscn")
	assert_true(ResourceLoader.exists("res://view/debug/debug_motion_lab.tscn"), "场景文件须存在")
	assert_true(GameRouter.is_debug_route("debug_motion"), "调试页须标记 debug")
	assert_eq(str(GameRouter.route_meta("debug_motion").get("title", "")), "分件动作调试台 · 24 只")
	assert_true(GameRouter.routes().has("debug_motion"))
	assert_eq(
		GameRouter.route_for_scene_path("res://view/debug/debug_motion_lab.tscn"), "debug_motion"
	)


func test_lab_lists_pool_24_with_rigs_and_grid_layout() -> void:
	var lab: Control = await _open_lab()
	assert_true(lab is BaseScene, "调试页须继承 BaseScene")
	assert_eq(lab.route_id(), "debug_motion")
	assert_true(lab.is_debug_page(), "调试页在路由表里标记 debug")
	assert_eq(lab.cell_count(), 24, "24 只池内棋子全部上页")
	assert_eq(lab.cell_unit_ids(), _pool_ids(), "格子顺序即 pool_24 顺序")
	assert_eq(lab.visible_cells(), 24)
	var title := lab.find_child("LabTitle", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, "分件动作调试台 · 24 只")
	assert_eq(lab.mode(), "cycle")
	assert_eq(lab.family(), "all")
	assert_eq(lab.speed(), 1.0)
	assert_eq(lab.find_child("LabStatus", true, false).text, "2★ 无关 · 全部 · 1× · 五态循环")
	## 4 列 × 6 行：首格在 (12,158)，末格落在 (540,1298)，不出 720×1560 逻辑画布
	var first := lab.find_child("Cell_%s" % str(_pool_ids()[0]), true, false) as Control
	var last := lab.find_child("Cell_%s" % str(_pool_ids()[23]), true, false) as Control
	assert_eq(first.position, Vector2(12.0, 158.0))
	assert_eq(last.position, Vector2(12.0 + 3.0 * 176.0, 158.0 + 5.0 * 228.0))
	assert_true(last.position.x + last.size.x <= 720.0, "格子在画布内")
	assert_true(last.position.y + last.size.y <= 1560.0, "格子在画布内")


func test_every_cell_has_attached_rig_for_its_unit() -> void:
	var lab: Control = await _open_lab()
	for raw_id in _pool_ids():
		var uid := str(raw_id)
		var rig: UnitRig = lab.rig_for(uid)
		assert_not_null(rig, "%s 须有 UnitRig" % uid)
		assert_eq(rig.unit_id, uid)
		var sprite := rig.get_parent() as TextureRect
		assert_not_null(sprite, "%s rig 挂在 Sprite 上" % uid)
		assert_eq(sprite.name, "Sprite")
		assert_eq(sprite.size, Vector2(104.0, 104.0), "%s 立绘框 104×104" % uid)
		assert_not_null(sprite.texture, "%s 底图纹理保留" % uid)
		assert_almost_eq(sprite.self_modulate.a, 0.0, 0.0001, "%s 底图 alpha 隐藏" % uid)
		assert_eq(str(rig.state()), "idle", "%s 默认停在 idle" % uid)
		assert_eq(lab.state_of(uid), "idle")
		var info: Dictionary = lab.cell_info(uid)
		assert_eq(str(info.get("unit_id", "")), uid)
		assert_true(str(info.get("skill_name", "")) != "", "%s 技能名非空" % uid)
		assert_true(str(info.get("family_label", "")) != "", "%s 家族标签非空" % uid)
		for key in ["idle", "attack", "skill", "hit", "faint"]:
			assert_true(float((info.get("durations", {}) as Dictionary).get(key, 0.0)) > 0.0)


func test_default_cycle_walks_all_five_states_in_order() -> void:
	var lab: Control = await _open_lab()
	var rig: UnitRig = lab.rig_for(UNIT_ID)
	var attack_ms := _duration(UNIT_ID, "attack")
	var skill_ms := _duration(UNIT_ID, "skill")
	var hit_ms := _duration(UNIT_ID, "hit")
	var faint_ms := _duration(UNIT_ID, "faint")
	assert_gt(attack_ms, 0.0)
	assert_eq(lab.state_of(UNIT_ID), "idle")
	lab.step_ms(300.0)
	assert_eq(lab.state_of(UNIT_ID), "idle", "idle 900ms 内仍为 idle")
	assert_eq(str(rig.state()), "idle")
	lab.step_ms(IDLE_SHOW_MS - 300.0)
	assert_eq(lab.state_of(UNIT_ID), "attack", "idle 900ms 后进入 attack")
	assert_eq(str(rig.state()), "attack")
	lab.step_ms(attack_ms)
	assert_eq(lab.state_of(UNIT_ID), "skill", "attack 时长结束后进入 skill")
	assert_eq(str(rig.state()), "skill")
	lab.step_ms(skill_ms)
	assert_eq(lab.state_of(UNIT_ID), "hit", "skill 时长结束后进入 hit")
	assert_eq(str(rig.state()), "hit")
	lab.step_ms(hit_ms)
	assert_eq(lab.state_of(UNIT_ID), "faint", "hit 时长结束后进入 faint")
	assert_eq(str(rig.state()), "faint")
	lab.step_ms(faint_ms)
	assert_eq(lab.state_of(UNIT_ID), "faint", "faint 末帧 hold 停留")
	assert_true(rig.is_holding(), "faint 到达 duration 后 rig 处于 hold")
	lab.step_ms(FAINT_HOLD_MS)
	assert_eq(lab.state_of(UNIT_ID), "idle", "hold 500ms 后 reset 回 idle 重新循环")
	assert_eq(str(rig.state()), "idle")
	assert_false(rig.is_holding())


func test_step_can_cross_multiple_phases_in_one_call() -> void:
	var lab: Control = await _open_lab()
	var attack_ms := _duration(UNIT_ID, "attack")
	lab.step_ms(IDLE_SHOW_MS + attack_ms + 1.0)
	assert_eq(lab.state_of(UNIT_ID), "skill", "一次跨过 idle+attack 落到 skill")
	assert_almost_eq(lab.elapsed_of(UNIT_ID), 1.0, 0.01, "多出的 1ms 记入新状态")
	assert_eq(str(lab.rig_for(UNIT_ID).state()), "skill")


func test_single_state_modes_loop_only_inside_that_state() -> void:
	var lab: Control = await _open_lab()
	for mode_name in ["idle", "attack", "skill", "hit", "faint"]:
		lab.set_mode(mode_name)
		assert_eq(lab.mode(), mode_name)
		assert_eq(lab.state_of(UNIT_ID), mode_name, "%s 模式起始即该状态" % mode_name)
		assert_eq(str(lab.rig_for(UNIT_ID).state()), mode_name)
		## 推过多个自身周期，state 始终留在该状态
		for _i in 4:
			lab.step_ms(_duration(UNIT_ID, mode_name) + FAINT_HOLD_MS + 30.0)
			assert_eq(lab.state_of(UNIT_ID), mode_name, "%s 单态循环不切别人" % mode_name)
			assert_eq(str(lab.rig_for(UNIT_ID).state()), mode_name)
		## 单态循环在周期结束时回首，elapsed 很小
		assert_lt(lab.elapsed_of(UNIT_ID), _duration(UNIT_ID, mode_name) + FAINT_HOLD_MS)


func test_paused_freezes_stepping_and_resume_continues() -> void:
	var lab: Control = await _open_lab()
	var rig: UnitRig = lab.rig_for(UNIT_ID)
	lab.step_ms(100.0)
	assert_almost_eq(lab.elapsed_of(UNIT_ID), 100.0, 0.01)
	var rig_elapsed := rig.elapsed_ms()
	lab.set_paused(true)
	assert_true(lab.is_paused())
	assert_eq(lab.find_child("BtnPause", true, false).text, "继续")
	lab.step_ms(5000.0)
	assert_almost_eq(lab.elapsed_of(UNIT_ID), 100.0, 0.01, "暂停时 step_ms 不推进")
	assert_almost_eq(rig.elapsed_ms(), rig_elapsed, 0.01, "暂停时 rig 时间轴也冻结")
	assert_eq(lab.state_of(UNIT_ID), "idle")
	lab.set_paused(false)
	assert_false(lab.is_paused())
	assert_eq(lab.find_child("BtnPause", true, false).text, "暂停")
	lab.step_ms(300.0)
	assert_almost_eq(lab.elapsed_of(UNIT_ID), 400.0, 0.01, "恢复后接着推进")
	assert_almost_eq(rig.elapsed_ms(), rig_elapsed + 300.0, 0.1)


func test_family_filter_hides_non_matching_cells() -> void:
	var lab: Control = await _open_lab()
	for family in FAMILY_COUNTS.keys():
		lab.set_family(str(family))
		var expected := int(FAMILY_COUNTS[family])
		assert_eq(lab.family(), str(family))
		assert_eq(lab.visible_cells(), expected, "%s 可见格数" % family)
		for raw_id in _pool_ids():
			var uid := str(raw_id)
			var shown := str(lab.cell_info(uid).get("family", "")) == str(family)
			var node := lab.find_child("Cell_%s" % uid, true, false) as Control
			assert_eq(node.visible, shown, "%s 格可见性跟筛选一致" % uid)
	lab.set_family("all")
	assert_eq(lab.visible_cells(), 24)
	lab.set_family("not_a_family")
	assert_eq(lab.family(), "all", "未知家族名忽略，不污染筛选")


func test_replay_controls_status_buttons_and_mode_switch() -> void:
	var lab: Control = await _open_lab()
	var names := ["BtnBack", "BtnReplayAll", "BtnPause", "BtnSpeed"]
	for mode_name in ["cycle", "idle", "attack", "skill", "hit", "faint"]:
		if mode_name != "cycle":
			names.append("BtnMode_%s" % mode_name)
	for family in ["all", "water", "fire", "ice", "smoke", "mist", "poison", "stun", "mixed"]:
		names.append("BtnFamily_%s" % family)
	for node_name in names:
		assert_not_null(lab.find_child(node_name, true, false), "缺少控件 %s" % node_name)
	var status := lab.find_child("LabStatus", true, false) as Label
	var pause_btn := lab.find_child("BtnPause", true, false) as Button
	pause_btn.pressed.emit()
	assert_true(lab.is_paused())
	assert_eq(pause_btn.text, "继续")
	pause_btn.pressed.emit()
	assert_false(lab.is_paused())
	var speed_btn := lab.find_child("BtnSpeed", true, false) as Button
	speed_btn.pressed.emit()
	assert_eq(lab.speed(), 2.0)
	assert_eq(speed_btn.text, "速度 2×")
	assert_eq(status.text, "2★ 无关 · 全部 · 2× · 五态循环")
	lab.set_speed(3.0)
	assert_eq(lab.speed(), 2.0, "倍速只支持 1×/2×")
	lab.set_speed(1.0)
	assert_eq(speed_btn.text, "速度 1×")
	var fam_btn := lab.find_child("BtnFamily_water", true, false) as Button
	fam_btn.pressed.emit()
	assert_eq(lab.family(), "water")
	assert_eq(lab.visible_cells(), 5)
	assert_eq(status.text, "2★ 无关 · 水 · 1× · 五态循环")
	var mode_btn := lab.find_child("BtnMode_skill", true, false) as Button
	mode_btn.pressed.emit()
	assert_eq(lab.mode(), "skill")
	assert_eq(status.text, "2★ 无关 · 水 · 1× · skill")
	assert_eq(lab.state_of(UNIT_ID), "skill")
	lab.step_ms(120.0)
	assert_gt(lab.elapsed_of(UNIT_ID), 100.0)
	var replay_btn := lab.find_child("BtnReplayAll", true, false) as Button
	replay_btn.pressed.emit()
	assert_eq(lab.state_of(UNIT_ID), "skill")
	assert_almost_eq(lab.elapsed_of(UNIT_ID), 0.0, 0.001, "重播全部回到 0ms")
	assert_eq(str(lab.rig_for(UNIT_ID).state()), "skill")
	assert_almost_eq(lab.rig_for(UNIT_ID).elapsed_ms(), 0.0, 0.001)


func test_route_args_apply_initial_family_mode_speed() -> void:
	GameRouter.to_scene("debug_motion", {"family": "fire", "mode": "skill", "speed": 2})
	var lab: Control = DEBUG_LAB.instantiate()
	add_child_autofree(lab)
	await get_tree().process_frame
	lab.set_process(false)
	assert_eq(lab.route_args, {"family": "fire", "mode": "skill", "speed": 2})
	assert_eq(GameRouter.pending_args, {}, "页面进入后参数已消费")
	assert_eq(lab.family(), "fire")
	assert_eq(lab.visible_cells(), 3)
	assert_eq(lab.mode(), "skill")
	assert_eq(lab.speed(), 2.0)
	assert_eq(lab.state_of(UNIT_ID), "skill")
	assert_eq(lab.find_child("LabStatus", true, false).text, "2★ 无关 · 火 · 2× · skill")


func test_back_button_returns_to_main_route() -> void:
	GameRouter.to_scene("main")
	GameRouter.to_scene("debug_motion")
	var lab: Control = await _open_lab()
	assert_eq(lab.route_id(), "debug_motion")
	var back_btn := lab.find_child("BtnBack", true, false) as Button
	assert_not_null(back_btn)
	back_btn.pressed.emit()
	assert_eq(GameRouter.current_route, "main", "返回按钮走 back() 回上一路由 main")
	assert_eq(GameRouter.history, [], "back 不应把 debug 又压回历史形成循环")


func test_direct_launch_back_falls_back_to_main() -> void:
	var lab: Control = DEBUG_LAB.instantiate()
	add_child(lab)
	await get_tree().process_frame
	lab.set_process(false)
	assert_eq(GameRouter.current_route, "debug_motion")
	(lab.find_child("BtnBack", true, false) as Button).pressed.emit()
	assert_eq(GameRouter.current_route, "main")
	remove_child(lab)
	lab.free()
	await get_tree().process_frame


func test_leaving_tree_releases_rigs_without_leaks() -> void:
	var lab: Control = DEBUG_LAB.instantiate()
	add_child(lab)
	await get_tree().process_frame
	lab.set_process(false)
	assert_eq(lab.cell_count(), 24)
	remove_child(lab)
	assert_eq(lab.cell_count(), 0, "离开场景树时清空格子引用")
	lab.free()
	await get_tree().process_frame
	assert_no_new_orphans("调试页退出后不应留下孤儿节点")
