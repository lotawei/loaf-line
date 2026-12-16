extends SceneTree

## M2 步骤 5 验收截图：商店新棋子卡 / 新棋技能说明 / 战斗里新棋在场 / 新棋三档星级。
## 用法：godot --path . -s scripts/capture_pool_wire.gd
## 产物：/Users/work/loaf-line-artifacts/pool-wire/

const OUT := "/Users/work/loaf-line-artifacts/pool-wire"
const NEW_IDS := [
	"shiba_sigh",
	"snakehead_guard",
	"capybara_drift",
	"fox_envy",
	"owl_tilt",
	"whale_float",
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size = Vector2i(720, 1560)
	await _shot_shop_new_cards()
	await _shot_skill_info("owl_tilt", "02-skill-info-owl-tilt")
	await _shot_skill_info("whale_float", "03-skill-info-whale-float")
	await _shot_skill_info("shiba_sigh", "04-skill-info-shiba-sigh")
	await _shot_battle_new_units()
	await _shot_star_tiers()
	quit(0)


func _new_demo() -> Control:
	var demo: Control = load("res://view/run_demo.tscn").instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
		demo._refresh_phase()
	return demo


func _settle(frames: int = 12) -> void:
	for _i in frames:
		await process_frame


func _shot(control: Control, name: String) -> void:
	var img: Image = control.get_viewport().get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % name)
		return
	var path := "%s/%s.png" % [OUT, name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _offer(demo: Control, unit_id: String) -> Dictionary:
	var def: Dictionary = demo._catalog.get_unit(unit_id)
	var rarity := str(def.get("rarity", "common"))
	return {
		"unit_id": unit_id,
		"item_id": "",
		"name": str(def.get("name", unit_id)),
		"star": 1,
		"price": RunEconomy.price_for_rarity(rarity),
		"sold": false,
		"frozen": false,
	}


func _force_shop(demo: Control, unit_ids: Array) -> void:
	var run: RunLoop = demo._run
	run._shop.clear()
	for unit_id in unit_ids:
		run._shop.append(_offer(demo, str(unit_id)))
	run._memory.ensure_shop_frozen_flags()
	demo._refresh_phase()


func _shot_shop_new_cards() -> void:
	## 5 张卡覆盖 1/2/3 金三档色带：柴犬/乌鳢 1 金、水豚/狐狸 2 金、鲸鱼 3 金。
	var demo := await _new_demo()
	_force_shop(demo, ["shiba_sigh", "snakehead_guard", "capybara_drift", "fox_envy", "whale_float"])
	await _settle(16)
	await _shot(demo, "01-shop-new-cards")
	demo.queue_free()
	await _settle(2)


func _shot_skill_info(unit_id: String, name: String) -> void:
	## 商店卡片「?」打开的技能说明：技能名 / 触发 / 正文 / 3★ / 习性 / 价格。
	var demo := await _new_demo()
	_force_shop(demo, [unit_id, "shiba_sigh", "snakehead_guard", "capybara_drift", "fox_envy"])
	await _settle(8)
	demo._skill_info.open_shop_offer(0)
	await _settle(16)
	await _shot(demo, name)
	demo.queue_free()
	await _settle(2)


func _shot_battle_new_units() -> void:
	## 我方 5 只新棋 vs 敌方水豚/狐狸等：真打几拍（技能/状态走真实播放），截图时新棋都在场。
	var demo := await _new_demo()
	var run: RunLoop = demo._run
	var enemy_plan := [
		{"slot": 0, "unit_id": "capybara_drift", "star": 1},
		{"slot": 1, "unit_id": "fox_envy", "star": 1},
		{"slot": 2, "unit_id": "snore_cotton", "star": 1},
		{"slot": 3, "unit_id": "hamster_cheek", "star": 1},
		{"slot": 4, "unit_id": "corgi_wiggle", "star": 1},
	]
	run.apply_stage_tables({1: enemy_plan}, run._shop_weights)
	var lineup := [
		["whale_float", Board.Slot.FRONT_LEFT],
		["snakehead_guard", Board.Slot.FRONT_RIGHT],
		["shiba_sigh", Board.Slot.BACK_LEFT],
		["owl_tilt", Board.Slot.BACK_MIDDLE],
		["capybara_drift", Board.Slot.BACK_RIGHT],
	]
	for entry in lineup:
		run.debug("add_bench", {"unit_id": str(entry[0]), "star": 1})
	for i in lineup.size():
		run.place_from_bench(0, int(lineup[i][1]))
	run.go_to_lineup()
	run.begin_battle()
	demo._playing = false
	demo._refresh_phase()
	await _settle(8)
	await _shot(demo, "05-battle-new-units-start")
	for _i in 7:
		if int(run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
			break
		run.step_battle()
	demo._playback.drain_events(true)
	await _settle(12)
	await _shot(demo, "06-battle-new-units-mid")
	demo.queue_free()
	await _settle(2)


func _shot_star_tiers() -> void:
	## 同一只新棋（猫头鹰歪头）1★ / 2★ / 3★ 三档排在后排一行。
	var demo := await _new_demo()
	var run: RunLoop = demo._run
	if not run.go_to_lineup():
		assert(run.go_to_lineup())
	var slots := [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]
	var stars := [1, 2, 3]
	for i in stars.size():
		assert(bool(run.debug("add_bench", {"unit_id": "owl_tilt", "star": int(stars[i])})))
		assert(run.place_from_bench(0, int(slots[i])))
	demo._refresh_phase()
	await _settle(30)
	await _shot(demo, "07-star-tiers-owl-tilt")
	var img := _viewport_image()
	if img != null:
		var rect := Rect2()
		var first := true
		for slot in slots:
			var panel: Control = demo._player_slots[int(slot)]
			var r: Rect2 = panel.get_global_rect()
			rect = r if first else rect.merge(r)
			first = false
		rect = rect.grow(16.0)
		rect = rect.intersection(Rect2(Vector2.ZERO, Vector2(img.get_width(), img.get_height())))
		var cropped := img.get_region(Rect2i(rect))
		cropped.resize(cropped.get_width() * 2, cropped.get_height() * 2, Image.INTERPOLATE_NEAREST)
		var path := "%s/08-star-tiers-owl-tilt-2x.png" % OUT
		var err := cropped.save_png(path)
		print("saved ", path, " err=", err, " size=", cropped.get_width(), "x", cropped.get_height())
	demo.queue_free()
	await _settle(2)


func _viewport_image() -> Image:
	return root.get_texture().get_image()
