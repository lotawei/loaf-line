extends GutTest

## stage-cleared-mark：选关页已通关标记。
## meta.cleared_stages 存档（finish_run 记入 / 幂等 / 旧存档回落 []）、StageService 纯函数、
## 选关卡 StageCleared_<id> 胶囊显隐与文案、en_US 无中文残留。

var _save: GameSave
var _rec: Dictionary = {}
var _screen_ref: StageSelectScreen


func before_each() -> void:
	_rec = {}
	I18n.reset()
	StageCatalog.new()
	StageService.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())
	_save = GameSave.new()


func after_each() -> void:
	I18n.reset()
	StageService.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _build() -> Control:
	var host := Control.new()
	add_child_autofree(host)
	_screen_ref = StageSelectScreen.new()
	var root := _screen_ref.build(
		host,
		{
			"on_back": func() -> void: _rec["back"] = true,
			"on_depart": func(id: String) -> void: _rec["depart"] = id,
		}
	)
	root.visible = true
	return root


func _cjk_count(text: String) -> int:
	var re := RegEx.new()
	re.compile("[\\x{4e00}-\\x{9fff}]")
	return re.search_all(text).size()


func test_finish_run_records_cleared_stage_only_on_clear() -> void:
	assert_eq(_save.load_meta().get("cleared_stages", []), [], "默认没有已通关关")
	_save.finish_run(false, 6, "stage_1")
	assert_eq(_save.load_meta().get("cleared_stages", []), [], "失败不记已通关")
	_save.finish_run(true, 6, "stage_1")
	assert_eq(_save.load_meta().get("cleared_stages", []), ["stage_1"], "通关记入 stage_1")
	_save.finish_run(true, 6, "stage_1")
	assert_eq(_save.load_meta().get("cleared_stages", []), ["stage_1"], "重复通关不重复追加、保持顺序")
	_save.finish_run(true, 6, "stage_2")
	assert_eq(_save.load_meta().get("cleared_stages", []), ["stage_1", "stage_2"], "多关按通关顺序记")
	_save.finish_run(true, 6)
	assert_eq(
		_save.load_meta().get("cleared_stages", []),
		["stage_1", "stage_2"],
		"旧两参调用（无 stage_id）不记已通关"
	)


func test_cleared_stages_meta_normalize_and_roundtrip() -> void:
	assert_eq(_save.save_meta({"cleared_stages": ["stage_2", "stage_2", "", "  "]}), OK)
	assert_eq(_save.load_meta().get("cleared_stages", []), ["stage_2"], "去重并忽略空串")
	var store := MemorySaveStore.new()
	var raw := GameSave.new(store)
	raw.store.save(GameSave.SLOT_META, {"cleared_stages": "stage_1"})
	assert_eq(raw.load_meta().get("cleared_stages", []), [], "非数组字段回落空列表")
	raw.store.save(GameSave.SLOT_META, {"tutorial_done": true})
	assert_eq(raw.load_meta().get("cleared_stages", []), [], "老存档缺字段回落空列表")
	assert_true(raw.tutorial_done(), "老字段照常读")


func test_stage_service_is_cleared_and_mark_cleared_pure() -> void:
	var meta := {"unlocked_stages": ["stage_2"]}
	assert_false(StageService.is_cleared("stage_1", meta), "未记录不算已通关")
	assert_false(StageService.is_cleared("", meta), "空 id 不算已通关")
	var marked := StageService.mark_cleared(meta, "stage_1")
	assert_eq(marked.get("cleared_stages", []), ["stage_1"], "mark_cleared 记入")
	assert_false(meta.has("cleared_stages"), "不修改入参 meta（纯函数）")
	assert_true(StageService.is_cleared("stage_1", marked))
	assert_false(StageService.is_cleared("stage_2", marked), "别的关不受影响")
	var again := StageService.mark_cleared(marked, "stage_1")
	assert_eq(again.get("cleared_stages", []), ["stage_1"], "重复登记幂等")
	assert_eq(
		StageService.mark_cleared(marked, "").get("cleared_stages", []), ["stage_1"], "空 id 不记"
	)
	var garbage := StageService.mark_cleared({"cleared_stages": "bad"}, "stage_2")
	assert_eq(garbage.get("cleared_stages", []), ["stage_2"], "坏旧值安全重建列表")


func test_all_stage_meta_carries_cleared_flag() -> void:
	var meta := {"unlocked_stages": ["stage_2", "stage_1_hard"], "cleared_stages": ["stage_1"]}
	var metas := StageService.all_stage_meta(meta)
	assert_eq(metas.size(), 3)
	assert_eq(metas[0].get("cleared", false), true, "stage_1 已通关")
	assert_eq(metas[1].get("cleared", false), false, "stage_2 未通关")
	assert_eq(metas[2].get("cleared", false), false, "困难关未通关")
	for entry in StageService.all_stage_meta({}):
		assert_false(bool(entry.get("cleared", true)), "空 meta 全部未通关")


func test_stage_select_shows_cleared_chip_only_for_cleared_stage() -> void:
	var page := _build()
	_screen_ref.refresh({})
	for id in ["stage_1", "stage_2", "stage_1_hard"]:
		var label := page.find_child("StageCleared_%s" % id, true, false) as Label
		assert_not_null(label, "每张卡都有 StageCleared_%s 节点" % id)
		assert_false(label.visible, "未通关不显示标记：%s" % id)

	_screen_ref.refresh(
		{"unlocked_stages": ["stage_2", "stage_1_hard"], "cleared_stages": ["stage_1"]}
	)
	var cleared1 := page.find_child("StageCleared_stage_1", true, false) as Label
	assert_true(cleared1.visible, "已通关 stage_1 显示标记")
	assert_eq(cleared1.text, I18n.t("stage.cleared"), "标记文案走 stage.cleared")
	assert_eq(cleared1.text, "已通关")
	assert_eq(cleared1.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	assert_eq(cleared1.get_theme_color("font_color"), UiArt.COL_LEAF_DK, "深绿字")
	var chip := cleared1.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(chip, "胶囊纸底样式")
	assert_eq(chip.border_width_left + chip.border_width_right, 0, "胶囊无描边")
	assert_eq(chip.bg_color, Color(UiArt.COL_LEAF, 0.22), "叶绿淡底")
	assert_false((page.find_child("StageCleared_stage_2", true, false) as Label).visible, "未通关关仍隐藏")
	assert_false(
		(page.find_child("StageCleared_stage_1_hard", true, false) as Label).visible, "困难关未通关仍隐藏"
	)
	## 清空 meta 后标记隐藏、节点仍在（不残留旧态）
	_screen_ref.refresh({})
	assert_false((page.find_child("StageCleared_stage_1", true, false) as Label).visible)


func test_cleared_chip_en_us_has_no_cjk() -> void:
	I18n.set_locale("en_US")
	var page := _build()
	_screen_ref.refresh({"unlocked_stages": ["stage_2"], "cleared_stages": ["stage_1"]})
	var label := page.find_child("StageCleared_stage_1", true, false) as Label
	assert_true(label.visible)
	assert_eq(label.text, I18n.t("stage.cleared"))
	assert_ne(label.text, "stage.cleared", "英文表有 key")
	assert_eq(_cjk_count(label.text), 0, "英文值无中文残留：%s" % label.text)
