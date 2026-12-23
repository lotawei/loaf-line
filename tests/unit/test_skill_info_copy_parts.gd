extends GutTest

## view/skill_info_copy.gd 拆出 SkillInfoCopyData（静态表常量）与 SkillInfoCopyParts
## （_effect_phrase / leader_stage_*）后的直测 + 薄委托 / 源码契约。
## 文案、字段、表内容与拆分前逐字节一致：不改 data/skills|items|leaders、不改渲染/规则/数值/RNG。

const SRC := "res://view/skill_info_copy.gd"
const DATA_SRC := "res://view/skill_info_copy_data.gd"
const PARTS_SRC := "res://view/skill_info_copy_parts.gd"
const MAX_MAIN_LINES := 420


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _lines(path: String) -> int:
	return FileAccess.get_file_as_string(path).split("\n").size()


func test_const_aliases_share_source_tables() -> void:
	assert_eq(SkillInfoCopy.LEAN_SKILL.size(), 24, "LEAN_SKILL 覆盖 24 只池内棋子")
	assert_true(SkillInfoCopy.LEAN_SKILL == SkillInfoCopyData.LEAN_SKILL, "LEAN_SKILL 别名与数据表同源")
	assert_true(
		SkillInfoCopy.ITEM_SUMMARY_COPY == SkillInfoCopyData.ITEM_SUMMARY_COPY,
		"ITEM_SUMMARY_COPY 别名与数据表同源"
	)
	assert_true(SkillInfoCopy.TRIGGER_KEY == SkillInfoCopyData.TRIGGER_KEY, "TRIGGER_KEY 别名与数据表同源")
	assert_eq(
		str(SkillInfoCopy.LEAN_SKILL["otter_towel"]["body"]),
		str(SkillInfoCopyData.LEAN_SKILL["otter_towel"]["body"]),
		"别名读到同一段原文"
	)
	assert_eq(str(SkillInfoCopy.TRIGGER_KEY["as_action"]), "enum.trigger.as_action")


func test_build_baseline_byte_equal() -> void:
	var catalog := _catalog()
	var snore := SkillInfoCopy.build(catalog, "snore_cotton", 1, {})
	assert_eq(str(snore.get("name", "")), "呼噜棉棉")
	assert_eq(str(snore.get("skill_name", "")), "打哈欠")
	assert_eq(str(snore.get("skill_trigger", "")), "普攻之后")
	assert_eq(str(snore.get("skill_body", "")), "普攻之后打个哈欠，让对面同列前排的一只犯困 1 拍：它下一拍跳过行动。")
	assert_eq(str(snore.get("star3", "")), "哈欠传给对面前排整排；自己获得 1 点护盾。")
	assert_eq(int(snore.get("atk", -1)), 2)
	assert_eq(int(snore.get("hp", -1)), 5)
	assert_false(bool(snore.get("star3_pending", true)))
	assert_eq((snore.get("habits", []) as Array).size(), 2)
	assert_eq(
		str(((snore.get("habits", []) as Array)[0] as Dictionary).get("tier2", "")),
		"2 件：行动后打哈欠，让对面相邻一只犯困 1 拍"
	)
	var otter := SkillInfoCopy.build(catalog, "otter_towel", 3, {})
	assert_eq(int(otter.get("atk", -1)), 8)
	assert_eq(int(otter.get("hp", -1)), 21)
	assert_eq(str(otter.get("skill_body", "")), "轮到自己出手时甩湿毛巾，对对面前排一只造成等于自身攻击的伤害，并在那里留下水洼。当前伤害 8。")
	assert_eq(str(otter.get("star3", "")), "毛巾来回甩两次（两次都按自身攻击），再给自己减伤 1，持续 1 拍。")
	var capy := SkillInfoCopy.build(catalog, "capybara_drift", 1, {})
	assert_eq(str(capy.get("skill_name", "")), "和光同尘")
	assert_eq(
		str(capy.get("skill_body", "")),
		"攻击改成全场存活平均值（向下取整，至少 1），进入 2 拍「和光同尘」：不可被单体选中，横排与全体仍能命中；只剩自己时 +1 护盾。"
	)
	assert_eq(str(capy.get("star3", "")), "「和光同尘」延长到 3 拍，平均后再给自己 +1 护盾。")
	assert_eq(str(capy.get("rarity_label", "")), "少见")
	assert_eq(str(capy.get("row_label", "")), "后")


func test_build_item_and_habit_tier2_baseline() -> void:
	var item := SkillInfoCopy.build_item("bow", 2)
	assert_eq(str(item.get("item_name", "")), "蝴蝶结")
	assert_eq(str(item.get("item_summary", "")), "摇尾巴多吸一次（同一击再按一半吸一轮）。柯基摇摇。")
	assert_eq(str(item.get("item_cost", "")), "柯基自己多扛一份伤害")
	assert_eq(int(item.get("price", -1)), 2)
	assert_eq(str(item.get("skill_body", "")), str(item.get("item_summary", "")))
	var habit: Dictionary = _catalog().get_habit("fluffy")
	assert_eq(SkillInfoCopy.habit_tier2_text(habit), "2 件：被打中时掉一团毛，替相邻队友挡 1 点伤害")


func test_effect_phrase_categories_and_thin_delegate() -> void:
	var cases: Array = [
		[{"type": "heal_lowest_ally", "amount": 2}, 5, "给生命最低的队友治疗 2"],
		[{"type": "damage_enemy_front", "amount_from": "atk"}, 5, "对对面前排造成 5 点伤害"],
		[
			{"type": "lay_flat", "beats": 3, "damage_reduce": 1, "ally_shield": 2},
			5,
			"躺平 3 拍：跳过行动、受伤 −1，并给相邻友军各 +2 护盾"
		],
		[
			{"type": "sacrifice_shield", "pct": 0.3, "bonus_shield": 2},
			5,
			"抽最近友军当前生命的 30%，换成等量护盾再 +2"
		],
		[
			{"type": "fortune", "heavy_pct": 0.4, "bless_mult": 2, "curse_mult": 1.5},
			5,
			"单次伤害达最大生命 40% 算重击：第 1 次先加 2 倍护盾，第 2 次伤害 +50%，福祸交替"
		],
		[{"type": "unknown_effect_type"}, 5, "unknown_effect_type"],
	]
	for c in cases:
		var eff: Dictionary = c[0]
		var atk := int(c[1])
		var expected := str(c[2])
		assert_eq(SkillInfoCopyParts.effect_phrase(eff, atk), expected, str(eff.get("type", "")))
		assert_eq(
			SkillInfoCopy._effect_phrase(eff, atk),
			SkillInfoCopyParts.effect_phrase(eff, atk),
			"薄委托与 helper 同源：%s" % str(eff.get("type", ""))
		)


func test_leader_stage_rows_and_tooltip_thin_delegates() -> void:
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	var park: Dictionary = leaders.get_leader("park_ranger")
	var rows := SkillInfoCopy.leader_stage_rows(park)
	assert_eq(rows.size(), 3)
	assert_eq(
		rows,
		[
			"第1回合 省去热身：后排辅助技能（摇尾巴、望风、合唱）第一拍就准备好，不用热身。",
			"第3回合 巡护辅助：开场我方后排辅助棋子（摇尾巴、望风、合唱）各 +1 护盾。",
			"第5回合 整排巡护：开场我方后排三格各 +1 护盾。",
		]
	)
	assert_eq(SkillInfoCopy.leader_stage_rows(park), SkillInfoCopyParts.leader_stage_rows(park))
	assert_eq(SkillInfoCopy.leader_stage_line(park), "阶段：第1回合 省去热身 · 第3回合 巡护辅助 · 第5回合 整排巡护")
	assert_eq(SkillInfoCopy.leader_stage_line(park), SkillInfoCopyParts.leader_stage_line(park))
	var warm: Dictionary = leaders.get_leader("warm_pad_keeper")
	assert_eq(
		SkillInfoCopy.leader_stage_tooltip(warm), "\n".join(SkillInfoCopy.leader_stage_rows(warm))
	)
	assert_eq(
		SkillInfoCopy.leader_stage_tooltip(warm), SkillInfoCopyParts.leader_stage_tooltip(warm)
	)
	assert_eq(SkillInfoCopy.leader_stage_rows({}), [] as Array[String], "空定义回空，不崩")


func test_source_contract_sizes_and_no_reverse_refs() -> void:
	var main_src := FileAccess.get_file_as_string(SRC)
	var data_src := FileAccess.get_file_as_string(DATA_SRC)
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	assert_lte(_lines(SRC), MAX_MAIN_LINES, "skill_info_copy.gd ≤420 行")
	assert_true(main_src.contains("const LEAN_SKILL := SkillInfoCopyData.LEAN_SKILL"), "保留同名常量别名")
	assert_true(
		main_src.contains("SkillInfoCopyParts.effect_phrase(eff, atk)"), "保留 _effect_phrase 薄委托"
	)
	assert_false(data_src.contains("SkillInfoCopy."), "数据表不反向引用 SkillInfoCopy")
	assert_false(parts_src.contains("SkillInfoCopy."), "parts 不反向引用 SkillInfoCopy")
	assert_false(
		data_src.contains("SkillInfoCopyParts") or parts_src.contains("SkillInfoCopyData"),
		"两个 helper 互不依赖"
	)
	assert_true(parts_src.contains("static func effect_phrase("), "parts 提供 effect_phrase")
	assert_true(parts_src.contains("static func leader_stage_rows("), "parts 提供 leader_stage_rows")
