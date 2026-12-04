extends GutTest

## 棋盘规格：前 2 后 3；出手顺序 前左 → 前右 → 后左 → 后中 → 后右。
## 对应策划「核心循环 · 棋盘 / 自动战斗（拍子制）」。


func test_board_has_five_slots_front_two_back_three() -> void:
	var board := Board.new()
	assert_eq(board.slot_count(), 5, "五格棋盘")
	assert_eq(board.front_slot_count(), 2, "前排两格抗伤")
	assert_eq(board.back_slot_count(), 3, "后排三格输出或辅助")


func test_turn_order_is_front_left_then_right_then_back_left_mid_right() -> void:
	var board := Board.new()
	var expected: Array[int] = [
		Board.Slot.FRONT_LEFT,
		Board.Slot.FRONT_RIGHT,
		Board.Slot.BACK_LEFT,
		Board.Slot.BACK_MIDDLE,
		Board.Slot.BACK_RIGHT,
	]
	assert_eq(board.turn_order(), expected, "出手：前左→前右→后左→后中→后右")


func test_front_and_back_slot_sets_do_not_overlap() -> void:
	var board := Board.new()
	var front := board.front_slots()
	var back := board.back_slots()
	assert_eq(front.size(), 2)
	assert_eq(back.size(), 3)
	for slot in front:
		assert_false(back.has(slot), "前后排站位不得重叠")
