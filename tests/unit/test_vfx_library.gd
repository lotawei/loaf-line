extends GutTest

## 数据驱动的技能特效层：vfx_id 表、未知 id 回退、data/skills 的 vfx 字段可读。
## 只测能测的部分：表项存在、回退不崩、效果节点可构造且时长有界、事件坐标取法。
## 像素长什么样不在这里断言（headless 无渲染），留给手玩。

const FOUR_VFX := ["slash_arc", "impact_burst", "heal_rise", "shield_ping"]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _skill_defs() -> Dictionary:
	var out := {}
	var dir := DirAccess.open("res://data/skills")
	if dir == null:
		return out
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var parsed: Variant = JSON.parse_string(
				FileAccess.get_file_as_string("res://data/skills/%s" % file_name)
			)
			if typeof(parsed) == TYPE_DICTIONARY and parsed.has("id"):
				out[str(parsed["id"])] = parsed
		file_name = dir.get_next()
	dir.list_dir_end()
	return out


func test_library_has_the_four_declared_vfx_ids() -> void:
	for vfx_id in FOUR_VFX:
		assert_true(VfxLibrary.has_vfx(vfx_id), "特效表缺少 %s" % vfx_id)
	assert_eq(VfxLibrary.all_ids().size(), FOUR_VFX.size())


func test_every_id_builds_a_self_drawing_effect_with_bounded_life() -> void:
	for vfx_id in FOUR_VFX:
		var effect := VfxLibrary.make(vfx_id, Vector2(10, 10), Vector2(60, 40))
		assert_not_null(effect, "%s 应能构造节点" % vfx_id)
		assert_true(effect is VfxEffect, "%s 应是程序化绘制的 Node2D" % vfx_id)
		assert_eq(effect.kind, vfx_id)
		assert_gt(effect.life_sec(), 0.0, "%s 时长必须为正" % vfx_id)
		assert_lt(effect.life_sec(), 2.0, "%s 不该赖在屏幕上" % vfx_id)
		effect.free()


func test_unknown_id_falls_back_without_error() -> void:
	assert_false(VfxLibrary.has_vfx("bogus_vfx"))
	assert_eq(VfxLibrary.resolve("bogus_vfx"), VfxLibrary.DEFAULT_VFX)
	var effect := VfxLibrary.make("bogus_vfx", Vector2.ZERO, Vector2(40, 0))
	assert_not_null(effect, "未知 id 必须回退到默认特效，而不是 null")
	assert_true(VfxLibrary.has_vfx(effect.kind), "回退目标本身必须在表里")
	effect.free()


func test_empty_id_falls_back() -> void:
	assert_eq(VfxLibrary.resolve(""), VfxLibrary.DEFAULT_VFX)


func test_event_defaults_are_attack_slash_and_hit_burst() -> void:
	assert_eq(VfxLibrary.resolve_for_event("basic_attack", ""), "slash_arc")
	assert_eq(VfxLibrary.resolve_for_event("hit", ""), "impact_burst")
	assert_eq(VfxLibrary.resolve_for_event("skill", ""), VfxLibrary.DEFAULT_VFX)
	assert_eq(VfxLibrary.resolve_for_event("basic_attack", "shield_ping"), "shield_ping")


func test_catalog_exposes_skill_vfx_field() -> void:
	var catalog := _catalog()
	var def := catalog.get_skill("slide_bump")
	assert_false(def.is_empty(), "技能滑梯撞击应存在")
	assert_eq(str(def.get("vfx", "")), "slash_arc", "vfx 字段必须原样穿过 UnitCatalog")


func test_every_declared_skill_vfx_id_exists_in_library() -> void:
	var defs := _skill_defs()
	assert_gt(defs.size(), 10, "技能表应被读到")
	var declared := 0
	for skill_id in defs:
		var vfx_id := str(defs[skill_id].get("vfx", ""))
		if vfx_id == "":
			continue
		declared += 1
		assert_true(VfxLibrary.has_vfx(vfx_id), "%s 声明了表里没有的 vfx: %s" % [skill_id, vfx_id])
	assert_gt(declared, 0, "至少要有技能声明 vfx，否则等于没接数据")


func test_all_four_vfx_are_used_by_some_skill() -> void:
	var defs := _skill_defs()
	var used := {}
	for skill_id in defs:
		var vfx_id := str(defs[skill_id].get("vfx", ""))
		if vfx_id != "":
			used[vfx_id] = true
	for vfx_id in FOUR_VFX:
		assert_true(used.has(vfx_id), "%s 没有任何技能用它，等于死代码" % vfx_id)


func test_skill_without_vfx_field_falls_back() -> void:
	var defs := _skill_defs()
	var bare := ""
	for skill_id in defs:
		if not defs[skill_id].has("vfx"):
			bare = skill_id
			break
	assert_ne(bare, "", "至少留一个技能不写 vfx 来验证回退")
	assert_eq(VfxLibrary.vfx_for_skill(defs[bare]), "", "无 vfx 字段时读不出 id")
	assert_true(VfxLibrary.has_vfx(VfxLibrary.resolve_for_event("skill", "")), "没有 vfx 也要有特效")
	assert_true(VfxLibrary.has_vfx(VfxLibrary.resolve_for_event("skill", "nope")), "未知 vfx 也要有回退")


func test_player_endpoints_follow_event_target() -> void:
	var ev := {"type": "basic_attack", "side": 0, "slot": 1, "target_side": 1, "target_slot": 2}
	var pos_of := func(side: int, slot: int) -> Vector2: return Vector2(side * 100 + slot, 0)
	var pts := VfxPlayer.endpoints(ev, pos_of)
	assert_eq(pts.size(), 2)
	assert_eq(pts[0], Vector2(1, 0), "起点取攻击者")
	assert_eq(pts[1], Vector2(102, 0), "终点取受击者")


func test_player_endpoints_for_hit_use_the_hit_point_twice() -> void:
	var ev := {"type": "hit", "side": 0, "slot": 2}
	var pos_of := func(side: int, slot: int) -> Vector2: return Vector2(slot, side)
	var pts := VfxPlayer.endpoints(ev, pos_of)
	assert_eq(pts.size(), 2)
	assert_eq(pts[0], pts[1], "命中点特效起点终点是同一个点")


func test_player_endpoints_survive_missing_provider() -> void:
	var pts := VfxPlayer.endpoints({"type": "hit", "side": 0, "slot": 0}, Callable())
	assert_eq(pts.size(), 2)
	assert_eq(pts[0], Vector2.ZERO)
	assert_eq(pts[1], Vector2.ZERO)
	var null_pts := VfxPlayer.endpoints({}, Callable())
	assert_eq(null_pts.size(), 2, "空事件也不许崩")
