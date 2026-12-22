extends GutTest

## 棋盘 / 备战席 点击、长按入口与开战入口拆到 view/run_demo_tap_actions.gd 后的契约：
## 敌方格短按无操作、我方短按选格/落子/交换/移动、长按开只读详情不改选中、
## 开战入口空场 toast 与成功进 BATTLE 重置状态；run_demo 委托与外部字段不变。
## 同批把 _build_ui 原样迁到 view/run_demo_ui_build.gd（run_demo.gd ≤520 行），
## 节点名 / 挂载顺序 / 字段赋值不变。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	return demo


func _skip_event(demo: Node) -> void:
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	demo._refresh_phase()


func test_enemy_slot_press_and_board_routing_are_noop() -> void:
	var demo := await _demo()
	_skip_event(demo)
	var log_before: int = demo._log_lines.size()
	demo._on_enemy_slot_pressed(0)
	demo._on_board_slot_pressed(false, 0)
	assert_eq(demo._selected_field, -1, "短按敌方不改我方选中")
	assert_eq(demo._selected_bench, -1)
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP, "相位不变")
	assert_eq(demo._log_lines.size(), log_before, "不写日志")
	assert_false(demo._toast.is_active(), "不弹提示")


func test_player_board_press_places_swaps_moves_and_clears() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	_skip_event(demo)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1, "skip_merge": true})
	demo._refresh_phase()
	## 备战席选中 → 点棋盘空格落子
	demo._selected_bench = 0
	demo._on_board_slot_pressed(true, Board.Slot.FRONT_LEFT)
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "短按棋盘落子")
	assert_eq(demo._selected_bench, -1, "落子后清选中")
	demo._selected_bench = 0
	demo._on_player_board_pressed(Board.Slot.FRONT_RIGHT)
	assert_eq(run.field_unit_id(Board.Slot.FRONT_RIGHT), "hamster_cheek")
	## 选中前左 → 点已占前右 = 交换
	demo._selected_field = Board.Slot.FRONT_LEFT
	demo._on_player_board_pressed(Board.Slot.FRONT_RIGHT)
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "hamster_cheek", "交换后前左")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_RIGHT), "otter_towel", "交换后前右")
	assert_eq(demo._selected_field, -1)
	## 选中前左 → 点空后左 = 移动
	demo._selected_field = Board.Slot.FRONT_LEFT
	demo._on_board_slot_pressed(true, Board.Slot.BACK_LEFT)
	assert_eq(run.field_unit_id(Board.Slot.BACK_LEFT), "hamster_cheek", "移动到空位")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "")
	## 再点同一格 = 取消选中
	demo._selected_field = Board.Slot.BACK_LEFT
	demo._on_player_board_pressed(Board.Slot.BACK_LEFT)
	assert_eq(demo._selected_field, -1, "再点同一格取消选中")


func test_long_press_opens_readonly_detail_and_keeps_selection() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	_skip_event(demo)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	demo._refresh_phase()
	demo._selected_field = Board.Slot.FRONT_RIGHT
	demo._on_board_slot_long_press(true, Board.Slot.FRONT_LEFT)
	assert_true(demo._skill_info != null and demo._skill_info.panel.is_open(), "长按开只读详情")
	assert_eq(demo._selected_field, Board.Slot.FRONT_RIGHT, "长按不改选中")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "长按不落子")
	demo._skill_info.close_panel()
	## 敌方长按与玩家长按各自的入口同样打开只读详情
	demo._on_player_slot_long_press(Board.Slot.FRONT_LEFT)
	assert_true(demo._skill_info.panel.is_open(), "玩家长按入口")
	demo._skill_info.close_panel()
	## 商店相位敌方格不可看详情（仅布阵/战斗相位），长按入口保持无操作、不改选中
	demo._selected_field = Board.Slot.FRONT_RIGHT
	demo._on_enemy_slot_long_press(Board.Slot.FRONT_LEFT)
	assert_false(demo._skill_info.panel.is_open(), "商店相位敌方只读详情不打开")
	assert_eq(demo._selected_field, Board.Slot.FRONT_RIGHT, "敌方长按不改选中")


func test_start_fight_empty_toast_and_success_resets_state() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	_skip_event(demo)
	demo._on_fight()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP, "空场不开战")
	assert_eq(demo._toast.line_text(), RunPhaseChrome.empty_field_fight_hint(), "空场 toast")
	## 有棋但事件未处理 → go_to_lineup 被挡，停在商店
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	demo._refresh_phase()
	var demo2 := await _demo()
	var run2: RunLoop = demo2._run
	run2.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	assert_true(run2.auto_place_best() > 0)
	demo2._refresh_phase()
	demo2._on_fight()
	assert_eq(int(run2.snapshot()["phase"]), RunLoop.Phase.SHOP, "事件未处理不开战")
	## 正常开战：进 BATTLE 且表现状态重置
	var demo3 := await _demo()
	var run3: RunLoop = demo3._run
	_skip_event(demo3)
	run3.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	assert_true(run3.auto_place_best() > 0)
	demo3._refresh_phase()
	demo3._selected_bench = 0
	demo3._event_cursor = 5
	demo3._highlight["0:0"] = true
	demo3._bubble_text["0:0"] = "hi"
	demo3._on_fight()
	assert_eq(int(run3.snapshot()["phase"]), RunLoop.Phase.BATTLE, "开战进 BATTLE")
	assert_true(demo3._pre_battle_field.has(Board.Slot.FRONT_LEFT), "记录开战前站位快照")
	assert_eq(demo3._selected_bench, -1, "开战清选中")
	assert_eq(demo3._highlight.size(), 0)
	assert_eq(demo3._status_overlay.size(), 0)
	assert_eq(demo3._bubble_text.size(), 0)
	assert_eq(demo3._float_text.size(), 0)
	assert_eq(demo3._log_lines.back(), I18n.t("battle.oplog.battle_start"), "开战流水")


func test_run_demo_delegates_and_fields_contract() -> void:
	var demo := await _demo()
	assert_true("_run" in demo and "_skill_info" in demo and "_playback" in demo)
	assert_true("_pre_battle_field" in demo and "_fx" in demo and "_vfx" in demo)
	## 直调静态入口与 demo 委托等价
	RunDemoTapActions.enemy_slot_pressed(demo, 0)
	demo._on_board_slot_pressed(false, 0)
	assert_eq(demo._selected_field, -1)
	## 有棋时 RunDemoShopActions.shop_cta 仍走 demo._on_fight() → RunDemoTapActions.start_fight
	_skip_event(demo)
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	assert_true(run.auto_place_best() > 0)
	demo._refresh_phase()
	demo._on_fight()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE)


func test_ui_build_extracted_keeps_nodes_and_field_wiring() -> void:
	var demo := await _demo()
	var bg := demo.get_node_or_null("PaperBg")
	var canvas: Control = demo._canvas
	assert_not_null(bg, "背景节点仍在")
	assert_not_null(canvas)
	assert_eq(canvas.name, "LogicalCanvas")
	assert_true(bg.get_index() < canvas.get_index(), "背景在逻辑画布之下")
	assert_eq(canvas.get_parent(), demo)
	assert_eq(demo._root.name, "SafeRoot")
	assert_eq(demo._root.get_parent(), canvas)
	assert_eq(demo._hud_layer.name, "HudLayer")
	assert_eq(demo._hud_layer.get_parent(), canvas)
	assert_not_null(demo._hud_bar)
	assert_not_null(demo._toast)
	assert_eq(demo._story_beat_toast.get_parent(), canvas)
	assert_not_null(demo._battle_exit)
	assert_not_null(demo._skill_banner)
	assert_eq(demo._skill_stage.get_parent().name, "ArenaStage")
	assert_eq(demo._skill_stage.get_parent().get_parent(), demo._board_block)
	assert_eq(demo._board_wrap, demo._board_block, "兼容字段仍指向棋盘根")
	assert_not_null(demo._shop_sheet)
	assert_eq(demo._shop_card, demo._shop_sheet.card)
	assert_eq(demo._btn_shop_cta, demo._shop_sheet.go)
	assert_eq(demo._event_label, demo._shop_sheet.event_label)
	assert_eq(demo._btn_accept_event, demo._shop_sheet.accept)
	assert_eq(demo._btn_skip_event, demo._shop_sheet.skip)
	assert_not_null(demo._log_card)
	assert_not_null(demo._battle_bar)
	assert_not_null(demo._modal_layer)
	## 玩家格子按钮接线仍落到 tap 入口（ArenaBoard 回调绑定 demo 方法）
	assert_eq(demo._enemy_slots.size(), Board.SLOT_COUNT)
	assert_eq(demo._player_slots.size(), Board.SLOT_COUNT)
	var run: RunLoop = demo._run
	_skip_event(demo)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	demo._refresh_phase()
	demo._selected_bench = 0
	demo._on_player_board_pressed(Board.Slot.FRONT_LEFT)
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "落子接线正常")
