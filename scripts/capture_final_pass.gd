extends SceneTree

## 终审截图：战斗（第 3 回合敌方 5 格全满，含上排 3 个血条）/ 布阵（备战席有子+空窝）/ 商店（1/2/3 金混合卡片）。
## 用法：godot --path . -s scripts/capture_final_pass.gd -- --out=/Users/work/loaf-line-artifacts/final-pass

const RUN_DEMO := preload("res://view/run_demo.tscn")
const UNITS := ["otter_towel", "corgi_wiggle", "hamster_cheek", "snore_cotton", "sparrow_chorus"]

var _out := "/Users/work/loaf-line-artifacts/final-pass"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(_out)
	Engine.time_scale = 0.0
	await _capture_battle()
	await _capture_lineup()
	await _capture_shop()
	quit(0)


func _new_demo() -> Array:
	var sv := SubViewport.new()
	sv.size = Vector2i(720, 1560)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.handle_input_locally = true
	root.add_child(sv)
	var demo: Control = RUN_DEMO.instantiate()
	sv.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	return [sv, demo]


func _place_units(demo: Control) -> void:
	var run: RunLoop = demo._run
	for i in UNITS.size():
		run.debug("add_bench", {"unit_id": UNITS[i], "star": 1 + (i % 2)})
	run.auto_place_best()
	run.go_to_lineup()
	demo._refresh_phase()


func _lose_round(demo: Control) -> void:
	var run: RunLoop = demo._run
	run.begin_battle()
	demo._pre_battle_field = LineupCards.snapshot_field(run)
	demo._refresh_phase()
	await process_frame
	for slot in Board.SLOT_COUNT:
		var c: Combatant = run.battle().get_combatant(Battle.Side.PLAYER, slot)
		if c != null:
			c.mark_fainted()
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	demo._on_settle_pressed()
	await process_frame
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.go_to_lineup()
	demo._refresh_phase()


func _shot(sv: SubViewport, name: String) -> void:
	for _i in 8:
		await process_frame
	var img: Image = sv.get_texture().get_image()
	var path := "%s/%s.png" % [_out, name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _capture_battle() -> void:
	var a := await _new_demo()
	var sv: SubViewport = a[0]
	var demo: Control = a[1]
	_place_units(demo)
	await _lose_round(demo)
	await _lose_round(demo)
	var run: RunLoop = demo._run
	run.begin_battle()
	demo._pre_battle_field = LineupCards.snapshot_field(run)
	demo._refresh_phase()
	demo._playing = false
	await _shot(sv, "battle")
	demo.queue_free()
	await process_frame
	sv.queue_free()
	await process_frame


func _capture_lineup() -> void:
	var a := await _new_demo()
	var sv: SubViewport = a[0]
	var demo: Control = a[1]
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 2})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.go_to_lineup()
	demo._refresh_phase()
	await _shot(sv, "lineup")
	demo.queue_free()
	await process_frame
	sv.queue_free()
	await process_frame


func _unit_offer(demo: Control, unit_id: String) -> Dictionary:
	var def: Dictionary = demo._catalog.get_unit(unit_id)
	return {
		"unit_id": unit_id,
		"item_id": "",
		"name": str(def.get("name", unit_id)),
		"star": 1,
		"price": RunEconomy.price_for_rarity(str(def.get("rarity", "common"))),
		"sold": false,
		"frozen": false,
	}


func _item_offer(run: RunLoop, item_id: String) -> Dictionary:
	var offer: Dictionary = run._memory.make_item_offer(item_id)
	offer["cost"] = SkillInfoCopy.item_cost_text(item_id)
	return offer


func _capture_shop() -> void:
	var a := await _new_demo()
	var sv: SubViewport = a[0]
	var demo: Control = a[1]
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	## 自然货架：1 金棋子（有立绘）+ 2 金饰品（有占位图标），展示价格档尺寸/色带差异
	run._shop[0] = _unit_offer(demo, "otter_towel")
	run._shop[1] = _item_offer(run, "warm_pad")
	run._shop[2] = _unit_offer(demo, "hamster_cheek")
	run._shop[3] = _item_offer(run, "mini_boots")
	run._shop[4] = _unit_offer(demo, "corgi_wiggle")
	demo._refresh_phase()
	await _shot(sv, "shop")
	demo.queue_free()
	await process_frame
	sv.queue_free()
	await process_frame
