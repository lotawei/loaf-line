extends GutTest

## 国际化：数据内容文本接线二期（叙事 / 带队人阶段 / 引导步骤 / 枚举标签 + 缺译扫描）。
## 约定（docs/design/i18n.md §4.8）：
##   story.<ending_<outcome>_<leader_id>>.main|sub / story.lesson_<outcome>.text /
##   story.habit_card_<habit_id>.title|line / story.bond_bonus_<habit_id>.text /
##   story.intro_<leader_id>.line_<i> / story.beat_round_open_<key>|beat_match_point|
##   beat_losing_streak_<losses>|beat_star3.speaker|line /
##   leaders.<leader_id>.stage<N>_name|text / tutorial.<step_id>|battle.<stage>.kicker|text|hint。
## zh_CN 逐字回退原文；注入 en_US 覆写后英文、缺译逐字段回退、不产生 missing_keys。

const EN_TABLE := {
	"settle.caption": "This round",
	"settle.quote": '"{text}"',
	"settle.habit_card": "Habit Card · {title}",
	"settle.bond_bonus": "Bond Bonus · {name}: {text}",
	"leader.title": "Leaders",
	"leader.back": "Back",
	"leader.go": "Go",
	"leader.continue": "Continue",
	"leader.starter": "Starter: {name}",
	"leader.stage_line": "Stages: {list}",
	"leader.stage_line_join": " · ",
	"leader.stage_line_item": "R{round} {name}",
	"leader.stage_tooltip_item": "R{round} {name}: {text}",
	"tutorial.skip": "Skip",
	"tutorial.skip_tooltip": "Skip tutorial",
	"enum.rarity.common": "Common",
	"enum.rarity.uncommon": "Uncommon",
	"enum.rarity.rare": "Rare",
	"enum.row.front": "Front",
	"enum.row.mid": "Back Mid",
	"enum.row.back": "Back",
	"enum.trigger.as_action": "On own turn",
}

const EN_CONTENT := {
	"habits": {"laoyoutiao": {"name": "Old Hand"}},
	"story":
	{
		"ending_run_clear_bath_lifeguard":
		{"main": "The water receded, and you stood.", "sub": "Lifeguard: calm wins."},
		"ending_run_over_bath_lifeguard": {"main": "The pool cooled."},
		"lesson_run_clear": {"text": "Lesson: steady steps."},
		"habit_card_nap": {"title": "Neat Naps", "line": "Yawns spread."},
		"bond_bonus_laoyoutiao": {"text": "Thick skin."},
		"intro_park_ranger": {"line_0": "Leaves clap.", "line_1": "Ranger: look first."},
		"beat_star3": {"speaker": "Trainer", "line": "Star 3! {name} stepped up."},
		"beat_round_open_1": {"line": "Take your time."},
		"beat_losing_streak_2": {"line": "Two losses, no shame."},
		"beat_match_point": {"line": "One more win."},
	},
	"leaders":
	{
		"park_ranger":
		{
			"stage1_name": "Skip Warmup",
			"stage1_text": "Back-row support is ready on beat 1.",
			"stage3_name": "Full Line Patrol",
		},
	},
	"tutorial":
	{
		"buy": {"kicker": "Step 1 of 4", "text": "Tap a unit card to buy it"},
		"battle.event_pending": {"text": "Resolve the event first"},
	},
}


func before_each() -> void:
	I18n.reset()
	StoryCopy.reset()
	RunNames.clear_cache()


func after_each() -> void:
	I18n.reset()
	StoryCopy.reset()
	RunNames.clear_cache()


func _install_en() -> void:
	I18n.install_table("en_US", EN_TABLE)
	I18n.install_content("en_US", EN_CONTENT)
	assert_true(I18n.set_locale("en_US"), "注入 en_US 表后能切换")


func _raw_story(path: String) -> Dictionary:
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/" + path))
	return doc as Dictionary if typeof(doc) == TYPE_DICTIONARY else {}


func _leader_def(leader_id: String) -> Dictionary:
	var catalog := LeaderCatalog.new()
	catalog.load_all()
	return catalog.get_leader(leader_id)


func _report_of(unit_ids: Array) -> Dictionary:
	var combatants: Array = []
	var uid := 1
	for unit_id in unit_ids:
		(
			combatants
			. append(
				{
					"uid": uid,
					"unit_id": str(unit_id),
					"slot": uid - 1,
					"damage_dealt": 1,
				}
			)
		)
		uid += 1
	return {"combatants": combatants}


func _collect_texts(root: Node) -> Array:
	var out: Array = []
	for node in root.find_children("*", "Label", true, false):
		var label := node as Label
		if label != null and label.text != "":
			out.append(label.text)
	return out


func test_zh_cn_default_keeps_raw_story_leaders_tutorial_and_labels() -> void:
	var endings := _raw_story("endings.json")
	var raw_clear: Dictionary = endings["endings"]["run_clear"]["bath_lifeguard"]
	var ending := StoryCopy.ending("bath_lifeguard", true)
	assert_eq(str(ending.get("main", "")), str(raw_clear.get("main", "")))
	assert_eq(str(ending.get("sub", "")), str(raw_clear.get("sub", "")))
	assert_eq(StoryCopy.lesson(true), str((endings["lesson"] as Dictionary).get("run_clear", "")))
	var raw_card: Dictionary = _raw_story("habit_cards.json")["cards"]["nap"]
	var card := StoryCopy.habit_card("nap")
	assert_eq(str(card.get("title", "")), str(raw_card.get("title", "")))
	assert_eq(str(card.get("line", "")), str(raw_card.get("line", "")))
	var raw_intro: Array = _raw_story("intro.json")["leaders"]["park_ranger"]["lines"]
	assert_eq(StoryCopy.intro_lines("park_ranger"), raw_intro, "开场白逐字回退")
	var raw_beats: Dictionary = _raw_story("beats.json")["beats"]
	var beats := StoryCopy.beats()
	assert_eq(str(beats["star3"].get("line", "")), str(raw_beats["star3"].get("line", "")))
	assert_eq(
		str(beats["round_open"]["1"].get("line", "")),
		str(raw_beats["round_open"]["1"].get("line", ""))
	)
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var bond := StoryCopy.pick_bond_bonus(catalog, null, _report_of(["owl_tilt", "fox_envy"]))
	assert_eq(str(bond.get("habit_id", "")), "laoyoutiao")
	assert_eq(str(bond.get("name", "")), "老油条")
	assert_true(str(bond.get("text", "")) == "脸皮厚一点，日子就没那么扎人。")
	## 带队人阶段（界面模板 + 数据 name/text）
	var def := _leader_def("park_ranger")
	assert_eq(
		SkillInfoCopy.leader_stage_line(def),
		"阶段：第1回合 省去热身 · 第3回合 巡护辅助 · 第5回合 整排巡护",
		"zh_CN 阶段行逐字不变"
	)
	assert_true(SkillInfoCopy.leader_stage_tooltip(def).begins_with("第1回合 省去热身："))
	## 枚举标签 zh_CN 逐字不变
	assert_eq(SkillInfoCopy.rarity_label("common"), "常见")
	assert_eq(SkillInfoCopy.rarity_label("uncommon"), "少见")
	assert_eq(SkillInfoCopy.rarity_label("rare"), "稀有")
	assert_eq(SkillInfoCopy.row_label("front"), "前")
	assert_eq(SkillInfoCopy.row_label("mid"), "后中")
	assert_eq(SkillInfoCopy.row_label("back"), "后")
	assert_eq(SkillInfoCopy.row_label("bogus"), "")
	assert_eq(SkillInfoCopy.trigger_label("as_action"), "轮到自己出手时（代替普攻）")
	assert_eq(SkillInfoCopy.trigger_label("passive"), "被动")
	assert_eq(SkillInfoCopy.trigger_label("bogus_trigger"), "bogus_trigger", "未知触发不吞字")
	## 引导步骤 zh_CN 原文
	var overlay := TutorialOverlay.new()
	add_child_autofree(overlay)
	overlay.setup(null)
	overlay.show_step("buy", Rect2(0, 0, 10, 10))
	assert_eq(overlay._kicker, "第 1 步 / 共 4 步")
	assert_eq(overlay._text, "点一张货架上的棋子卡，买下它")
	assert_eq(I18n.missing_keys(), [], "zh_CN 零缺 key")


func test_en_story_settlement_screen_uses_overrides_and_falls_back() -> void:
	_install_en()
	var ending := StoryCopy.ending("bath_lifeguard", true)
	assert_eq(str(ending.get("main", "")), "The water receded, and you stood.")
	assert_eq(str(ending.get("sub", "")), "Lifeguard: calm wins.")
	var over := StoryCopy.ending("bath_lifeguard", false)
	assert_eq(str(over.get("main", "")), "The pool cooled.", "结局主句覆写")
	assert_true(
		(str(over.get("sub", "")) as String).begins_with("浴场救生员"),
		"未覆写副句逐字段回退原文：%s" % str(over.get("sub", ""))
	)
	assert_eq(StoryCopy.lesson(true), "Lesson: steady steps.")
	assert_true(StoryCopy.habit_card("nap").get("title", "") == "Neat Naps")
	assert_eq(str(StoryCopy.habit_card("nap").get("line", "")), "Yawns spread.")
	assert_eq(
		str(StoryCopy.habit_card("nap").get("color", "")),
		str(_raw_story("habit_cards.json")["cards"]["nap"]["color"]),
		"color 不是文本字段不覆写"
	)
	assert_eq(StoryCopy.intro_lines("park_ranger"), ["Leaves clap.", "Ranger: look first."])
	var beats := StoryCopy.beats()
	assert_eq(str(beats["star3"].get("speaker", "")), "Trainer")
	assert_eq(
		str(beats["star3"].get("line", "")), "Star 3! {name} stepped up.", "{name} 留给 StoryBeats 替换"
	)
	assert_eq(str(beats["round_open"]["1"].get("line", "")), "Take your time.")
	assert_eq(str(beats["losing_streak"][0].get("line", "")), "Two losses, no shame.")
	assert_eq(str(beats["match_point"].get("line", "")), "One more win.")
	assert_eq(
		str(beats["round_open"]["3"].get("line", "")),
		str(_raw_story("beats.json")["beats"]["round_open"]["3"]["line"]),
		"未覆写节拍回退原文"
	)
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var report := _report_of(["owl_tilt", "fox_envy", "snore_cotton", "capybara_drift"])
	var bond := StoryCopy.pick_bond_bonus(catalog, null, report)
	assert_eq(str(bond.get("name", "")), "Old Hand", "羁绊名走 habits.<id>.name 覆写")
	assert_eq(str(bond.get("text", "")), "Thick skin.")
	var card := StoryCopy.pick_habit_card(catalog, null, report)
	assert_eq(str(card.get("habit_id", "")), "nap")
	assert_eq(str(card.get("title", "")), "Neat Naps")
	## 结算叙事屏（StorySettlePanel.refresh → RUN_CLEAR）
	var run := RunLoop.new(catalog)
	run.start_run(1)
	assert_true(run.apply_leader("bath_lifeguard"))
	var panel := VBoxContainer.new()
	add_child_autofree(panel)
	StorySettlePanel.build(panel)
	StorySettlePanel.refresh(panel, run, catalog, RunLoop.Phase.RUN_CLEAR, report)
	var texts := _collect_texts(panel)
	assert_true(texts.has("The water receded, and you stood."), "结算屏显示英文结局主句")
	assert_true(texts.has("Lifeguard: calm wins."), "结算屏显示英文结局副句")
	assert_true(texts.has("Lesson: steady steps."), "结算屏显示英文总结")
	assert_true(texts.has("Habit Card · Neat Naps"), "感悟卡外框走界面模板 + 标题覆写")
	assert_true(texts.has("Yawns spread."), "感悟卡正文覆写")
	assert_true(texts.has("Bond Bonus · Old Hand: Thick skin."), "羁绊彩蛋整行英文")
	assert_eq(I18n.missing_keys(), [], "内容覆写不产生界面 key 缺口")


func test_en_leader_screen_and_tutorial_follow_overrides() -> void:
	_install_en()
	## 带队人屏：阶段 name/text 覆写，未覆写的阶段逐字段回退
	var host := Control.new()
	add_child_autofree(host)
	var hooks := {
		"on_back": func() -> void: pass,
		"on_depart": func(_id: String) -> void: pass,
		"on_continue": func() -> void: pass,
	}
	var leader := LeaderScreen.new().build(host, hooks)
	var label := leader.find_child("LeaderStages_park_ranger", true, false) as Label
	assert_not_null(label, "带队人卡片有阶段标签")
	assert_eq(label.text, "Stages: R1 Skip Warmup · R3 巡护辅助 · R5 Full Line Patrol", "阶段行英文 + 缺译回退")
	assert_true(
		label.tooltip_text.find("R1 Skip Warmup: Back-row support is ready on beat 1.") >= 0,
		"tooltip 阶段 name/text 覆写：%s" % label.tooltip_text
	)
	var def := _leader_def("park_ranger")
	var tip := SkillInfoCopy.leader_stage_tooltip(def)
	assert_true(tip.find("R3 巡护辅助:") >= 0, "未覆写阶段回退原文：%s" % tip)
	## 引导屏：步骤正文 / kicker 覆写，battle 分阶段优先子舞台覆写
	var overlay := TutorialOverlay.new()
	add_child_autofree(overlay)
	overlay.setup(null)
	overlay.show_step("buy", Rect2(0, 0, 10, 10))
	assert_eq(overlay._kicker_label.text, "Step 1 of 4")
	assert_eq(overlay._text_label.text, "Tap a unit card to buy it")
	var battle_step: Dictionary = overlay._step_by_id["battle"]
	var stages: Dictionary = battle_step["stages"]
	var merged := overlay._merged_step(battle_step, stages["event_pending"])
	var loc := overlay._localized_copy(battle_step, merged, "event_pending")
	assert_eq(str(loc.get("text", "")), "Resolve the event first", "分阶段正文覆写")
	assert_eq(str(loc.get("kicker", "")), "第 3 步 / 共 4 步", "子舞台未覆写字段回落原文")
	var merged2 := overlay._merged_step(battle_step, stages["shop_go"])
	var loc2 := overlay._localized_copy(battle_step, merged2, "shop_go")
	assert_eq(str(loc2.get("text", "")), "点「开始本回合」开战", "未覆写子舞台回退原文")
	## 枚举标签随语言切换
	assert_eq(SkillInfoCopy.rarity_label("common"), "Common")
	assert_eq(SkillInfoCopy.rarity_label("rare"), "Rare")
	assert_eq(SkillInfoCopy.row_label("front"), "Front")
	assert_eq(SkillInfoCopy.trigger_label("as_action"), "On own turn")
	## 未注入的枚举 key 回退 zh_CN 文案（I18n.t 默认语言回退）
	assert_eq(SkillInfoCopy.rarity_label("uncommon"), "Uncommon")
	assert_eq(SkillInfoCopy.trigger_label("passive"), "被动")
	assert_eq(I18n.missing_keys(), [])


func test_i18n_coverage_reports_missing_fields_and_respects_overrides() -> void:
	var expected := I18nCoverage.expected_fields()
	assert_true(expected.size() > 100, "应覆盖全部已接线数据字段（当前 %d）" % expected.size())
	var missing := I18nCoverage.missing_for_current()
	assert_eq(missing.size(), expected.size(), "zh_CN 无 content.json → 全部算未覆写")
	var keys: Array = []
	for entry in missing:
		keys.append(I18nCoverage.format_entry(entry))
	for want in [
		"units/otter_towel.name",
		"skills/wet_towel.body",
		"items/yarn_ball.cost",
		"habits/soggy.tier2_name",
		"events/box_delivery.flavor_accept",
		"story/otter_towel.roster_line",
		"story/ending_run_clear_bath_lifeguard.main",
		"story/lesson_run_clear.text",
		"story/habit_card_nap.title",
		"story/bond_bonus_laoyoutiao.text",
		"story/intro_park_ranger.line_0",
		"story/beat_round_open_1.line",
		"story/beat_match_point.line",
		"story/beat_losing_streak_2.line",
		"story/beat_star3.line",
		"leaders/park_ranger.stage1_name",
		"leaders/park_ranger.stage3_text",
		"tutorial/buy.text",
		"tutorial/battle.event_pending.text",
		"meta/first_clear.body",
		"daily/daily_challenge.title",
	]:
		assert_true(keys.has(want), "缺译清单应含 %s" % want)
	## 注入部分 en_US 覆写后：已覆写的不再缺失，其余仍在
	_install_en()
	var summary := I18nCoverage.summary_for_current()
	var missing_after: Array = summary.get("missing", [])
	assert_eq(int(summary.get("expected", 0)), expected.size())
	assert_eq(
		int(summary.get("covered", 0)), expected.size() - missing_after.size(), "covered 计数自洽"
	)
	assert_true(int(summary.get("covered", 0)) > 0)
	var after_keys: Array = []
	for entry in missing_after:
		after_keys.append(I18nCoverage.format_entry(entry))
	assert_false(after_keys.has("story/beat_star3.line"), "已覆写字段不再缺失")
	assert_false(after_keys.has("leaders/park_ranger.stage1_name"))
	assert_false(after_keys.has("tutorial/buy.text"))
	assert_true(after_keys.has("units/otter_towel.name"), "未覆写字段仍缺失")
	assert_true(after_keys.has("story/beat_losing_streak_3.line"))
	assert_true(after_keys.has("tutorial/battle.shop_go.text"))
