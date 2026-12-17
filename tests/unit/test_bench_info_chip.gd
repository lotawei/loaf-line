extends GutTest

## 备战席「?」小签：商店与上阵备战席有内容的格子左上角有货架同款方形「?」，空格没有。
## 点「?」只开该格说明，不改选中、不装备、不上阵、不换位、不撤回。
## 全部用 SubViewport 投递真实鼠标按下/抬起，走完整 GUI 命中，不直接调用处理函数。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _mouse(pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	return e


func _setup() -> Array:
	var sv := SubViewport.new()
	sv.size = Vector2i(720, 1560)
	sv.handle_input_locally = true
	add_child_autofree(sv)
	var demo: Node = RUN_DEMO.instantiate()
	sv.add_child(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	await _settle()
	return [sv, demo]


func _settle() -> void:
	for _i in 3:
		await get_tree().process_frame


func _click(sv: SubViewport, pos: Vector2) -> void:
	sv.push_input(_mouse(true, pos), true)
	await get_tree().process_frame
	sv.push_input(_mouse(false, pos), true)
	await _settle()


func _center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _dismiss(sv: SubViewport) -> void:
	## 详情模态层：点卡片外的遮罩即关（遮罩全屏，任意卡片外点都落在遮罩上）。
	await _click(sv, Vector2(40, 300))


func _body_point(btn: Button) -> Vector2:
	## 格子本身的点击点：偏右下，避开左上角「?」。
	var r := btn.get_global_rect()
	return r.position + Vector2(r.size.x * 0.62, r.size.y * 0.55)


func _live_children(row: Node) -> Array:
	var out: Array = []
	for c in row.get_children():
		if not c.is_queued_for_deletion():
			out.append(c)
	return out


func _bench_buttons(demo: Node, _lineup: bool) -> Array:
	## LINEUP 中间页已取消：商店与「上阵」共用商店底部这一条备战席。
	return _live_children(demo._shop_bench_row)


func _bench_button(demo: Node, index: int, lineup: bool = false) -> Button:
	return _bench_buttons(demo, lineup)[index] as Button


func _chip(btn: Button) -> Button:
	return btn.get_node_or_null("InfoChip") as Button


func _slot_button(demo: Node, slot: int) -> Button:
	for c in (demo._player_slots[slot] as Node).get_children():
		if c is Button:
			return c
	return null


func _panel(demo: Node) -> SkillInfoPanel:
	return demo._skill_info.panel


func _bench_ids(run: RunLoop) -> Array:
	var out: Array = []
	for i in run.bench_count():
		var p: Dictionary = run.bench_piece(i)
		out.append("%s/%s" % [str(p.get("unit_id", "")), str(p.get("item_id", ""))])
	return out


func _field_ids(run: RunLoop) -> Array:
	var out: Array = []
	for slot in Board.SLOT_COUNT:
		out.append(run.field_unit_id(slot))
	return out


func _to_lineup(demo: Node) -> void:
	## 旧「上阵」入口：go_to_lineup 后由 view 统一收回商店（不再展示 LINEUP 屏）。
	var run: RunLoop = demo._run
	assert_true(run.go_to_lineup())
	demo._clear_selection()
	demo._refresh_phase()
	await _settle()


func _merge_overflow_items(demo: Node) -> void:
	## 与 test_bench_overflow_view 相同的造数：三合一后多余饰品回备战席，得到纯饰品格。
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	run.debug("equip_item", {"slot": Board.Slot.FRONT_RIGHT, "item_id": "old_box"})
	for _i in RunLoop.BENCH_SLOT_COUNT - 1:
		run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})
	run.debug("equip_bench_item", {"index": run.bench_count() - 1, "item_id": "dried_fish"})
	run.place_from_bench(run.bench_count() - 1, Board.Slot.BACK_LEFT)
	demo._refresh_phase()


func _loose_indices(run: RunLoop) -> Array:
	var out: Array = []
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "":
			out.append(i)
	return out


func _assert_bench_chips(demo: Node, lineup: bool, label: String) -> void:
	var run: RunLoop = demo._run
	var buttons := _bench_buttons(demo, lineup)
	assert_gt(buttons.size(), run.bench_count(), "%s：应同时有有内容的格子和空格" % label)
	for i in buttons.size():
		var btn := buttons[i] as Button
		var chip := _chip(btn)
		if i < run.bench_count():
			assert_not_null(chip, "%s：备战席第 %d 格有内容，应有「?」" % [label, i])
			if chip == null:
				continue
			assert_eq((_face(chip) as Button).text, "?")
			var cr := _face(chip).get_global_rect()
			var br := btn.get_global_rect()
			assert_lt(cr.position.x - br.position.x, br.size.x * 0.5, "%s：「?」应在格子左上角" % label)
			assert_lt(cr.position.y - br.position.y, br.size.y * 0.5, "%s：「?」应在格子左上角" % label)
			assert_almost_eq(cr.size.x, cr.size.y, 4.0, "%s：「?」应是方形小签" % label)
			var sb := _face(chip).get_theme_stylebox("normal") as StyleBoxFlat
			assert_not_null(sb, "%s：「?」应使用扁平圆角方形小签" % label)
			if sb != null:
				assert_eq(str(sb.get_meta("flat", "")), "mini_chip")
				assert_eq(sb.border_width_left + sb.border_width_top, 0, "%s：小签无描边" % label)
				assert_eq(
					sb.corner_radius_top_left,
					UiThemeConfig.radius("sm"),
					"%s：小签是小圆角方签，不是圆徽章" % label
				)
				assert_eq(sb.shadow_size, UiThemeConfig.shadow_small_blur(), "%s：小签带小柔影" % label)
		else:
			assert_null(chip, "%s：空格「+」不应有「?」" % label)


func test_shop_bench_filled_slots_have_chip_and_empty_slots_do_not() -> void:
	var a := await _setup()
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	demo._refresh_phase()
	await _settle()
	_assert_bench_chips(demo, false, "商店")


func test_lineup_bench_filled_slots_have_chip_and_empty_slots_do_not() -> void:
	var a := await _setup()
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	await _to_lineup(demo)
	_assert_bench_chips(demo, true, "上阵")


func test_shop_bench_loose_item_slot_has_chip() -> void:
	var a := await _setup()
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	_merge_overflow_items(demo)
	await _settle()
	var loose := _loose_indices(run)
	assert_gt(loose.size(), 0, "前提：备战席有纯饰品")
	for i in loose:
		assert_not_null(_chip(_bench_button(demo, int(i))), "纯饰品格也应有「?」")


func test_bench_keeps_small_slots_and_title() -> void:
	var a := await _setup()
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	demo._refresh_phase()
	await _settle()
	var btn := _bench_button(demo, 0)
	assert_almost_eq(btn.size.x, BenchRowView.SLOT_WIDTH, 1.0, "备战席仍是小格子")
	assert_lt(btn.size.y, 120.0, "备战席不要改成货架大卡片")


func test_click_bench_chip_opens_info_without_changing_selection() -> void:
	for lineup in [false, true]:
		var a := await _setup()
		var sv: SubViewport = a[0]
		var demo: Node = a[1]
		var run: RunLoop = demo._run
		assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
		assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
		if lineup:
			await _to_lineup(demo)
		else:
			demo._refresh_phase()
			await _settle()
		var label := "上阵" if lineup else "商店"
		var before := _bench_ids(run)
		var chip := _chip(_bench_button(demo, 1, lineup))
		assert_not_null(chip, "%s：备战席第 1 格应有「?」" % label)
		if chip == null:
			continue
		await _click(sv, _center(chip))
		assert_true(_panel(demo).is_open(), "%s：点「?」应打开说明" % label)
		assert_true(_panel(demo).get_title_text().find("水獭") >= 0, "%s：说明应是该格水獭" % label)
		assert_eq(demo._selected_bench, -1, "%s：点「?」不应选中该格" % label)
		assert_eq(_bench_ids(run), before, "%s：点「?」不应改变备战席" % label)
		## 关掉遮罩后短按第 0 格选中（短按不弹面板）
		await _dismiss(sv)
		assert_false(_panel(demo).is_open(), "%s：点遮罩应关闭说明" % label)
		await _click(sv, _body_point(_bench_button(demo, 0, lineup)))
		assert_eq(demo._selected_bench, 0, "%s：关掉说明后短按格子应选中" % label)
		assert_false(_panel(demo).is_open(), "%s：短按选中不弹说明" % label)
		## 已选中第 0 格时，点第 1 格「?」：选中仍是第 0 格，说明换成第 1 格
		chip = _chip(_bench_button(demo, 1, lineup))
		assert_not_null(chip)
		if chip == null:
			continue
		await _click(sv, _center(chip))
		assert_eq(demo._selected_bench, 0, "%s：点别格「?」不应改变当前选中" % label)
		assert_true(_panel(demo).is_open())
		assert_true(_panel(demo).get_title_text().find("水獭") >= 0, "%s：说明应换成该格水獭" % label)
		assert_eq(_bench_ids(run), before)
		assert_eq(_field_ids(run), ["", "", "", "", ""], "%s：点「?」不应上阵" % label)


func test_click_loose_item_chip_opens_item_info_without_equipping() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	_merge_overflow_items(demo)
	await _settle()
	var loose := _loose_indices(run)
	assert_gt(loose.size(), 0, "前提：备战席有纯饰品")
	if loose.is_empty():
		return
	var li := int(loose[0])
	## 先选中一只备战席棋子
	var unit_idx := -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) != "":
			unit_idx = i
			break
	await _click(sv, _body_point(_bench_button(demo, unit_idx)))
	assert_eq(demo._selected_bench, unit_idx)
	var before := _bench_ids(run)
	var chip := _chip(_bench_button(demo, li))
	assert_not_null(chip, "纯饰品格应有「?」")
	if chip == null:
		return
	await _click(sv, _center(chip))
	assert_eq(demo._selected_bench, unit_idx, "点纯饰品「?」不应改变选中")
	assert_eq(_bench_ids(run), before, "点纯饰品「?」不应装备")
	assert_true(_panel(demo).is_open(), "点纯饰品「?」应打开饰品说明")


func test_click_bench_chip_does_not_recall_selected_field_unit() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	await _to_lineup(demo)
	await _click(sv, _center(_slot_button(demo, Board.Slot.FRONT_LEFT)))
	assert_eq(demo._selected_field, Board.Slot.FRONT_LEFT, "前提：选中场上水獭")
	var chip := _chip(_bench_button(demo, 0, true))
	assert_not_null(chip, "上阵备战席应有「?」")
	if chip == null:
		return
	await _click(sv, _center(chip))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "点「?」不应撤回")
	assert_eq(demo._selected_field, Board.Slot.FRONT_LEFT, "点「?」不应改变场上选中")
	assert_true(_panel(demo).is_open())
	assert_true(_panel(demo).get_title_text().find("麻雀") >= 0)


func test_click_bench_body_selects_then_same_deselects_without_panel() -> void:
	for lineup in [false, true]:
		var a := await _setup()
		var sv: SubViewport = a[0]
		var demo: Node = a[1]
		var run: RunLoop = demo._run
		assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
		if lineup:
			await _to_lineup(demo)
		else:
			demo._refresh_phase()
			await _settle()
		var label := "上阵" if lineup else "商店"
		await _click(sv, _body_point(_bench_button(demo, 0, lineup)))
		assert_eq(demo._selected_bench, 0, "%s：点格子本身应选中" % label)
		assert_false(_panel(demo).is_open(), "%s：短按只选中，不弹说明" % label)
		await _click(sv, _body_point(_bench_button(demo, 0, lineup)))
		assert_eq(demo._selected_bench, -1, "%s：再点同一只取消选中" % label)
		assert_false(_panel(demo).is_open(), "%s：取消选中也不弹说明" % label)


func test_after_chip_info_click_board_places_selected_bench_by_original_rule() -> void:
	for lineup in [false, true]:
		var a := await _setup()
		var sv: SubViewport = a[0]
		var demo: Node = a[1]
		var run: RunLoop = demo._run
		assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
		assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
		if lineup:
			await _to_lineup(demo)
		else:
			demo._refresh_phase()
			await _settle()
		var label := "上阵" if lineup else "商店"
		## 先点格子本身选中麻雀
		await _click(sv, _body_point(_bench_button(demo, 0, lineup)))
		assert_eq(demo._selected_bench, 0)
		## 点另一格「?」看说明，选中仍是麻雀
		var chip := _chip(_bench_button(demo, 1, lineup))
		assert_not_null(chip, "%s：备战席第 1 格应有「?」" % label)
		if chip == null:
			continue
		await _click(sv, _center(chip))
		assert_eq(demo._selected_bench, 0)
		assert_true(_panel(demo).is_open(), "%s：点「?」仍应打开说明" % label)
		## 面板是模态遮罩：先点遮罩关掉，再点棋盘空格才上阵
		await _dismiss(sv)
		assert_false(_panel(demo).is_open(), "%s：点遮罩关闭说明" % label)
		await _click(sv, _center(_slot_button(demo, Board.Slot.BACK_LEFT)))
		assert_eq(
			run.field_unit_id(Board.Slot.BACK_LEFT), "sparrow_chorus", "%s：关掉说明后点棋盘应上阵选中的棋" % label
		)


func test_after_chip_info_click_other_bench_slot_selects_by_original_rule() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	demo._refresh_phase()
	await _settle()
	var chip := _chip(_bench_button(demo, 0))
	assert_not_null(chip, "备战席第 0 格应有「?」")
	if chip == null:
		return
	await _click(sv, _center(chip))
	assert_true(_panel(demo).is_open())
	assert_eq(demo._selected_bench, -1)
	## 面板是模态的：点遮罩先关掉说明，再短按另一格才选中
	await _dismiss(sv)
	assert_false(_panel(demo).is_open(), "点遮罩关闭说明")
	await _click(sv, _body_point(_bench_button(demo, 1)))
	assert_eq(demo._selected_bench, 1, "关掉说明后点另一格本身应选中")
	assert_false(_panel(demo).is_open(), "短按选中不弹说明")


func test_after_chip_info_click_empty_bench_recalls_selected_field_unit() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	await _to_lineup(demo)
	await _click(sv, _center(_slot_button(demo, Board.Slot.FRONT_LEFT)))
	assert_eq(demo._selected_field, Board.Slot.FRONT_LEFT)
	## 选中后备战席会重画，重新取当前的「?」
	var chip := _chip(_bench_button(demo, 0, true))
	assert_not_null(chip, "上阵备战席应有「?」")
	if chip == null:
		return
	await _click(sv, _center(chip))
	assert_eq(demo._selected_field, Board.Slot.FRONT_LEFT)
	## 面板是模态的：先点遮罩关掉，再点备战席空格才撤回
	await _dismiss(sv)
	assert_false(_panel(demo).is_open(), "点遮罩关闭说明")
	var empty_btn := _bench_button(demo, run.bench_count(), true)
	assert_true(empty_btn.has_meta("bench_empty"), "前提：下一格是空格")
	await _click(sv, _center(empty_btn))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "", "关掉说明后点空格应按原规则撤回")
	assert_eq(run.bench_count(), 2)


func _face(chip: Button) -> Control:
	## 「?」的可见外观：命中区与外观分开时是子节点 InfoChipFace，否则就是小签本身。
	var face := chip.get_node_or_null("InfoChipFace") as Control
	return face if face != null else chip


func _outside_face_in_slot(face: Control) -> Vector2:
	## 外观右侧 8px、与外观同高的中线：在外观之外，仍在本格左上区域。
	var fr := face.get_global_rect()
	return Vector2(fr.end.x + 8.0, fr.get_center().y)


func test_bench_chip_hit_area_is_larger_than_face_and_stays_in_slot() -> void:
	for lineup in [false, true]:
		var a := await _setup()
		var demo: Node = a[1]
		var run: RunLoop = demo._run
		assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
		assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
		if lineup:
			await _to_lineup(demo)
		else:
			demo._refresh_phase()
			await _settle()
		var label := "上阵" if lineup else "商店"
		var b0 := _bench_button(demo, 0, lineup)
		var b1 := _bench_button(demo, 1, lineup)
		var chip := _chip(b0)
		assert_not_null(chip, "%s：备战席第 0 格应有「?」" % label)
		if chip == null:
			continue
		var face := _face(chip)
		var fr := face.get_global_rect()
		var hr := chip.get_global_rect()
		var br := b0.get_global_rect()
		assert_almost_eq(fr.size.x, 20.0, 1.0, "%s：外观宽已弱化到约 20" % label)
		## 字号 small(12) 后按钮行高可能把外观从 20 撑到 ~21，仍须是小方形签
		assert_between(fr.size.y, 20.0, 25.0, "%s：外观高约 20~24" % label)
		assert_gte(hr.size.x, 40.0, "%s：「?」可点宽应至少 40" % label)
		assert_gte(hr.size.y, 40.0, "%s：「?」可点高应至少 40" % label)
		assert_true(hr.encloses(fr), "%s：可点区域应包住外观" % label)
		assert_true(br.encloses(hr), "%s：可点区域应留在本格内" % label)
		assert_false(hr.has_point(_body_point(b0)), "%s：可点区域不应盖住格子主体点击点" % label)
		assert_true(hr.has_point(_outside_face_in_slot(face)), "%s：外观外的点应在可点区域内" % label)
		assert_lte(hr.end.x, b1.get_global_rect().position.x, "%s：可点区域不应伸进相邻格" % label)
		## 弱化档：常态淡纸半透明底 + 半透明墨字，不再 5 个一样抢眼
		var face_sb := face.get_theme_stylebox("normal") as StyleBoxFlat
		assert_not_null(face_sb)
		if face_sb != null:
			assert_lte(face_sb.bg_color.a, 0.7, "%s：「?」常态底要淡" % label)
		var chip_ink := face.get_theme_color("font_color")
		assert_lt(chip_ink.a, 0.75, "%s：「?」常态字要淡" % label)


func test_click_outside_bench_chip_face_inside_hit_area_only_opens_info() -> void:
	for lineup in [false, true]:
		var a := await _setup()
		var sv: SubViewport = a[0]
		var demo: Node = a[1]
		var run: RunLoop = demo._run
		assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
		assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
		if lineup:
			await _to_lineup(demo)
		else:
			demo._refresh_phase()
			await _settle()
		var label := "上阵" if lineup else "商店"
		var before := _bench_ids(run)
		var b1 := _bench_button(demo, 1, lineup)
		var chip := _chip(b1)
		assert_not_null(chip, "%s：备战席第 1 格应有「?」" % label)
		if chip == null:
			continue
		var face := _face(chip)
		var p := _outside_face_in_slot(face)
		assert_false(face.get_global_rect().has_point(p), "前提：点击点在外观之外")
		await _click(sv, p)
		assert_true(_panel(demo).is_open(), "%s：点外观外的可点区域应打开说明" % label)
		assert_true(_panel(demo).get_title_text().find("水獭") >= 0, "%s：说明应是该格水獭" % label)
		assert_eq(demo._selected_bench, -1, "%s：点外观外的可点区域不应选中该格" % label)
		assert_eq(_bench_ids(run), before)
		## 先关掉遮罩，再短按第 0 格选中
		await _dismiss(sv)
		assert_false(_panel(demo).is_open(), "%s：点遮罩关闭说明" % label)
		await _click(sv, _body_point(_bench_button(demo, 0, lineup)))
		assert_eq(demo._selected_bench, 0)
		assert_false(_panel(demo).is_open(), "%s：短按选中不弹说明" % label)
		## 已选中第 0 格时，点第 1 格外观外的可点区域：选中仍是第 0 格
		b1 = _bench_button(demo, 1, lineup)
		chip = _chip(b1)
		assert_not_null(chip)
		if chip == null:
			continue
		await _click(sv, _outside_face_in_slot(_face(chip)))
		assert_eq(demo._selected_bench, 0, "%s：点别格外观外的可点区域不应改变当前选中" % label)
		assert_true(_panel(demo).get_title_text().find("水獭") >= 0, "%s：说明应换成该格水獭" % label)
		assert_eq(_bench_ids(run), before)
		assert_eq(_field_ids(run), ["", "", "", "", ""], "%s：不应上阵" % label)
