extends GutTest

## M1-3 新手引导：首次进局 4 步推进（买→上阵→开战→说明）写 tutorial_done，
## 之后新开一趟不再出现；跳过同样写盘并收起。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func _new_demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = "warm_pad_keeper"
	add_child_autofree(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	return demo


func test_tutorial_four_steps_advance_and_persist_done() -> void:
	var demo := await _new_demo()
	var overlay: TutorialOverlay = demo._tutorial
	assert_not_null(overlay)
	assert_true(overlay.is_active(), "首次进局应自动出现引导")
	assert_eq(overlay.current_step_id(), "buy", "第 1 步：买一张")
	assert_false(GameSave.new().tutorial_done(), "未完成前不写 tutorial_done")
	assert_true(overlay._has_target, "第 1 步应高亮货架卡")
	assert_eq(overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "引导根层不吃点击")
	assert_eq(overlay._bubble.mouse_filter, Control.MOUSE_FILTER_IGNORE, "气泡不吃点击，不挡目标控件")

	demo._on_buy(0)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(overlay.current_step_id(), "deploy", "买完推进到第 2 步：上阵")
	assert_eq(demo._shop_sheet.go.text, "一键上阵", "空场主 CTA 就是第 2 步要点的「一键上阵」")
	assert_true(overlay._has_target, "第 2 步高亮底部「一键上阵」")

	demo._on_auto_place()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(overlay.current_step_id(), "battle", "上阵后推进到第 3 步：开战")
	assert_eq(overlay._stage_key, "event_pending", "事件未处理时第 3 步指向事件条")

	demo._on_skip_event()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(overlay._stage_key, "shop_go", "事件处理后第 3 步指向「开始本回合」")
	assert_eq(demo._shop_sheet.go.text, "开始本回合", "有棋后主按钮变「开始本回合」")
	assert_true(overlay._has_target, "第 3 步高亮主 CTA")
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP, "点主 CTA 前仍停在商店（无中间页）")

	demo._on_shop_cta()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "「开始本回合」直接开战")
	assert_eq(overlay.current_step_id(), "explain", "开战后进入第 4 步说明")
	assert_true(
		overlay._text.find("撑过 6 回合就通关") >= 0,
		"说明文案的回合数读关卡 rounds.length（6），不再写死 8：%s" % overlay._text
	)
	assert_true(overlay._catcher.visible, "第 4 步点任意处可关")
	assert_false(GameSave.new().tutorial_done(), "第 4 步未关闭前不写盘")

	overlay.advance()
	await get_tree().process_frame
	assert_false(overlay.is_active(), "点任意处后引导收起")
	assert_true(GameSave.new().tutorial_done(), "完成引导写 tutorial_done")

	var again := await _new_demo()
	assert_false(again._tutorial.is_active(), "tutorial_done 后新开一趟不再出现引导")


func test_tutorial_skip_button_marks_done_and_hides() -> void:
	var demo := await _new_demo()
	var overlay: TutorialOverlay = demo._tutorial
	assert_eq(overlay.current_step_id(), "buy", "首次进局从第 1 步开始")
	var skip_btn := demo.find_child("BtnTutorialSkip", true, false) as Button
	assert_not_null(skip_btn, "引导应有跳过按钮")
	assert_true(skip_btn.visible, "任一步右上角跳过按钮可见")
	skip_btn.pressed.emit()
	await get_tree().process_frame
	assert_false(overlay.is_active(), "跳过后引导立刻收起")
	assert_true(GameSave.new().tutorial_done(), "跳过也写 tutorial_done")
	var again := await _new_demo()
	assert_false(again._tutorial.is_active(), "跳过后重开不再出现引导")
