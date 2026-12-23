extends GutTest

## view/unit_rig_anim.gd（从 view/unit_rig.gd 迁出的动画表校验 / 编译缓存 / 关键帧求值纯函数块）直测 +
## UnitRig 同名薄委托 / 常量别名契约。evaluate 输出与拆分前逐字段一致（原 test_unit_rig*.gd 断言不改）。

const RIG_SCRIPT := preload("res://view/unit_rig.gd")
const ANIM_SCRIPT := preload("res://view/unit_rig_anim.gd")
const RIG_UNITS := ["otter_towel", "corgi_wiggle", "snore_cotton", "whale_float"]
const STATES := ["idle", "attack", "skill", "hit", "faint"]


func test_is_valid_anim_rejects_bad_tables_and_accepts_good() -> void:
	for unit_id in RIG_UNITS:
		var data := UnitRigAnim.anim_data(unit_id)
		assert_eq(str(data.get("schema", "")), "unit_anim/1", "%s schema" % unit_id)
		assert_true(UnitRigAnim.is_valid_anim(unit_id, data), "%s 好表接受" % unit_id)
	assert_false(UnitRigAnim.is_valid_anim("otter_towel", {}), "空表拒收")
	assert_false(UnitRigAnim.is_valid_anim("otter_towel", "not a dict"), "非字典拒收")
	assert_false(UnitRigAnim.is_valid_anim("alpaca_scarf", {}), "无 meta 单位拒收")
	var bad_schema: Dictionary = UnitRigAnim.anim_data("otter_towel")
	bad_schema["schema"] = "unit_anim/2"
	assert_false(UnitRigAnim.is_valid_anim("otter_towel", bad_schema), "schema 不符拒收")
	var bad_id: Dictionary = UnitRigAnim.anim_data("otter_towel")
	bad_id["id"] = "corgi_wiggle"
	assert_false(UnitRigAnim.is_valid_anim("otter_towel", bad_id), "id 不符拒收")
	var bad_part: Dictionary = UnitRigAnim.anim_data("otter_towel")
	(bad_part["rig"]["parts"] as Dictionary)["ghost_part"] = {"parent": "root", "pivot": [0, 0]}
	assert_false(UnitRigAnim.is_valid_anim("otter_towel", bad_part), "未知部件拒收")
	var bad_track: Dictionary = UnitRigAnim.anim_data("otter_towel")
	(bad_track["states"]["idle"]["tracks"] as Dictionary)["ghost_part"] = [{"t": 0.0, "rot": 0.0}]
	assert_false(UnitRigAnim.is_valid_anim("otter_towel", bad_track), "轨道引用未知部件拒收")
	var bad_ease: Dictionary = UnitRigAnim.anim_data("corgi_wiggle")
	var idle_tracks: Dictionary = bad_ease["states"]["idle"]["tracks"]
	var first_key: String = str(idle_tracks.keys()[0])
	(idle_tracks[first_key] as Array)[1]["ease"] = "bogus_ease"
	assert_false(UnitRigAnim.is_valid_anim("corgi_wiggle", bad_ease), "未知 ease 拒收")


func test_ease_value_boundaries_for_all_named_eases() -> void:
	assert_eq(UnitRigAnim.EASE_NAMES.size(), 10, "ease 闭集 10 种")
	for ez in UnitRigAnim.EASE_NAMES:
		assert_almost_eq(UnitRigAnim.ease_value(ez, 0.0), 0.0, 0.0001, "%s 起点 0" % ez)
		if ez == "hold":
			assert_eq(UnitRigAnim.ease_value(ez, 0.5), 0.0, "hold 恒 0")
			continue
		assert_almost_eq(UnitRigAnim.ease_value(ez, 1.0), 1.0, 0.0001, "%s 终点 1" % ez)
		if ez != "back_out":
			var mid := UnitRigAnim.ease_value(ez, 0.5)
			assert_true(mid > 0.0 and mid < 1.0, "%s 中点 (0,1)" % ez)
		assert_eq(UnitRigAnim.ease_value(ez, -1.0), UnitRigAnim.ease_value(ez, 0.0), "%s 下界夹取" % ez)
		assert_eq(UnitRigAnim.ease_value(ez, 2.0), UnitRigAnim.ease_value(ez, 1.0), "%s 上界夹取" % ez)
	assert_gt(UnitRigAnim.ease_value("back_out", 0.7), 1.0, "back_out 过冲")
	assert_eq(UnitRigAnim.ease_value("unknown_ease", 0.3), 0.3, "未知 ease 回落 linear")
	assert_almost_eq(UnitRigAnim.ease_value("in_quad", 0.4), 0.16, 0.0001, "in_quad = q²")
	assert_almost_eq(
		UnitRigAnim.ease_value("out_cubic", 0.4), 1.0 - pow(0.6, 3), 0.0001, "out_cubic"
	)
	assert_almost_eq(UnitRigAnim.ease_value("in_out_quad", 0.25), 0.125, 0.0001, "in_out_quad 前半")
	assert_almost_eq(UnitRigAnim.ease_value("in_out_quad", 0.75), 0.875, 0.0001, "in_out_quad 后半")


func test_evaluate_matches_unit_rig_delegates_across_states() -> void:
	for unit_id in RIG_UNITS:
		for st in STATES:
			for t in [0.0, 90.0, 340.0, 9999.0]:
				var a := UnitRigAnim.evaluate(unit_id, st, t)
				var b := UnitRig.evaluate(unit_id, st, t)
				assert_eq(a, b, "%s/%s@%d 委托输出逐字段一致" % [unit_id, st, int(t)])
				assert_false(a.is_empty(), "%s/%s 有输出" % [unit_id, st])
				assert_true(a.has("parts") and a.has("order") and a.has("is_rest"), "字段契约")
	assert_eq(UnitRigAnim.evaluate("alpaca_scarf", "idle", 0.0), {}, "无 anim 单位返回空")
	assert_eq(UnitRigAnim.evaluate("otter_towel", "nope", 0.0), {}, "未知状态返回空")
	# 具体姿态基线：与拆分前 evaluate 一致（corgi skill@340 / otter attack@200）
	var corgi := UnitRigAnim.evaluate("corgi_wiggle", "skill", 340.0)
	assert_eq(str(corgi["state"]), "", "state 字段沿用原格式")
	assert_almost_eq(
		float(corgi["duration"]),
		float(UnitRig.anim_data("corgi_wiggle")["states"]["skill"]["duration_ms"]),
		0.001,
		"duration 保留"
	)
	var otter := UnitRigAnim.evaluate("otter_towel", "attack", 200.0)
	assert_eq(
		otter, UnitRig.evaluate("otter_towel", "attack", 200.0), "otter attack@200 与 UnitRig 同源"
	)
	assert_false(bool(otter["is_rest"]), "otter attack@200 非 rest")


func test_compiled_cache_reuses_compiled_dictionary() -> void:
	var c1: Variant = UnitRigAnim.compiled_for("corgi_wiggle")
	var c2: Variant = UnitRigAnim.compiled_for("corgi_wiggle")
	assert_not_null(c1, "corgi_wiggle 已编译")
	assert_true(is_same(c1, c2), "同 id 命中缓存返回同一字典")
	assert_true(UnitRigAnim._cache.has("corgi_wiggle"), "缓存表按 unit_id 记")
	assert_null(UnitRigAnim.compiled_for("alpaca_scarf"), "缺失动画返回 null")
	assert_true(UnitRigAnim._cache.has("alpaca_scarf"), "缺失也缓存（不反复读盘）")
	assert_null(UnitRigAnim.compiled_for(""), "空 id 返回 null")
	var comp: Dictionary = c1
	assert_true(comp.has("root_pivot") and comp.has("composite") and comp.has("parts"), "编译结构顶层")
	assert_eq((comp["states"] as Dictionary).size(), 5, "五态齐全")
	assert_eq((comp["order"] as Array).size(), (comp["parts"] as Dictionary).size(), "order 覆盖全部部件")
	assert_eq(
		str(UnitRigAnim.compile_data("corgi_wiggle")["states"].keys()),
		str(comp["states"].keys()),
		"compile_data 未走缓存同结构"
	)


func test_delegates_and_constant_aliases_same_source() -> void:
	var rig: Script = RIG_SCRIPT
	var anim: Script = ANIM_SCRIPT
	var rig_names: Array = []
	for m in rig.get_script_method_list():
		rig_names.append(str(m.get("name", "")))
	var anim_names: Array = []
	for m in anim.get_script_method_list():
		anim_names.append(str(m.get("name", "")))
	var pairs := {
		"has_anim": "has_anim",
		"anim_data": "anim_data",
		"is_valid_anim": "is_valid_anim",
		"ease_value": "ease_value",
		"evaluate": "evaluate",
		"_state_valid": "state_valid",
		"_vec2_valid": "vec2_valid",
		"_compiled_for": "compiled_for",
		"_compile": "compile_data",
		"_compile_track": "compile_track",
		"_time_in_state": "time_in_state",
		"_eval_compiled": "eval_compiled",
		"_is_rest_local": "is_rest_local",
		"_resolve_part": "resolve_part",
		"_local_xform": "local_xform",
		"_sample_track": "sample_track",
		"_eval_float": "eval_float",
		"_eval_vec2": "eval_vec2",
	}
	for rig_name in pairs.keys():
		assert_true(rig_names.has(rig_name), "UnitRig.%s 薄委托仍在" % rig_name)
		assert_true(anim_names.has(str(pairs[rig_name])), "UnitRigAnim.%s 为迁出实现" % pairs[rig_name])
	assert_eq(UnitRig.ANIM_DIR, UnitRigAnim.ANIM_DIR, "ANIM_DIR 别名")
	assert_eq(UnitRig.SCHEMA, UnitRigAnim.SCHEMA, "SCHEMA 别名")
	assert_eq(UnitRig.CHANNELS, UnitRigAnim.CHANNELS, "CHANNELS 别名")
	assert_eq(UnitRig.EASE_NAMES, UnitRigAnim.EASE_NAMES, "EASE_NAMES 别名")
	assert_eq(UnitRig.EPS, UnitRigAnim.EPS, "EPS 别名")
	assert_eq(UnitRig.STATES, UnitRigAnim.STATES, "STATES 同值")
	assert_true(
		UnitRigAnim.eval_float([[0.0, 2.0, "linear"], [100.0, 4.0, "linear"]], 50.0, 0.0) == 3.0,
		"eval_float 委托可达"
	)
	assert_eq(UnitRigAnim.vec2_valid([1, 2]), true, "vec2_valid 好值")
	assert_false(UnitRigAnim.vec2_valid([1]), "vec2_valid 短数组拒收")
	assert_eq(UnitRigAnim.compile_track([]), {}, "compile_track 空表")
	var kfs := UnitRigAnim.compile_track([{"t": 0.0, "rot": 0.0}, {"t": 100.0, "rot": 10.0}])
	assert_true(kfs.has("rot") and (kfs["rot"] as Array).size() == 2, "compile_track rot 两帧")


func test_unit_rig_anim_source_contract() -> void:
	var rig_text := FileAccess.get_file_as_string("res://view/unit_rig.gd")
	var rig_lines := rig_text.split("\n").size() - 1
	assert_lte(rig_lines, 400, "view/unit_rig.gd ≤400 行（实得 %d）" % rig_lines)
	var anim_text := FileAccess.get_file_as_string("res://view/unit_rig_anim.gd")
	assert_true(anim_text.find("class_name UnitRigAnim") >= 0, "class_name 仍是 UnitRigAnim")
	assert_true(anim_text.find("UnitRig.") < 0, "helper 不反向引用 UnitRig")
	assert_true(rig_text.find("UnitRigAnim.") >= 0, "UnitRig 单向前向引用 UnitRigAnim")
	assert_true(rig_text.find("func attach(sprite: TextureRect") >= 0, "attach 节点接入留在 UnitRig")
	assert_true(rig_text.find("func _draw() -> void:") >= 0, "_draw 绘制留在 UnitRig")
	assert_true(rig_text.find("static var _cache") < 0, "编译缓存在 helper 不在 UnitRig")
