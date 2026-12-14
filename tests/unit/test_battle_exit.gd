extends GutTest

## 战斗相位退出入口：HUD 右上角按钮只在战斗亮；点击先弹确认并停住播放；
## 继续战斗恢复原播放状态；退出回首页复用 exit_to_title 出口。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func _instantiate_demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	return demo


func _enter_battle(demo: Node) -> void:
	var run: RunLoop = demo._run
	_skip_event(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	demo._pre_battle_field = LineupCards.snapshot_field(run)
	demo._fx.bind_battle(run.battle())
	demo._refresh_phase()
	await get_tree().process_frame


func test_exit_button_visible_only_in_battle() -> void:
	var demo: Node = await _instantiate_demo()
	var btn := demo.find_child("BtnBattleExit", true, false) as Button
	assert_not_null(btn)
	assert_false(btn.visible, "商店相位不显示退出战斗")
	await _enter_battle(demo)
	assert_true(btn.visible, "战斗相位显示退出战斗")
	assert_true(btn.is_visible_in_tree())
	demo._run.debug("finish_battle", {"won": true})
	demo._refresh_phase()
	await get_tree().process_frame
	assert_false(btn.visible, "离开战斗相位后收起")


func test_confirm_pauses_and_resume_restores_playing() -> void:
	var demo: Node = await _instantiate_demo()
	await _enter_battle(demo)
	assert_true(demo._playing, "战斗开局自动播放")
	var btn := demo.find_child("BtnBattleExit", true, false) as Button
	btn.pressed.emit()
	var layer := demo.find_child("BattleExitConfirm", true, false) as Control
	assert_true(layer.visible, "点击退出先弹确认")
	assert_false(demo._playing, "确认期间战斗播放暂停")
	var resume := demo.find_child("BtnExitConfirmResume", true, false) as Button
	assert_not_null(resume)
	assert_eq(resume.text, "继续战斗")
	resume.pressed.emit()
	assert_false(layer.visible)
	assert_true(demo._playing, "继续战斗恢复播放")
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.BATTLE)


func test_exit_home_emits_existing_exit_signal() -> void:
	var demo: Node = await _instantiate_demo()
	await _enter_battle(demo)
	watch_signals(demo)
	(demo.find_child("BtnBattleExit", true, false) as Button).pressed.emit()
	var home := demo.find_child("BtnExitConfirmHome", true, false) as Button
	assert_not_null(home)
	assert_eq(home.text, "退出回首页")
	home.pressed.emit()
	assert_signal_emitted(demo, "exit_to_title")
	assert_signal_emit_count(demo, "exit_to_title", 1)


func test_open_ignored_outside_battle() -> void:
	var demo: Node = await _instantiate_demo()
	var btn := demo.find_child("BtnBattleExit", true, false) as Button
	btn.pressed.emit()
	var layer := demo.find_child("BattleExitConfirm", true, false) as Control
	assert_false(layer.visible, "非战斗相位点退出不应弹确认")
