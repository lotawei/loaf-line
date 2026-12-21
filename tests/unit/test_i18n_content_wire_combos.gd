extends GutTest

## 国际化：数据内容文本接线三期（组合名 / 带队人名·被动·起始棋子 / 关卡名 / 阶段横幅 + 缺译扫描补 combos·stages）。
## 约定（docs/design/i18n.md §4.9）：
##   combos.<combo_id>.name（RunNames.for_battle → 战斗日志组合行）
##   leaders.<leader_id>.name|passive（LeaderScreen / app_shell 开场白 speaker）
##   leaders.<leader_id>.stage<N>_name|text（阶段横幅 run_demo_phase，复用九期约定）
##   stages.<stage_id>.name（StageSelectScreen 卡名/锁定提示）
##   units.<unit_id>.name（LeaderScreen 起始棋子名，复用八期约定）
## zh_CN 逐字回退原文；注入 en_US 覆写后英文、缺译逐字段回退、不产生 missing_keys。

const EN_TABLE := {
	"battle.feed.combo": "Combo: {skill}",
	"leader.title": "Leaders",
	"leader.back": "Back",
	"leader.go": "Go",
	"leader.continue": "Continue",
	"leader.starter": "Starter: {name}",
	"leader.stage_line": "Stages: {list}",
	"leader.stage_line_join": " · ",
	"leader.stage_line_item": "R{round} {name}",
	"leader.stage_tooltip_item": "R{round} {name}: {text}",
	"stage.title": "Choose Stage",
	"stage.back": "Back",
	"stage.go": "Go",
	"stage.summary_normal": "Stop {order} · {rounds} rounds · {hearts} hearts · {events}",
	"stage.summary_hard": "Hard · {rounds} rounds · {hearts} hearts · {events}",
	"stage.summary_event": "{count} events",
	"stage.summary_no_events": "No shop events",
	"stage.locked_named": "Locked · clear {name} to unlock",
}

const EN_CONTENT := {
	"combos": {"box_squeeze": {"name": "Squeeze Box"}},
	"leaders":
	{"park_ranger": {"name": "Park Ranger", "passive": "Back-row support is ready on beat 1."}},
	"units": {"corgi_wiggle": {"name": "Corgi Wiggle"}},
	"stages": {"stage_1": {"name": "Nap Park · Stop 1"}},
}


func before_each() -> void:
	I18n.reset()
	RunNames.clear_cache()
	StageService.reset_for_tests()


func after_each() -> void:
	I18n.reset()
	RunNames.clear_cache()
	StageService.reset_for_tests()


func _install_en() -> void:
	I18n.install_table("en_US", EN_TABLE)
	I18n.install_content("en_US", EN_CONTENT)
	assert_true(I18n.set_locale("en_US"), "注入 en_US 表后能切换")


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _leader_hooks() -> Dictionary:
	return {
		"on_back": func() -> void: pass,
		"on_depart": func(_id: String) -> void: pass,
		"on_continue": func() -> void: pass,
	}


func _stage_hooks() -> Dictionary:
	return {
		"on_back": func() -> void: pass,
		"on_depart": func(_id: String) -> void: pass,
	}


func _leader_def(leader_id: String) -> Dictionary:
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	return leaders.get_leader(leader_id)


func test_zh_cn_default_keeps_raw_combo_leader_and_stage_names() -> void:
	var catalog := _catalog()
	var names := RunNames.for_battle(catalog)
	assert_eq(str(names.get("box_squeeze", "")), "纸箱挤挤乐", "组合名逐字回退")
	assert_eq(str(names.get("group_nap", "")), "集体午睡会")
	var combo_line := RunDemoBattleFeed.format_event(
		{"type": "combo", "combo_id": "box_squeeze"}, names
	)
	assert_true(combo_line.contains("纸箱挤挤乐"), "战斗日志组合行用原文：%s" % combo_line)
	## 带队人屏：名字 / 起始棋子 / 被动逐字回退
	var host := Control.new()
	add_child_autofree(host)
	var leader := LeaderScreen.new().build(host, _leader_hooks())
	assert_eq((leader.find_child("LeaderName_park_ranger", true, false) as Label).text, "公园巡查员")
	assert_eq(
		(leader.find_child("LeaderStarter_park_ranger", true, false) as Label).text, "起始：柯基摇摇"
	)
	var raw_def := _leader_def("park_ranger")
	assert_eq(
		(leader.find_child("LeaderPassive_park_ranger", true, false) as Label).text,
		str(raw_def.get("passive", ""))
	)
	## 关卡名与锁定提示
	var screen := StageSelectScreen.new()
	var root := screen.build(host, _stage_hooks())
	screen.refresh({})
	assert_eq(
		(root.find_child("StageName_stage_1", true, false) as Label).text, "午睡公园·第一站", "关卡名逐字回退"
	)
	assert_eq((root.find_child("StageName_stage_1_hard", true, false) as Label).text, "午睡公园·加练场")
	var lock2 := root.find_child("StageLock_stage_2", true, false) as Label
	assert_true(lock2.text.contains("午睡公园·第一站"), "锁定提示里的前置关名逐字回退：%s" % lock2.text)
	## 阶段通知带 leader_id（横幅显示口用）
	var notice := LeaderRuntime.stage_notice(raw_def, 2)
	assert_eq(str(notice.get("leader_id", "")), "park_ranger")
	assert_eq(str(notice.get("name", "")), "巡护辅助")
	assert_eq(I18n.missing_keys(), [], "zh_CN 零缺 key")


func test_en_overrides_combos_leaders_and_stages_with_per_field_fallback() -> void:
	_install_en()
	var catalog := _catalog()
	var names := RunNames.for_battle(catalog)
	assert_eq(str(names.get("box_squeeze", "")), "Squeeze Box", "组合名覆写")
	assert_eq(str(names.get("group_nap", "")), "集体午睡会", "未覆写组合逐字段回退原文")
	var combo_line := RunDemoBattleFeed.format_event(
		{"type": "combo", "combo_id": "box_squeeze"}, names
	)
	assert_eq(combo_line, "Combo: Squeeze Box", "战斗日志组合行随语言切换")
	var fallback_line := RunDemoBattleFeed.format_event(
		{"type": "combo", "combo_id": "group_nap"}, names
	)
	assert_eq(fallback_line, "Combo: 集体午睡会")
	## 带队人屏：名字/被动/起始棋子覆写；阶段 name 未覆写回退原文
	var host := Control.new()
	add_child_autofree(host)
	var leader := LeaderScreen.new().build(host, _leader_hooks())
	assert_eq(
		(leader.find_child("LeaderName_park_ranger", true, false) as Label).text, "Park Ranger"
	)
	assert_eq(
		(leader.find_child("LeaderStarter_park_ranger", true, false) as Label).text,
		"Starter: Corgi Wiggle",
		"起始棋子名跟 units 覆写"
	)
	assert_eq(
		(leader.find_child("LeaderPassive_park_ranger", true, false) as Label).text,
		"Back-row support is ready on beat 1."
	)
	var other_name := leader.find_child("LeaderName_bath_lifeguard", true, false) as Label
	assert_eq(other_name.text, "浴场救生员", "未覆写带队人回退原文")
	## 关卡屏：stage_1 覆写、其它关与锁定提示逐字段回退
	var screen := StageSelectScreen.new()
	var root := screen.build(host, _stage_hooks())
	screen.refresh({})
	assert_eq(
		(root.find_child("StageName_stage_1", true, false) as Label).text, "Nap Park · Stop 1"
	)
	assert_eq(
		(root.find_child("StageName_stage_1_hard", true, false) as Label).text,
		"午睡公园·加练场",
		"未覆写关卡名回退原文"
	)
	var lock2 := root.find_child("StageLock_stage_2", true, false) as Label
	assert_eq(
		lock2.text, "Locked · clear Nap Park · Stop 1 to unlock", "锁定提示用覆写后的前置关名：%s" % lock2.text
	)
	## 阶段横幅读取口：覆写字段英文、未覆写字段回退原文
	var raw_def := _leader_def("park_ranger")
	var notice := LeaderRuntime.stage_notice(raw_def, 2)
	var nid := str(notice.get("leader_id", ""))
	assert_eq(I18n.content_text("leaders", nid, "stage2_name", str(notice.get("name", ""))), "巡护辅助")
	## 切回 zh_CN 组合名缓存失效、恢复中文
	assert_true(I18n.set_locale("zh_CN"))
	var zh_names := RunNames.for_battle(catalog)
	assert_eq(str(zh_names.get("box_squeeze", "")), "纸箱挤挤乐", "切回中文后组合名缓存重建")
	assert_eq(I18n.missing_keys(), [])


func test_i18n_coverage_includes_combos_leaders_and_stages() -> void:
	var expected := I18nCoverage.expected_fields()
	var keys: Array = []
	for entry in expected:
		keys.append(I18nCoverage.format_entry(entry))
	for want in [
		"combos/box_squeeze.name",
		"combos/group_nap.name",
		"combos/yawn_playdead.name",
		"leaders/park_ranger.name",
		"leaders/park_ranger.passive",
		"leaders/bath_lifeguard.name",
		"leaders/warm_pad_keeper.passive",
		"stages/stage_1.name",
		"stages/stage_2.name",
		"stages/stage_1_hard.name",
	]:
		assert_true(keys.has(want), "缺译清单应含 %s" % want)
	assert_eq(keys.count("combos/box_squeeze.name"), 1, "去重")
	var missing := I18nCoverage.missing_for_current()
	assert_eq(missing.size(), expected.size(), "zh_CN 无 content.json → 全部算未覆写")
	_install_en()
	var summary := I18nCoverage.summary_for_current()
	var missing_after: Array = summary.get("missing", [])
	var after_keys: Array = []
	for entry in missing_after:
		after_keys.append(I18nCoverage.format_entry(entry))
	assert_eq(int(summary.get("expected", 0)), expected.size())
	assert_eq(
		int(summary.get("covered", 0)), expected.size() - missing_after.size(), "covered 计数自洽"
	)
	assert_false(after_keys.has("combos/box_squeeze.name"), "已覆写组合名不再缺失")
	assert_false(after_keys.has("leaders/park_ranger.name"))
	assert_false(after_keys.has("leaders/park_ranger.passive"))
	assert_false(after_keys.has("stages/stage_1.name"))
	assert_true(after_keys.has("combos/group_nap.name"), "未覆写组合名仍缺失")
	assert_true(after_keys.has("leaders/bath_lifeguard.name"))
	assert_true(after_keys.has("stages/stage_2.name"))
