extends GutTest

## 数据驱动的技能特效层：vfx_id 表、未知 id 回退、data/skills 的 vfx 字段可读。
## 只测能测的部分：表项存在、回退不崩、效果节点可构造且时长有界、事件坐标取法。
## 像素长什么样不在这里断言（headless 无渲染），留给手玩。

const CORE_VFX := ["slash_arc", "impact_burst", "heal_rise", "shield_ping"]
const EXTRA_VFX := ["yawn_puff", "belly_flop"]
## 由 SkillVfxTells / override 使用、不必出现在 skills/*.json 的 vfx 字段
const TELL_OR_OVERRIDE_VFX := ["dual_slash", "tell_row_pool", "tell_adj_link", "yawn_wave"]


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


func test_library_has_core_and_placeholder_fill_vfx_ids() -> void:
	for vfx_id in CORE_VFX:
		assert_true(VfxLibrary.has_vfx(vfx_id), "特效表缺少 %s" % vfx_id)
	for vfx_id in EXTRA_VFX:
		assert_true(VfxLibrary.has_vfx(vfx_id), "占位补齐特效缺少 %s" % vfx_id)
	assert_gte(VfxLibrary.all_ids().size(), CORE_VFX.size() + EXTRA_VFX.size())


func test_every_id_builds_a_self_drawing_effect_with_bounded_life() -> void:
	for vfx_id in VfxLibrary.all_ids():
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
	assert_eq(VfxLibrary.resolve_for_event("play_dead", ""), "belly_flop")


func test_catalog_exposes_skill_vfx_field() -> void:
	var catalog := _catalog()
	var def := catalog.get_skill("slide_bump")
	assert_false(def.is_empty(), "技能滑梯撞击应存在")
	assert_eq(str(def.get("vfx", "")), "slash_arc", "vfx 字段必须原样穿过 UnitCatalog")


func test_lean_skills_that_needed_placeholders_declare_vfx() -> void:
	var defs := _skill_defs()
	assert_eq(str(defs["yawn"].get("vfx", "")), "yawn_puff", "打哈欠应对齐侧旁哈欠气点")
	assert_eq(str(defs["play_dead"].get("vfx", "")), "belly_flop", "装死应对齐自身状态特效")
	assert_eq(str(defs["belly_burp"].get("vfx", "")), "belly_flop", "装死饱嗝同属自身装死形态")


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


func test_all_library_vfx_are_used_by_some_skill_or_tell() -> void:
	var defs := _skill_defs()
	var used := {}
	for skill_id in defs:
		var vfx_id := str(defs[skill_id].get("vfx", ""))
		if vfx_id != "":
			used[vfx_id] = true
	for vfx_id in TELL_OR_OVERRIDE_VFX:
		used[vfx_id] = true
	for vfx_id in SkillVfxTells.TELLS.values():
		if typeof(vfx_id) == TYPE_DICTIONARY and vfx_id.has("vfx"):
			used[str(vfx_id["vfx"])] = true
	for vfx_id in CORE_VFX:
		assert_true(used.has(vfx_id), "%s 没有任何技能用它，等于死代码" % vfx_id)
	for vfx_id in EXTRA_VFX:
		assert_true(used.has(vfx_id), "%s 没有任何技能用它，等于死代码" % vfx_id)
	for vfx_id in VfxLibrary.all_ids():
		assert_true(used.has(vfx_id), "%s 既无技能引用也无 tell/override，等于死代码" % vfx_id)


func test_skill_without_vfx_field_falls_back() -> void:
	## 所有 lean 技能都该写 vfx；回退用构造字典验证，不要故意漏该补的技能。
	var bare := {"id": "synthetic_bare_skill", "name": "无特效样例", "effects": []}
	assert_false(bare.has("vfx"))
	assert_eq(VfxLibrary.vfx_for_skill(bare), "", "无 vfx 字段时读不出 id")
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


func test_skill_endpoints_follow_effect_target_without_sim_fields() -> void:
	## 技能事件没有 target_side；表现层按 effects.target + 出手者推落点。
	var wet := {
		"id": "wet_towel",
		"vfx": "wet_slash",
		"effects":
		[
			{"type": "damage_enemy_front", "amount_from": "atk"},
			{"type": "leave_puddle", "target": "enemy_front"}
		]
	}
	var yawn := {
		"id": "yawn",
		"vfx": "yawn_puff",
		"effects": [{"type": "delay_action", "target": "enemy_front_same_column", "beats": 1}]
	}
	var play_dead := {
		"id": "play_dead",
		"vfx": "belly_flop",
		"effects": [{"type": "play_dead", "beats": 1, "revive_hp": 1, "once": true}]
	}
	var pos_of := func(side: int, slot: int) -> Vector2:
		return Vector2(side * 100 + slot * 10, side)

	var wet_pts := VfxPlayer.endpoints(
		{"type": "skill", "side": 0, "slot": 0, "skill_id": "wet_towel"}, pos_of, wet
	)
	assert_eq(wet_pts[0], Vector2(0, 0), "湿毛巾起点是出手者")
	assert_ne(wet_pts[0], wet_pts[1], "定向斩击不能起终点重合")
	assert_eq(wet_pts[1], Vector2(100, 1), "enemy_front 落在敌方前排首选格")

	var yawn_left := VfxPlayer.endpoints(
		{"type": "skill", "side": 0, "slot": 0, "skill_id": "yawn"}, pos_of, yawn
	)
	assert_eq(yawn_left[1], Vector2(100, 1), "同列：左列优先敌前左")
	var yawn_right := VfxPlayer.endpoints(
		{"type": "skill", "side": 0, "slot": 1, "skill_id": "yawn"}, pos_of, yawn
	)
	assert_eq(yawn_right[1], Vector2(110, 1), "同列：右列优先敌前右")

	var self_pts := VfxPlayer.endpoints(
		{"type": "skill", "side": 0, "slot": 2, "skill_id": "play_dead"}, pos_of, play_dead
	)
	assert_eq(self_pts[0], self_pts[1], "自身装死特效留在自己身上")
	assert_eq(self_pts[0], Vector2(20, 0))


func test_play_event_resolves_play_dead_via_unit_skill_vfx() -> void:
	var catalog := _catalog()
	var player := VfxPlayer.new()
	add_child_autofree(player)
	var panels: Array[PanelContainer] = []
	player.panel_provider = func(side: int, slot: int) -> Control:
		var panel := PanelContainer.new()
		panel.position = Vector2(side * 80, slot * 40)
		panel.size = Vector2(40, 40)
		panels.append(panel)
		return panel
	var effect := player.play_event(
		"play_dead", {"type": "play_dead", "side": 0, "slot": 1, "unit_id": "possum_flop"}, catalog
	)
	assert_not_null(effect, "装死独立事件也必须播特效")
	assert_eq(effect.kind, "belly_flop", "应按棋子技能数据的 vfx，而不是按角色名分支")
	for panel in panels:
		panel.free()
