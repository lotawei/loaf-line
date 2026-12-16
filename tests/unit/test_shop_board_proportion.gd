extends GutTest

## 商店相位：棋盘应占更大垂直份额；货架贴底区不得再吃半屏以上。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func test_shop_rect_leaves_majority_for_board() -> void:
	var shop := RunDemoLayout.SHOP_RECT
	var canvas_h := RunDemoLayout.CANVAS_SIZE.y
	assert_gte(shop.position.y, 890.0, "货架上沿应再下移，把空间还给棋盘")
	assert_lte(shop.size.y / canvas_h, 0.42, "货架高度不得超过画布 42%")
	assert_lt(shop.position.y, canvas_h - 80.0, "货架仍贴在下半屏")
	assert_gte(shop.position.y / canvas_h, 0.56, "棋盘可见区（货架以上）应明显过半")


func test_shop_compact_stage_taller_than_old_baseline() -> void:
	ArenaLayout.reload()
	var compact := ArenaLayout.stage_rect(true)
	assert_gte(compact.size.y, 760.0, "商店紧凑舞台应更高")
	assert_gte(compact.size.x, 600.0, "商店紧凑舞台应更宽")
	assert_lte(compact.end.y, RunDemoLayout.SHOP_RECT.position.y - 8.0, "舞台不得伸进货架")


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
	var stage := demo.find_child("ArenaStage", true, false) as Control
	assert_not_null(stage)
	assert_lte(stage.position.y + stage.size.y, card.position.y - 4.0, "棋盘底边应在货架上方")
