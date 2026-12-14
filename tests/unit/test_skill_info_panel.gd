extends GutTest

## 技能说明面板交互：商店「?」不买入；选中即出说明；敌方/战斗只读。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _live_shop_buttons(demo: Node) -> Array:
	var out: Array = []
	for c in demo._shop_row.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _find_unit_offer_index(run: RunLoop, unit_id: String) -> int:
	var offers: Array = run.shop_offers()
	for i in offers.size():
		var o: Dictionary = offers[i]
		if str(o.get("unit_id", "")) == unit_id and not bool(o.get("sold", false)):
			return i
	return -1


func _ensure_hamster_offer(demo: Node) -> int:
	var run: RunLoop = demo._run
	var idx := _find_unit_offer_index(run, "hamster_cheek")
	if idx >= 0:
		return idx
	## 强制塞一只仓鼠到货架 0（未售、未冻）
	var offers: Array = run.shop_offers()
	assert_gt(offers.size(), 0)
	offers[0] = {
		"unit_id": "hamster_cheek",
		"item_id": "",
		"name": "仓鼠腮帮",
		"price": 1,
		"sold": false,
		"frozen": false,
	}
	## shop_offers 返回副本；写回内部
	run._shop[0] = offers[0]
	demo._refresh_phase()
	return 0


func test_shop_info_chip_is_square_question_not_round_badge() -> void:
	var demo := _demo()
	await get_tree().process_frame
	var idx := _ensure_hamster_offer(demo)
	await get_tree().process_frame
	var buttons := _live_shop_buttons(demo)
	assert_gt(buttons.size(), idx)
	var btn: Button = buttons[idx]
	var chip: Button = btn.get_node_or_null("InfoChip") as Button
	assert_not_null(chip, "货架卡左上角应有 InfoChip")
	assert_eq(chip.text, "?")
	## 方形小签：圆角远小于宽高一半（不是圆徽章）
	var style := chip.get_theme_stylebox("normal")
	assert_true(style is StyleBoxTexture, "像素小签用 9-slice 贴图")
	var tex_style := style as StyleBoxTexture
	assert_eq(str(tex_style.get_meta("pixel", "")), "chip_paper")
	var min_side := mini(chip.custom_minimum_size.x, chip.custom_minimum_size.y)
	assert_lt(tex_style.texture_margin_left, min_side * 0.5, "小切边，不要圆徽章")
	assert_eq(tex_style.texture_margin_left, tex_style.texture_margin_top)
	## 与「冻」对称：Info 在左上，Freeze 在右上
	var freeze: Button = btn.get_node_or_null("FreezeChip") as Button
	assert_not_null(freeze)
	## Info 锚在左上（offset 正），Freeze 锚在右上（offset 负）
	assert_gt(chip.anchor_left + chip.offset_left, -0.1)
	assert_lt(freeze.offset_left, 0.0)


func test_shop_question_opens_info_without_buying() -> void:
	var demo := _demo()
	await get_tree().process_frame
	var run: RunLoop = demo._run
	var gold_before := int(run.snapshot()["gold"])
	var bench_before := run.bench_count()
	var idx := _ensure_hamster_offer(demo)
	await get_tree().process_frame
	var btn: Button = _live_shop_buttons(demo)[idx]
	var chip: Button = btn.get_node("InfoChip")
	chip.pressed.emit()
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["gold"]), gold_before, "点?不扣金")
	assert_eq(run.bench_count(), bench_before, "点?不买入")
	var panel: SkillInfoPanel = demo._skill_info.panel
	assert_true(panel.is_open())
	assert_true(panel.get_title_text().find("仓鼠腮帮") >= 0)
	assert_true(panel.has_buy_button())


func test_shop_card_press_still_buys() -> void:
	var demo := _demo()
	await get_tree().process_frame
	var run: RunLoop = demo._run
	var gold_before := int(run.snapshot()["gold"])
	var idx := _ensure_hamster_offer(demo)
	await get_tree().process_frame
	var btn: Button = _live_shop_buttons(demo)[idx]
	btn.pressed.emit()
	await get_tree().process_frame
	assert_lt(int(run.snapshot()["gold"]), gold_before, "点卡仍买入")


func test_select_bench_does_not_open_info_and_long_press_opens_readonly() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 3})))
	demo._refresh_phase()
	await get_tree().process_frame
	demo._on_bench_pressed(0)
	await get_tree().process_frame
	var panel: SkillInfoPanel = demo._skill_info.panel
	assert_eq(demo._selected_bench, 0, "短按备战席棋子应选中")
	assert_false(panel.is_open(), "短按只选中，不弹技能面板")
	## 再点同一只：取消选中；也不弹面板
	demo._on_bench_pressed(0)
	await get_tree().process_frame
	assert_eq(demo._selected_bench, -1)
	assert_false(panel.is_open(), "取消选中不弹面板")
	## 详情只由长按 / 「?」打开，且是只读
	demo._skill_info.open_bench_slot(0)
	await get_tree().process_frame
	assert_true(panel.is_open(), "长按 / 「?」应打开详情")
	assert_true(panel.get_title_text().find("水獭毛巾") >= 0)
	assert_false(panel.has_buy_button(), "备战席详情不要买入按钮")
	assert_eq(demo._selected_bench, -1, "开详情不改选中")
	panel.close_panel()
	await get_tree().process_frame
	assert_false(panel.is_open())


func test_info_panel_is_modal_and_blocks_place_until_closed() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	demo._refresh_phase()
	await get_tree().process_frame
	demo._on_bench_pressed(0)
	await get_tree().process_frame
	assert_eq(demo._selected_bench, 0)
	demo._skill_info.open_bench_slot(0)
	await get_tree().process_frame
	assert_true(demo._skill_info.panel.is_open())
	## 面板打开时底层棋盘被遮罩拦住：直接走布阵入口也不生效
	demo._on_player_slot_pressed(Board.Slot.FRONT_LEFT)
	await get_tree().process_frame
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "", "详情面板打开时底层落子应被拦住")
	assert_true(demo._skill_info.panel.is_open())
	## 关闭后选中仍在，先点再点照常
	demo._skill_info.panel.close_panel()
	await get_tree().process_frame
	demo._on_player_slot_pressed(Board.Slot.FRONT_LEFT)
	await get_tree().process_frame
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel")


func test_enemy_slot_readonly_info_does_not_change_lineup() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	assert_true(run.go_to_lineup())
	demo._refresh_phase()
	await get_tree().process_frame
	var enemy_slot := -1
	var enemy_unit := ""
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = run.enemy_field_piece(slot)
		if str(piece.get("unit_id", "")) != "":
			enemy_slot = slot
			enemy_unit = str(piece.get("unit_id", ""))
			break
	assert_gte(enemy_slot, 0, "上阵应有敌方棋子")
	var field_before := run.field_unit_id(Board.Slot.FRONT_LEFT)
	demo._on_board_slot_long_press(false, enemy_slot)
	await get_tree().process_frame
	assert_true(demo._skill_info.panel.is_open(), "长按敌方棋子看只读详情")
	assert_true(
		demo._skill_info.panel.get_title_text().find(RunNames.unit(demo._catalog, enemy_unit)) >= 0
	)
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), field_before, "敌方只读不改布阵")
	assert_eq(demo._selected_field, -1)
	assert_eq(demo._selected_bench, -1)


func test_battle_long_press_opens_readonly_without_pausing() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	demo._refresh_phase()
	await get_tree().process_frame
	assert_false(demo._paused)
	demo._on_board_slot_long_press(true, Board.Slot.FRONT_LEFT)
	await get_tree().process_frame
	var panel: SkillInfoPanel = demo._skill_info.panel
	assert_true(panel.is_open())
	assert_true(panel.get_title_text().find("水獭毛巾") >= 0)
	assert_false(panel.has_buy_button())
	assert_false(demo._paused, "战斗中看说明不暂停")
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE)


func test_panel_floats_in_upper_half() -> void:
	var demo := _demo()
	await get_tree().process_frame
	var idx := _ensure_hamster_offer(demo)
	await get_tree().process_frame
	var chip: Button = (_live_shop_buttons(demo)[idx] as Button).get_node("InfoChip")
	chip.pressed.emit()
	await get_tree().process_frame
	var panel: SkillInfoPanel = demo._skill_info.panel
	assert_true(panel.is_open())
	var card: Control = panel.get_card()
	assert_not_null(card)
	## 商店的我方棋盘在上半部：面板改停在棋盘下方，底部仍在备战席之上
	assert_gte(card.global_position.y, 662.0, "商店面板顶部应在我方棋子格之下")
	assert_lt(card.global_position.y + card.size.y, 1235.0, "商店面板底部应在备战席之上")
