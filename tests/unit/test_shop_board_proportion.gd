extends GutTest

## 商店相位布局契约：货架压矮贴底、棋盘吃满剩余空间；内容最小高度不得撑破固定矩形。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _visible_labels(node: Node) -> Array:
	var out: Array = []
	if node is Label and (node as Label).is_visible_in_tree():
		var t := str((node as Label).text).strip_edges()
		if t != "":
			out.append(t)
	elif node is Button and (node as Button).is_visible_in_tree():
		var t2 := str((node as Button).text).strip_edges()
		if t2 != "":
			out.append(t2)
	for c in node.get_children():
		out.append_array(_visible_labels(c))
	return out


func test_shop_rect_leaves_majority_for_board() -> void:
	var shop := RunDemoLayout.SHOP_RECT
	var canvas_h := RunDemoLayout.CANVAS_SIZE.y
	assert_gte(shop.position.y, 1030.0, "货架上沿应下移到 ~1048，把空间还给棋盘")
	assert_lte(shop.size.y / canvas_h, 0.34, "货架高度不得超过画布 1/3（504/1560=32%）")
	assert_gte(shop.position.y / canvas_h, 0.66, "棋盘可见区（货架以上）应 ≥ 2/3")
	assert_almost_eq(shop.end.y, canvas_h - 8.0, 0.5, "货架贴底仍留 8px 安全边")


func test_shop_compact_stage_taller_than_old_baseline() -> void:
	ArenaLayout.reload()
	var compact := ArenaLayout.stage_rect(true)
	var band := ArenaBoard.band()
	assert_gte(compact.size.y, 800.0, "商店棋盘应放大到设计满高 806")
	assert_gte(compact.size.x, 690.0, "商店棋盘应放大到设计满宽 702")
	assert_lte(compact.end.y, RunDemoLayout.SHOP_RECT.position.y - 8.0, "舞台不得伸进货架")
	assert_gte(compact.position.y, 140.0, "舞台顶不得压到羁绊条（底 134）")
	assert_almost_eq(
		compact.size.x / compact.size.y,
		float(band.size.x) / float(band.size.y),
		0.002,
		"商店舞台与底图裁切带同长宽比，不拉伸"
	)


func test_shop_card_height_is_compact_and_uniform() -> void:
	assert_eq(UnitCard.SHOP_CARD_HEIGHTS[0], UnitCard.SHOP_CARD_HEIGHTS[1])
	assert_eq(UnitCard.SHOP_CARD_HEIGHTS[1], UnitCard.SHOP_CARD_HEIGHTS[2])
	assert_lte(UnitCard.shop_card_height(1), 156.0)
	assert_eq(UnitCard.shop_card_height(3), UnitCard.shop_card_height(1))


func test_live_shop_panel_matches_layout_contract() -> void:
	var demo := _demo()
	await get_tree().process_frame
	var card: Control = demo._shop_card
	assert_true(card.visible)
	assert_almost_eq(card.position.y, RunDemoLayout.SHOP_RECT.position.y, 0.5)
	assert_almost_eq(card.size.y, RunDemoLayout.SHOP_RECT.size.y, 0.5)
	## Godot 容器自适应调查结论：面板内容 VBoxContainer 的最小高度可自动算出（min 499），
	## 固定矩形 504 只需覆盖它且不留大片空带；这里把「内容 ≤ 区域」和紧致度钉成契约。
	var need := card.get_combined_minimum_size().y
	assert_lte(need, RunDemoLayout.SHOP_RECT.size.y + 0.5, "货架内容最小高度须装进固定矩形")
	assert_lte(RunDemoLayout.SHOP_RECT.size.y - need, 24.0, "固定矩形与内容最小高度余量 ≤ 24px（内容或区域变化时立刻报警）")
	var stage := demo.find_child("ArenaStage", true, false) as Control
	assert_not_null(stage)
	assert_lte(stage.position.y + stage.size.y, card.position.y - 4.0, "棋盘底边应在货架上方")
	assert_gte(stage.position.y, 140.0, "棋盘顶边不压羁绊条")


func test_shop_sheet_removed_title_bottom_hint_and_pins_actions_to_bottom() -> void:
	var demo := _demo()
	await get_tree().process_frame
	assert_null(demo.find_child("ShopTitle", true, false), "「货架」大标题节点已移除")
	var texts := _visible_labels(demo._shop_card)
	var joined := " | ".join(texts)
	assert_true(joined.find("货架") < 0, "商店可见文案不再出现「货架」标题：%s" % joined)
	assert_true(joined.find("买/点一下备战席的棋子") < 0, "底部操作提示行已删除：%s" % joined)
	assert_true(joined.find("去上阵") < 0, "商店不再有「去上阵」中间页按钮：%s" % joined)
	assert_true(joined.find("第 1 回合") >= 0, "保留顶部回合信息：%s" % joined)
	assert_true(joined.find("刷新 1金") >= 0, "保留「刷新 1金」：%s" % joined)
	## 底部动作条：一键上阵/出售/主 CTA 紧贴货架最底部，且不再有中间提示行
	var sheet: ShopSheet = demo._shop_sheet
	var card_rect: Rect2 = (demo._shop_card as Control).get_global_rect()
	assert_true(card_rect.encloses(sheet.action_row.get_global_rect()), "动作条在货架卡片内")
	assert_gte(
		sheet.action_row.get_global_rect().position.y,
		(demo._shop_bench_row as Control).get_global_rect().end.y - 0.5,
		"动作条在备战席下方"
	)
	assert_lte(
		card_rect.end.y - sheet.action_row.get_global_rect().end.y, 24.0, "动作条紧贴货架底部（底边距 ≤ 24px）"
	)
	var gone := demo.find_child("ShopGoRow", true, false)
	assert_null(gone, "旧「去上阵」行节点已移除")
