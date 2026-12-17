extends GutTest

## 技能特效调试台（debug_vfx）：24 只池内棋子整页列出、每只按数据播自己的技能元素特效；
## 家族筛选 / 星级 / 暂停 / 倍速 / 返回 / 参数进入 / 离开释放全部可在 headless 下精确验证。

const DEBUG_LAB := preload("res://view/debug/debug_vfx_lab.tscn")
const ROSTER_PATH := "res://data/roster/pool_24.json"
const DIRECTED := ["wet_towel", "yawn", "chorus_distract"]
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
	return lab


func test_lab_extends_base_scene_and_lists_pool_24() -> void:
	var lab: Control = await _open_lab()
	assert_true(lab is BaseScene, "调试页须继承 BaseScene")
	assert_eq(lab.route_id(), "debug_vfx")
	assert_true(lab.is_debug_page(), "调试页在路由表里标记 debug")
	assert_eq(lab.cell_count(), 24, "24 只池内棋子全部上页")
	assert_eq(lab.cell_unit_ids(), _pool_ids(), "格子顺序即 pool_24 顺序")
	assert_eq(lab.visible_cells(), 24)
	assert_eq(lab.effect_count(), 24, "进页面 24 只同时在播")
	var title := lab.find_child("LabTitle", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, "技能特效调试台 · 24 只")
	## 4 列 × 6 行：首格在 (12,158)，末格落在 (540,1298)，不出 720×1560 逻辑画布
	var first := lab.find_child("Cell_%s" % str(_pool_ids()[0]), true, false) as Control
	var last := lab.find_child("Cell_%s" % str(_pool_ids()[23]), true, false) as Control
	assert_eq(first.position, Vector2(12.0, 158.0))
	assert_eq(last.position, Vector2(12.0 + 3.0 * 176.0, 158.0 + 5.0 * 228.0))
	assert_true(last.position.x + last.size.x <= 720.0, "格子在画布内")
	assert_true(last.position.y + last.size.y <= 1560.0, "格子在画布内")


func test_cell_data_matches_unit_skill_vfx_sources() -> void:
	var lab: Control = await _open_lab()
	for raw_id in _pool_ids():
		var uid := str(raw_id)
		var unit := _read_json("res://data/units/%s.json" % uid)
		var skill_id := str(unit.get("skill_id", ""))
		var skill := _read_json("res://data/skills/%s.json" % skill_id)
		var vfx_id := str(skill.get("vfx", ""))
		var raw_vfx := _read_json("res://data/vfx/%s.json" % vfx_id)
		var info: Dictionary = lab.cell_info(uid)
		assert_eq(str(info.get("skill_id", "")), skill_id, "%s skill 对应 data" % uid)
		assert_eq(str(info.get("vfx_id", "")), vfx_id, "%s vfx 对应 data" % uid)
		assert_eq(str(info.get("family", "")), str(raw_vfx.get("family", "mixed")), "%s 家族" % uid)
		assert_eq(str(info.get("unit_name", "")), str(unit.get("name", "")), "%s 棋子名" % uid)
		assert_eq(str(info.get("skill_name", "")), str(skill.get("name", "")), "%s 技能名" % uid)
		assert_eq(bool(info.get("directed", false)), DIRECTED.has(skill_id), "%s 定向技能标记" % uid)
		assert_true(VfxRecipe.has_recipe(vfx_id), "%s 的 vfx 须有配方" % vfx_id)
		var eff: VfxEffect = lab.effect_for(uid)
		assert_not_null(eff, "%s 进页面即循环播放" % uid)
		assert_eq(eff.kind, vfx_id)
		assert_eq(
			int(info.get("base_total_ms", 0)), VfxRecipe.total_ms(VfxRecipe.load_recipe(vfx_id))
		)


func test_family_filter_shows_matching_cells_and_stops_hidden_effects() -> void:
	var lab: Control = await _open_lab()
	for family in FAMILY_COUNTS.keys():
		lab.set_family(str(family))
		var expected := int(FAMILY_COUNTS[family])
		assert_eq(lab.family(), str(family))
		assert_eq(lab.visible_cells(), expected, "%s 可见格数" % family)
		assert_eq(lab.effect_count(), expected, "%s 只为可见格建特效" % family)
		for raw_id in _pool_ids():
			var uid := str(raw_id)
			var shown := str(lab.cell_info(uid).get("family", "")) == str(family)
			var node := lab.find_child("Cell_%s" % uid, true, false) as Control
			assert_eq(node.visible, shown, "%s 格可见性跟筛选一致" % uid)
			assert_eq(lab.effect_for(uid) != null, shown, "%s 隐藏格不保留特效" % uid)
	lab.set_family("all")
	assert_eq(lab.visible_cells(), 24)
	assert_eq(lab.effect_count(), 24)
	lab.set_family("not_a_family")
	assert_eq(lab.family(), "all", "未知家族名忽略，不污染筛选")
	lab.set_family("water")
	assert_eq(lab.effect_count(), 5)
	## 隐藏的水格切回全部后重新从 0ms 播
	lab.set_family("all")
	var eff: VfxEffect = lab.effect_for("otter_towel")
	assert_not_null(eff)
	assert_almost_eq(eff._age, 0.0, 0.0001)


func test_star_switch_rescales_effects_on_replay() -> void:
	var lab: Control = await _open_lab()
	lab.set_paused(true)
	lab.set_star(2)
	var base_layers := {}
	var base_totals := {}
	for raw_id in _pool_ids():
		var uid := str(raw_id)
		var eff: VfxEffect = lab.effect_for(uid)
		assert_not_null(eff)
		base_layers[uid] = eff.layers().size()
		base_totals[uid] = VfxRecipe.total_ms(eff.recipe)
		assert_eq(base_totals[uid], int(lab.cell_info(uid)["base_total_ms"]), "%s 2★ = 配方原样" % uid)
	lab.set_star(3)
	for raw_id in _pool_ids():
		var uid := str(raw_id)
		var eff3: VfxEffect = lab.effect_for(uid)
		assert_not_null(eff3, "%s 3★ 切换后立刻按新星级重播" % uid)
		assert_eq(eff3.layers().size(), int(base_layers[uid]) + 1, "%s 3★ 多一层冲击" % uid)
		assert_gt(VfxRecipe.total_ms(eff3.recipe), int(base_totals[uid]), "%s 3★ 时长更长" % uid)
		assert_eq(str(eff3.recipe.get("tier", "")), "tier3")
	lab.set_star(1)
	for raw_id in _pool_ids():
		var uid := str(raw_id)
		var eff1: VfxEffect = lab.effect_for(uid)
		assert_not_null(eff1)
		assert_eq(eff1.layers().size(), int(base_layers[uid]), "%s 1★ 不加层" % uid)
		assert_lt(VfxRecipe.total_ms(eff1.recipe), int(base_totals[uid]), "%s 1★ 时长更短" % uid)
		assert_eq(str(eff1.recipe.get("tier", "")), "tier1")
	assert_eq(lab.star(), 1, "星级状态被记录")


func test_step_ms_advances_recycles_and_replays() -> void:
	var lab: Control = await _open_lab()
	lab.replay_all()
	var uid := "otter_towel"
	var total := int(lab.cell_info(uid)["base_total_ms"])
	assert_gt(total, 0)
	assert_not_null(lab.effect_for(uid))
	lab.step_ms(180.0)
	var eff: VfxEffect = lab.effect_for(uid)
	assert_not_null(eff, "180ms 时特效仍存活")
	assert_almost_eq(eff._age, 0.18, 0.0001, "step_ms 精确推进 _age")
	lab.step_ms(float(total) - 180.0 + 1.0)
	assert_null(lab.effect_for(uid), "超过配方时长后回收特效")
	lab.step_ms(450.0)
	var replayed: VfxEffect = lab.effect_for(uid)
	assert_not_null(replayed, "停 450ms 后自动重播")
	assert_ne(replayed, eff)
	assert_lt(replayed._age, 0.01, "重播从 0 开始")
	## 各只配方时长不同（640~850ms），循环不同步：再推 450ms 后全部格都处于播放态
	lab.step_ms(450.0)
	assert_eq(lab.effect_count(), 24, "推过一阵后每格仍有且只有一个特效")


func test_paused_freezes_effects_and_stepping() -> void:
	var lab: Control = await _open_lab()
	lab.replay_all()
	lab.set_paused(true)
	var eff: VfxEffect = lab.effect_for("otter_towel")
	assert_not_null(eff)
	var age0: float = eff._age
	lab.step_ms(400.0)
	assert_eq(lab.effect_for("otter_towel"), eff, "暂停时 step_ms 不重播也不回收")
	assert_almost_eq(eff._age, age0, 0.00001, "暂停时时间轴不推进")
	assert_eq(lab._overlay.process_mode, Node.PROCESS_MODE_DISABLED)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(lab.effect_for("otter_towel"), eff)
	assert_almost_eq(eff._age, age0, 0.00001, "暂停时 _process 也不推进")
	lab.set_paused(false)
	assert_eq(lab._overlay.process_mode, Node.PROCESS_MODE_INHERIT)
	lab.step_ms(100.0)
	assert_almost_eq(eff._age, age0 + 0.1, 0.0001, "恢复后接着推进")


func test_control_buttons_and_status_update() -> void:
	var lab: Control = await _open_lab()
	var names := [
		"BtnBack",
		"BtnReplayAll",
		"BtnPause",
		"BtnSpeed",
		"BtnStar1",
		"BtnStar2",
		"BtnStar3",
		"BtnFamily_all",
		"BtnFamily_water",
		"BtnFamily_fire",
		"BtnFamily_ice",
		"BtnFamily_smoke",
		"BtnFamily_mist",
		"BtnFamily_poison",
		"BtnFamily_stun",
		"BtnFamily_mixed",
	]
	for node_name in names:
		assert_not_null(lab.find_child(node_name, true, false), "缺少控件 %s" % node_name)
	var status := lab.find_child("LabStatus", true, false) as Label
	assert_eq(status.text, "2★ · 全部 · 1×")
	var pause_btn := lab.find_child("BtnPause", true, false) as Button
	pause_btn.pressed.emit()
	assert_true(lab.is_paused())
	assert_eq(pause_btn.text, "继续")
	pause_btn.pressed.emit()
	assert_false(lab.is_paused())
	assert_eq(pause_btn.text, "暂停")
	var speed_btn := lab.find_child("BtnSpeed", true, false) as Button
	speed_btn.pressed.emit()
	assert_eq(lab.speed(), 2.0)
	assert_eq(speed_btn.text, "速度 2×")
	assert_eq(status.text, "2★ · 全部 · 2×")
	lab.set_speed(3.0)
	assert_eq(lab.speed(), 2.0, "倍速只支持 1×/2×")
	lab.set_speed(1.0)
	assert_eq(speed_btn.text, "速度 1×")
	var star_btn := lab.find_child("BtnStar3", true, false) as Button
	star_btn.pressed.emit()
	assert_eq(lab.star(), 3)
	assert_eq(status.text, "3★ · 全部 · 1×")
	var fam_btn := lab.find_child("BtnFamily_water", true, false) as Button
	fam_btn.pressed.emit()
	assert_eq(lab.family(), "water")
	assert_eq(lab.visible_cells(), 5)
	assert_eq(status.text, "3★ · 水 · 1×")
	## 重播全部：在播的特效换新实例并回到 0ms
	var before: VfxEffect = lab.effect_for("otter_towel")
	assert_not_null(before)
	lab.step_ms(120.0)
	(lab.find_child("BtnReplayAll", true, false) as Button).pressed.emit()
	var after: VfxEffect = lab.effect_for("otter_towel")
	assert_not_null(after)
	assert_ne(after, before)
	assert_almost_eq(after._age, 0.0, 0.0001)


func test_route_args_apply_initial_family_and_star() -> void:
	GameRouter.to_scene("debug_vfx", {"family": "fire", "star": 3})
	var lab: Control = await _open_lab()
	assert_eq(lab.route_args, {"family": "fire", "star": 3})
	assert_eq(GameRouter.pending_args, {}, "页面进入后参数已消费")
	assert_eq(lab.family(), "fire")
	assert_eq(lab.star(), 3)
	assert_eq(lab.visible_cells(), 3)
	assert_eq(lab.effect_count(), 3)
	for raw_id in _pool_ids():
		var uid := str(raw_id)
		var eff: VfxEffect = lab.effect_for(uid)
		if str(lab.cell_info(uid).get("family", "")) != "fire":
			assert_null(eff, "%s 非火格不建特效" % uid)
			continue
		assert_not_null(eff)
		assert_eq(str(eff.recipe.get("tier", "")), "tier3", "%s 按路由参数 3★ 起播" % uid)
		var base_recipe: Dictionary = VfxRecipe.load_recipe(str(lab.cell_info(uid)["vfx_id"]))
		var base_layers: Array = base_recipe.get("layers", [])
		assert_eq(eff.layers().size(), base_layers.size() + 1)


func test_back_button_returns_to_main_route() -> void:
	GameRouter.to_scene("main")
	GameRouter.to_scene("debug_vfx")
	var lab: Control = await _open_lab()
	assert_eq(lab.route_id(), "debug_vfx")
	var back_btn := lab.find_child("BtnBack", true, false) as Button
	assert_not_null(back_btn)
	back_btn.pressed.emit()
	assert_eq(GameRouter.current_route, "main", "返回按钮走 back() 回上一路由 main")
	assert_eq(GameRouter.history, [], "back 不应把 debug 又压回历史形成循环")


func test_direct_launch_back_falls_back_to_main() -> void:
	## 直接跑调试页场景（F6 / godot res://...tscn）没走路由：BaseScene 补记当前路由，back 回 main。
	var lab: Control = DEBUG_LAB.instantiate()
	add_child(lab)
	await get_tree().process_frame
	assert_eq(GameRouter.current_route, "debug_vfx")
	(lab.find_child("BtnBack", true, false) as Button).pressed.emit()
	assert_eq(GameRouter.current_route, "main")
	remove_child(lab)
	lab.free()
	await get_tree().process_frame


func test_leaving_tree_releases_effects_without_leaks() -> void:
	var lab: Control = DEBUG_LAB.instantiate()
	add_child(lab)
	await get_tree().process_frame
	assert_eq(lab.effect_count(), 24)
	var overlay := lab.find_child("VfxOverlay", true, false) as Node2D
	assert_not_null(overlay)
	assert_eq(overlay.get_child_count(), 24)
	remove_child(lab)
	assert_eq(lab.effect_count(), 0, "离开场景树时释放全部特效")
	assert_eq(overlay.get_child_count(), 0, "overlay 不残留特效节点")
	lab.free()
	await get_tree().process_frame
	assert_no_new_orphans("调试页退出后不应留下孤儿特效节点")
