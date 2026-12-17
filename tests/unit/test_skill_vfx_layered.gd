extends GutTest

## 池内技能分层表现：姿态/贴花覆盖、3★ 机制告诉、家族 vfx 可解析。


func _sched() -> FeedbackScheduler:
	return FeedbackScheduler.new()


func _find(cmds: Array, kind: String) -> Array:
	var out: Array = []
	for c in cmds:
		if str(c.get("kind", "")) == kind:
			out.append(c)
	return out


func test_pose_map_covers_all_pool_24_skills() -> void:
	var roster: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/roster/pool_24.json")
	)
	assert_true(typeof(roster) == TYPE_DICTIONARY)
	var units: Array = roster.get("units", [])
	assert_eq(units.size(), 24)
	var catalog := UnitCatalog.new()
	catalog.load_all()
	for unit_id in units:
		var unit: Dictionary = catalog.get_unit(str(unit_id))
		var skill_id := str(unit.get("skill_id", ""))
		assert_ne(skill_id, "", "%s 应有 skill_id" % unit_id)
		var entry := SkillPoseMap.entry_for(skill_id)
		assert_false(entry.is_empty(), "池内技能 %s 应有姿态/贴花映射" % skill_id)
		var skill: Dictionary = catalog.get_skill(skill_id)
		var vfx_id := str(skill.get("vfx", ""))
		assert_ne(vfx_id, "", "池内技能 %s 应声明 vfx" % skill_id)
		assert_true(VfxLibrary.has_vfx(vfx_id), "%s 的 vfx=%s 必须在库里" % [skill_id, vfx_id])


func test_scheduler_emits_pose_and_decal_for_pool_skills() -> void:
	var cmds := _sched().schedule(
		[{"type": "skill", "side": 0, "slot": 1, "skill_id": "yawn", "unit_id": "snore_cotton"}],
		{"skill_names": {"yawn": "打哈欠"}, "speed": 1.0}
	)
	assert_eq(_find(cmds, "pose").size(), 1)
	assert_eq(str(_find(cmds, "pose")[0].get("pose", "")), "yawn")
	assert_eq(_find(cmds, "decal").size(), 1)
	assert_eq(str(_find(cmds, "decal")[0].get("decal", "")), "yawn_cloud")
	var chorus := _sched().schedule(
		[
			{
				"type": "skill",
				"side": 0,
				"slot": 0,
				"skill_id": "chorus_distract",
				"unit_id": "sparrow_chorus"
			}
		],
		{"skill_names": {"chorus_distract": "合唱干扰"}, "speed": 1.0}
	)
	assert_eq(str(_find(chorus, "pose")[0].get("pose", "")), "sing")
	assert_eq(str(_find(chorus, "decal")[0].get("decal", "")), "notes")


func test_star3_yawn_emits_row_pool_tell_and_target_glow() -> void:
	var cmds := _sched().schedule(
		[{"type": "skill", "side": 0, "slot": 0, "skill_id": "yawn", "star": 3}],
		{"skill_names": {"yawn": "打哈欠"}, "speed": 1.0, "caster_stars": {"0:0": 3}}
	)
	var tells := _find(cmds, "vfx_tell")
	assert_gte(tells.size(), 1, "3★ 哈欠应有范围池告诉")
	assert_eq(str(tells[0].get("vfx", "")), "tell_row_pool")
	assert_eq(str(tells[0].get("tell", "")), "row_pool")
	assert_gte(_find(cmds, "target_glow").size(), 2, "前排两格应高亮")


func test_star1_yawn_has_no_tell() -> void:
	var cmds := _sched().schedule(
		[{"type": "skill", "side": 0, "slot": 0, "skill_id": "yawn", "star": 1}],
		{"skill_names": {"yawn": "打哈欠"}, "speed": 1.0, "caster_stars": {"0:0": 1}}
	)
	assert_eq(_find(cmds, "vfx_tell").size(), 0, "1★ 不该有机制告诉")


func test_star3_wet_towel_adds_second_swing_tell_without_replacing_main() -> void:
	## 新主特效（skill_wet_towel 斜向水弧）不被旧 dual_slash 整体顶掉：
	## 3★ 改成在主特效之外再叠一道 dual_slash 当第二刀。
	assert_eq(SkillVfxTells.override_vfx("wet_towel", 3), "", "不再换主特效")
	assert_eq(SkillVfxTells.override_vfx("wet_towel", 2), "")
	assert_eq(SkillVfxTells.override_vfx("yawn", 3), "", "哈欠用附加 tell，不换主特效")
	var cmds := _sched().schedule(
		[{"type": "skill", "side": 0, "slot": 0, "skill_id": "wet_towel", "star": 3}],
		{"skill_names": {"wet_towel": "湿毛巾"}, "speed": 1.0, "caster_stars": {"0:0": 3}}
	)
	var tells := _find(cmds, "vfx_tell")
	assert_gte(tells.size(), 1, "3★ 湿毛巾要叠第二刀")
	assert_eq(str(tells[0].get("vfx", "")), "dual_slash", "第二刀用旧 dual_slash 配方")
	assert_eq(str(tells[0].get("tell", "")), "dual_arc")
	assert_eq(int(tells[0].get("target_side", -1)), 1, "第二刀仍打敌方前排")
	assert_gte(_find(cmds, "target_glow").size(), 1, "目标格要闪一下")


func test_star3_lay_flat_emits_adj_link_tells() -> void:
	var cmds := _sched().schedule(
		[{"type": "skill", "side": 0, "slot": 2, "skill_id": "lay_flat", "star": 3}],
		{"skill_names": {"lay_flat": "无为而治"}, "speed": 1.0, "caster_stars": {"0:2": 3}}
	)
	var tells := _find(cmds, "vfx_tell")
	assert_gte(tells.size(), 1, "3★ 躺平应有邻格连线")
	assert_eq(str(tells[0].get("tell", "")), "adj_link")


func test_family_recipes_load_for_new_layer_kinds() -> void:
	VfxRecipe.clear_cache()
	for vfx_id in [
		"skill_wet_towel",
		"skill_curse_envy",
		"skill_lay_flat",
		"dual_slash",
		"link_beam",
		"tell_row_pool"
	]:
		assert_true(VfxRecipe.has_recipe(vfx_id), "%s 应有配方文件" % vfx_id)
		var recipe := VfxRecipe.load_recipe(vfx_id)
		assert_false(recipe.is_empty(), "%s 配方应能加载" % vfx_id)
		var effect := VfxLibrary.make(vfx_id, Vector2(0, 0), Vector2(40, 20), Vector2(40, 20), 3)
		assert_eq(effect.kind, vfx_id)
		assert_gt(effect.layers().size(), 0, "%s 应生成层节点" % vfx_id)
		effect.free()


func test_combat_families_use_semantic_shapes_not_generic_rays() -> void:
	## 各大类主导图元必须可辨：治疗=十字、合唱=音符、哈欠=云、湿毛巾=水滴、诅咒=折线、重击=厚楔。
	VfxRecipe.clear_cache()
	var expect := {
		"heal_rise": "plus",
		"skill_chorus_distract": "note",
		"skill_yawn": "cloud",
		"skill_wet_towel": "droplet",
		"skill_curse_envy": "bolt",
		"impact_burst": "wedge",
		"shield_ping": "dome",
		"link_beam": "link",
	}
	for vfx_id in expect.keys():
		var recipe := VfxRecipe.load_recipe(str(vfx_id))
		assert_false(recipe.is_empty(), "%s 应能加载" % vfx_id)
		var kinds: Array = []
		for layer in recipe.get("layers", []):
			kinds.append(str(layer.get("kind", "")))
		assert_true(
			kinds.has(str(expect[vfx_id])), "%s 应含语义层 %s，实际 %s" % [vfx_id, expect[vfx_id], kinds]
		)
		assert_false(
			str(expect[vfx_id]) != "wedge" and kinds.has("burst"),
			"%s 不该再用细星芒 burst 主导：%s" % [vfx_id, kinds]
		)


func test_decal_art_has_curse_and_sand() -> void:
	assert_true(DecalArt.has_art("curse_mark"))
	assert_true(DecalArt.has_art("sand"))
	assert_not_null(DecalArt.image_for("curse_mark"))
	assert_not_null(DecalArt.image_for("sand"))
