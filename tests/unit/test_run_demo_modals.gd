extends GutTest

## run_demo 弹窗层（压暗幕 + 结算卡 + 暂停卡）拆到 view/run_demo_modals.gd 后的契约：
## 节点名 / 挂载顺序 / 按钮接线与拆分前一致；暂停 / 继续 / 放弃本场仍是同一行为。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func before_each() -> void:
	## 存档隔离：设置开关落盘走内存实现，不读写真实 user:// 存档目录。
	SaveStore.set_shared(MemorySaveStore.new())


func _instantiate_demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	return demo


func _enter_battle(demo: Node) -> void:
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	demo._pre_battle_field = LineupCards.snapshot_field(run)
	demo._fx.bind_battle(run.battle())
	demo._refresh_phase()
	await get_tree().process_frame


func test_modal_layer_structure_matches_original_order() -> void:
	var demo: Node = await _instantiate_demo()
	var canvas: Control = demo._canvas
	assert_not_null(demo._modal_dim, "压暗幕存在")
	assert_not_null(demo._modal_layer, "模态层存在")
	assert_eq(demo._modal_dim.name, "ModalDim")
	assert_eq(demo._modal_layer.name, "ModalLayer")
	assert_eq(demo._modal_dim.get_parent(), canvas)
	assert_eq(demo._modal_layer.get_parent(), canvas)
	assert_lt(demo._modal_dim.get_index(), demo._modal_layer.get_index(), "压暗幕在模态层之下")
	## 模态层里结算卡在前、暂停卡在后（拆分前原顺序）
	assert_eq(demo._modal_layer.get_child_count(), 2)
	assert_eq(demo._modal_layer.get_child(0), demo._settle_card)
	assert_eq(demo._modal_layer.get_child(1), demo._pause_card)
	assert_false(demo._settle_card.visible)
	assert_false(demo._pause_card.visible)


func test_settle_card_parts_live_under_settle_panel() -> void:
	var demo: Node = await _instantiate_demo()
	assert_eq(demo._settle_panel.get_parent(), demo._settle_card)
	assert_eq(demo._settle_title.get_parent(), demo._settle_panel)
	assert_eq(demo._settle_note.get_parent(), demo._settle_panel)
	## 主按钮在居中行里（行 → 结算面板）
	assert_eq(demo._settle_btn.get_parent().get_parent(), demo._settle_panel)
	assert_eq(demo._settle_btn.name, "SettlePrimaryBtn")


func test_pause_button_and_resume_button_wiring() -> void:
	var demo: Node = await _instantiate_demo()
	await _enter_battle(demo)
	## 战斗条「暂停」→ RunDemoModals.toggle_pause
	demo._btn_pause.pressed.emit()
	assert_true(demo._paused)
	assert_false(demo._playing)
	assert_true(demo._pause_card.visible)
	assert_false(demo._battle_bar.visible)
	## 暂停卡子节点顺序：标题 / 继续 / 放弃
	var resume_btn := demo._pause_panel.get_child(1) as Button
	assert_not_null(resume_btn)
	resume_btn.pressed.emit()
	assert_false(demo._paused)
	assert_true(demo._playing)
	assert_false(demo._pause_card.visible)
	assert_true(demo._battle_bar.visible)


func test_forfeit_button_settles_loss() -> void:
	var demo: Node = await _instantiate_demo()
	await _enter_battle(demo)
	demo._btn_pause.pressed.emit()
	var forfeit_btn := demo._pause_panel.get_child(2) as Button
	assert_not_null(forfeit_btn)
	forfeit_btn.pressed.emit()
	assert_false(demo._paused)
	assert_false(demo._pause_card.visible)
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.SETTLE)
	assert_eq(int(demo._run.snapshot()["hearts"]), demo._run._starting_hearts() - 1)


func test_settle_button_still_routed_to_end_chrome() -> void:
	var demo: Node = await _instantiate_demo()
	await _enter_battle(demo)
	assert_true(demo._run.forfeit_battle())
	demo._refresh_phase()
	await get_tree().process_frame
	assert_true(demo._settle_card.visible)
	## 结算主按钮接线：SETTLE 相位点击 = 回商店（RunEndChrome.handle_settle_pressed）
	demo._settle_btn.pressed.emit()
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP)
