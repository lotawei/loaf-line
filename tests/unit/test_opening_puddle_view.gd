extends GutTest

## 浴场救生员开场水洼：表现层要用现有 puddle 贴花画在我方后中，空格也要看得见。


func _boot_lifeguard_battle(occupy_back_middle: bool) -> Node:
	var demo: Node = preload("res://view/run_demo.tscn").instantiate()
	demo.pending_leader_id = "bath_lifeguard"
	add_child_autofree(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.place_from_bench(0, Board.Slot.BACK_MIDDLE if occupy_back_middle else Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	demo._refresh_phase()
	await get_tree().process_frame
	return demo


func _decal(demo: Node, slot: int) -> TextureRect:
	var panel: PanelContainer = demo._player_slots[slot]
	return panel.find_child("Decal", true, false) as TextureRect


func test_opening_puddle_drawn_on_empty_player_back_middle() -> void:
	var demo := await _boot_lifeguard_battle(false)
	assert_true(
		demo._run.battle()._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE),
		"模拟层开场水洼在我方后中"
	)
	var decal := _decal(demo, Board.Slot.BACK_MIDDLE)
	assert_not_null(decal)
	assert_true(decal.visible, "空着的我方后中也应画出开场水洼贴花")
	assert_not_null(decal.texture, "水洼贴花应有贴图")
	if decal.texture != null:
		assert_eq(
			decal.texture.get_image().get_data(),
			DecalArt.texture_for("puddle").get_image().get_data(),
			"用现有 puddle 贴花"
		)
	var other := _decal(demo, Board.Slot.BACK_LEFT)
	assert_false(other.visible, "没有水洼的空格不画贴花")


func test_opening_puddle_drawn_when_back_middle_occupied() -> void:
	var demo := await _boot_lifeguard_battle(true)
	var decal := _decal(demo, Board.Slot.BACK_MIDDLE)
	assert_true(decal.visible, "站着棋子的我方后中也有水洼贴花")


func test_lineup_empty_slots_stay_without_decals_after_battle() -> void:
	var demo := await _boot_lifeguard_battle(false)
	demo._run.debug("finish_battle", {"won": true})
	demo._refresh_phase()
	assert_true(demo._run.return_to_shop())
	if str(demo._run.shop_event().get("state", "")) == "pending":
		demo._run.skip_shop_event()
	demo._refresh_phase()
	await get_tree().process_frame
	for slot in Board.SLOT_COUNT:
		var decal := _decal(demo, slot)
		if demo._run.field_unit_id(slot) == "":
			assert_false(decal.visible, "回商店后空位不留战斗贴花")
