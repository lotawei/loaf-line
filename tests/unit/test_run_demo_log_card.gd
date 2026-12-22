extends GutTest

## run_demo 战斗日志卡 + 战斗底栏（BattleLog / BattleDock / BattleBar / BtnLog）拆到
## view/run_demo_log_card.gd 后的契约：节点名 / 样式 / 位置 / 接线与拆分前一致；
## toggle / append 行为不变；跨文件字段读法不变。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func before_each() -> void:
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


func test_log_card_nodes_style_and_rect_match_original() -> void:
	var demo: Node = await _instantiate_demo()
	assert_not_null(demo._log_card, "BattleLog 卡存在")
	assert_not_null(demo._log, "RichTextLabel 存在")
	assert_eq(demo._log_card.name, "BattleLog")
	assert_eq(demo._log_card.get_parent(), demo._root)
	assert_eq(demo._log.get_parent(), demo._log_card)
	assert_true(demo._log_card.get_theme_stylebox("panel") is StyleBoxFlat)
	assert_eq(demo._log_card.position, RunDemoLayout.LOG_RECT.position)
	assert_eq(demo._log_card.size, RunDemoLayout.LOG_RECT.size)
	assert_true(demo._log.bbcode_enabled)
	assert_true(demo._log.scroll_following)
	assert_true(demo._log.clip_contents)
	assert_eq(demo._log.custom_minimum_size, Vector2(0, 62))
	assert_eq(demo._log.get_theme_font_size("normal_font_size"), UiThemeConfig.font_size("caption"))
	var col: Color = demo._log.get_theme_color("default_color")
	assert_almost_eq(col.a, 0.78, 0.001)
	assert_eq(demo._log.mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_battle_bar_builds_dock_and_three_buttons_in_order() -> void:
	var demo: Node = await _instantiate_demo()
	assert_eq(demo._battle_dock.name, "BattleDock")
	assert_false(demo._battle_dock.visible)
	assert_eq(demo._battle_dock.position, RunDemoLayout.BATTLE_DOCK_RECT.position)
	assert_eq(demo._battle_dock.size, RunDemoLayout.BATTLE_DOCK_RECT.size)
	assert_gt(demo._battle_dock.get_index(), demo._log_card.get_index(), "底栏在日志卡之后")
	assert_eq(demo._battle_bar.get_parent(), demo._root)
	assert_eq(demo._battle_bar.position, RunDemoLayout.BATTLE_BAR_RECT.position)
	assert_eq(demo._battle_bar.size, RunDemoLayout.BATTLE_BAR_RECT.size)
	assert_eq(demo._battle_bar.get_child_count(), 3)
	assert_eq(demo._battle_bar.get_child(0), demo._btn_pause)
	assert_eq(demo._battle_bar.get_child(1), demo._btn_speed)
	assert_eq(demo._battle_bar.get_child(2), demo._btn_log)
	assert_eq(demo._btn_log.name, "BtnLog")
	assert_eq(demo._btn_log.text, I18n.t("battle.log"))
	assert_eq(demo._btn_log.custom_minimum_size, Vector2(104, 44))
	assert_eq(demo._log_enabled, DebugOptions.battle_log_enabled())


func test_log_button_toggles_text_and_card_visibility_by_phase() -> void:
	var demo: Node = await _instantiate_demo()
	demo._log_enabled = true
	await _enter_battle(demo)
	assert_true(demo._log_card.visible, "战斗相位日志卡可见")
	demo._btn_log.pressed.emit()
	assert_false(demo._log_enabled)
	assert_eq(demo._btn_log.text, I18n.t("battle.log_off"))
	assert_false(demo._log_card.visible)
	## 关掉后 append 早退（原行为）：log_off 不写入
	demo._btn_log.pressed.emit()
	assert_true(demo._log_enabled)
	assert_eq(demo._btn_log.text, I18n.t("battle.log_on"))
	assert_true(demo._log_card.visible)
	assert_eq(demo._log_lines.back(), I18n.t("battle.oplog.log_on"))
	demo._btn_log.pressed.emit()
	assert_false(demo._log_enabled)
	assert_eq(demo._log_lines.back(), I18n.t("battle.oplog.log_on"), "log_off 不写入")


func test_append_keeps_last_three_lines_and_respects_disabled() -> void:
	var demo: Node = await _instantiate_demo()
	demo._log_enabled = true
	demo._log_lines.clear()
	demo._append_log("a")
	demo._append_log("b")
	demo._append_log("c")
	demo._append_log("d")
	assert_eq(demo._log_lines, ["b", "c", "d"])
	assert_eq(demo._log.text, "b\nc\nd")
	demo._log_enabled = false
	demo._append_log("e")
	assert_eq(demo._log_lines, ["b", "c", "d"], "未开启不记")
	assert_eq(demo._log.text, "b\nc\nd")


func test_run_demo_delegates_and_external_fields_unchanged() -> void:
	var demo: Node = await _instantiate_demo()
	demo._log_enabled = true
	demo._toggle_log()
	assert_false(demo._log_enabled, "run_demo._toggle_log 委托 RunDemoLogCard.toggle")
	demo._toggle_log()
	assert_true(demo._log_enabled)
	demo._append_log("delegate-line")
	assert_eq(demo._log_lines.back(), "delegate-line")
	## run_demo_phase / run_save_bridge 读的 _log_lines/_log_card/_log 字段仍在 demo 上
	assert_true("_log_lines" in demo)
	assert_true("_log_card" in demo)
	assert_true("_log" in demo)
	assert_true("_btn_log" in demo)
