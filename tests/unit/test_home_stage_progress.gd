extends GutTest

## 首页关卡小签（队列 `home-stage-progress`）：`AppShellRunWiring.home_data()["stage_no"]`
## 只数已解锁的**非困难**关卡（+1 当前站），不再用 `unlocked.size()`——通关 stage_1 会同时
## 解锁 stage_2 与 stage_1_hard（2 项），旧实现会把首页小签从「第 1 关」跳成「第 3 关」。
## 只读表现层与 meta；不改 sim 规则 / 存档字段。


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()
	## 触发 StageCatalog._static_init() 注册 StageService loader（单跑本脚本也不会读不到关卡数据）。
	StageCatalog.new().load_run_stage("stage_1")


func after_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()


func _save_meta(meta: Dictionary) -> void:
	GameSave.new().save_meta(meta)


func test_empty_meta_is_stage_one() -> void:
	var data: Dictionary = AppShellRunWiring.home_data(null)
	assert_eq(int(data.get("stage_no", -1)), 1, "空存档首页小签是第 1 关")


func test_clear_stage_one_unlocks_two_entries_but_tag_is_stage_two() -> void:
	var save := GameSave.new()
	save.finish_run(true, 6, "stage_1", 6)
	var unlocked: Array = save.load_meta().get("unlocked_stages", [])
	assert_true(unlocked.has("stage_2"), "通关 stage_1 解锁 stage_2")
	assert_true(unlocked.has("stage_1_hard"), "通关 stage_1 同时解锁困难关")
	assert_eq(unlocked.size(), 2, "真实解锁列表有 2 项（困难关不算一站）")
	var data: Dictionary = AppShellRunWiring.home_data(null)
	assert_eq(int(data.get("stage_no", -1)), 2, "通关 stage_1 后首页是第 2 关（不跳第 3 关）")


func test_only_hard_unlocked_does_not_advance_stage_no() -> void:
	_save_meta({"unlocked_stages": ["stage_1_hard"]})
	var data: Dictionary = AppShellRunWiring.home_data(null)
	assert_eq(int(data.get("stage_no", -1)), 1, "只有困难关解锁不推进主线站序")


func test_stage_two_with_hard_is_stage_two_and_stays_after_clear() -> void:
	_save_meta({"unlocked_stages": ["stage_2", "stage_1_hard"]})
	assert_eq(
		int(AppShellRunWiring.home_data(null).get("stage_no", -1)), 2, "stage_2 + 困难关 → 第 2 关"
	)
	GameSave.new().finish_run(true, 6, "stage_2", 6)
	var meta: Dictionary = GameSave.new().load_meta()
	assert_eq(
		int(AppShellRunWiring.home_data(null).get("stage_no", -1)),
		2,
		"通关 stage_2 后仍停在第 2 关（非困难关总数封顶）"
	)
	assert_eq((meta.get("unlocked_stages", []) as Array).size(), 2, "stage_2 通关不额外解锁别的关")


func test_unknown_duplicate_or_bad_meta_is_safe() -> void:
	_save_meta({"unlocked_stages": ["stage_2", "ghost_stage", "stage_2", "stage_1_hard", ""]})
	assert_eq(int(AppShellRunWiring.home_data(null).get("stage_no", -1)), 2, "池外/重复/空 id 不重复计数")
	_save_meta({"unlocked_stages": "broken"})
	assert_eq(int(AppShellRunWiring.home_data(null).get("stage_no", -1)), 1, "坏 meta 回落第 1 关不崩")


func test_title_stage_tag_label_shows_stage_two_after_first_clear() -> void:
	GameSave.new().finish_run(true, 6, "stage_1", 6)
	var host := Control.new()
	add_child_autofree(host)
	var title := TitleScreen.new().build(host, {}, AppShellRunWiring.home_data(null))
	var tag := title.find_child("HomeStageTagLabel", true, false) as Label
	assert_not_null(tag, "首页有关卡小签 HomeStageTagLabel")
	if tag != null:
		assert_eq(tag.text, I18n.t("home.stage_tag", {"n": 2}), "小签文案读真实站序：第 2 关")
