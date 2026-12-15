extends GutTest

## 顶部常驻环形功能菜单 + 离开确认：
## 圆形主按钮任何相位都在、不被弹层盖；点开四枚圆钮沿环形弧散开（设置/回主页/退出/预留）；
## 回主页 / 退出先弹确认并停住战斗播放，继续冒险恢复原播放状态；回主页复用 exit_to_title 出口。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const MENU_IDS := ["settings", "home", "quit", "reserved"]


func before_each() -> void:
	## 存档隔离：设置开关落盘走内存实现，不读写真实 user:// 存档目录。
	SaveStore.set_shared(MemorySaveStore.new())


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


func _open_menu(demo: Node) -> void:
	var btn := demo.find_child("BtnTopMenu", true, false) as Button
	assert_not_null(btn)
	btn.pressed.emit()
	await get_tree().process_frame


func _wait_menu_open() -> void:
	await get_tree().create_timer(TopMenu.OPEN_SEC + 0.15).timeout


func test_top_menu_button_is_always_visible_and_opens_ring_menu() -> void:
	var demo: Node = await _instantiate_demo()
	var btn := demo.find_child("BtnTopMenu", true, false) as Button
	assert_not_null(btn)
	assert_true(btn.visible and btn.is_visible_in_tree(), "商店相位顶部菜单主按钮常驻")
	for id in MENU_IDS:
		var item := demo.find_child("TopMenuItem_%s" % id, true, false) as Button
		assert_not_null(item, "环形菜单缺选项 %s" % id)
		assert_false(item.is_visible_in_tree(), "未打开时不显示圆钮")
	var home_item := demo.find_child("TopMenuItem_home", true, false) as Button
	assert_eq((home_item.find_child("Label", true, false) as Label).text, "回主页", "圆钮须带文字")
	assert_not_null(home_item.find_child("Icon", true, false), "圆钮须带图标")
	assert_true(bool((home_item.find_child("Icon", true, false) as TextureRect).texture != null))
	await _open_menu(demo)
	await _wait_menu_open()
	assert_true(demo._top_menu.is_open(), "点主按钮打开环形菜单")
	var main_center: Vector2 = btn.position + btn.size * 0.5
	var angles: Array = []
	for id in MENU_IDS:
		var item := demo.find_child("TopMenuItem_%s" % id, true, false) as Button
		assert_true(item.visible and item.is_visible_in_tree(), "打开后显示圆钮 %s" % id)
		var item_center: Vector2 = item.position + item.size * 0.5
		assert_almost_eq(
			item_center.distance_to(main_center), TopMenu.RING_RADIUS, 1.0, "%s 须落在围绕主按钮的圆环上" % id
		)
		angles.append(
			rad_to_deg(atan2(item_center.y - main_center.y, item_center.x - main_center.x))
		)
	assert_gt(absf(float(angles[0]) - float(angles[1])), 20.0, "圆钮沿弧形散开，不是竖向列表")
	assert_gt(absf(float(angles[2]) - float(angles[3])), 20.0)
	btn.pressed.emit()
	assert_false(demo._top_menu.is_open(), "再点主按钮收起")
	assert_false(home_item.is_visible_in_tree())
	await _open_menu(demo)
	await _wait_menu_open()
	var mask := demo.find_child("TopMenuMask", true, false) as Control
	assert_not_null(mask)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	mask.gui_input.emit(ev)
	assert_false(demo._top_menu.is_open(), "点遮罩关闭环形菜单")
	await _enter_battle(demo)
	assert_true(btn.is_visible_in_tree(), "战斗相位顶部菜单主按钮常驻")
	demo._run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	await get_tree().process_frame
	var modal_layer := demo._modal_layer as CanvasItem
	assert_true(demo._hud_bar.is_visible_in_tree(), "结算弹窗打开时顶部 HUD 仍可见")
	assert_true(btn.is_visible_in_tree(), "结算弹窗打开时菜单主按钮仍可见")
	assert_gt(
		(demo._hud_layer as CanvasItem).get_index(), modal_layer.get_index(), "HUD 层压在结算弹层之上，不被压暗盖住"
	)


func test_home_confirm_pauses_and_resume_restores_playing() -> void:
	var demo: Node = await _instantiate_demo()
	await _enter_battle(demo)
	assert_true(demo._playing, "战斗开局自动播放")
	await _open_menu(demo)
	await _wait_menu_open()
	var home := demo.find_child("TopMenuItem_home", true, false) as Button
	home.pressed.emit()
	var layer := demo.find_child("BattleExitConfirm", true, false) as Control
	assert_true(layer.visible, "回主页先弹确认")
	assert_false(demo._playing, "确认期间战斗播放暂停")
	var resume := demo.find_child("BtnExitConfirmResume", true, false) as Button
	assert_not_null(resume)
	assert_eq(resume.text, "继续冒险")
	resume.pressed.emit()
	assert_false(layer.visible)
	assert_true(demo._playing, "继续冒险恢复播放")
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.BATTLE)


func test_confirm_home_emits_existing_exit_signal() -> void:
	var demo: Node = await _instantiate_demo()
	await _enter_battle(demo)
	watch_signals(demo)
	await _open_menu(demo)
	await _wait_menu_open()
	(demo.find_child("TopMenuItem_home", true, false) as Button).pressed.emit()
	var home := demo.find_child("BtnExitConfirmHome", true, false) as Button
	assert_not_null(home)
	assert_eq(home.text, "回主页")
	home.pressed.emit()
	assert_signal_emitted(demo, "exit_to_title")
	assert_signal_emit_count(demo, "exit_to_title", 1)


func test_quit_confirm_and_settings_card() -> void:
	var demo: Node = await _instantiate_demo()
	await _open_menu(demo)
	await _wait_menu_open()
	(demo.find_child("TopMenuItem_quit", true, false) as Button).pressed.emit()
	var layer := demo.find_child("BattleExitConfirm", true, false) as Control
	assert_true(layer.visible, "退出先弹确认，不直接退出")
	var title := demo.find_child("ExitConfirmTitle", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, "退出游戏？")
	var confirm := demo.find_child("BtnExitConfirmHome", true, false) as Button
	assert_eq(confirm.text, "退出游戏")
	var resume := demo.find_child("BtnExitConfirmResume", true, false) as Button
	resume.pressed.emit()
	assert_false(layer.visible, "继续冒险收起确认，不退出")
	await _open_menu(demo)
	await _wait_menu_open()
	(demo.find_child("TopMenuItem_settings", true, false) as Button).pressed.emit()
	var card := demo.find_child("TopMenuSettings", true, false) as Control
	assert_true(card.visible, "设置项打开设置卡")
	assert_true(demo._top_menu.is_settings_open())
	var sound := demo.find_child("BtnSettingsSound", true, false) as Button
	assert_true(sound.text.begins_with("音效"))
	var before := Sfx.muted
	sound.pressed.emit()
	assert_ne(Sfx.muted, before, "音效开关可切换")
	sound.pressed.emit()
	assert_eq(Sfx.muted, before, "再点切回，别污染其它用例")
	var close_btn := demo.find_child("BtnSettingsClose", true, false) as Button
	close_btn.pressed.emit()
	assert_false(card.visible)
	assert_false(demo._top_menu.is_settings_open())
