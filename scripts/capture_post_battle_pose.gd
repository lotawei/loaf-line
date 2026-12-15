extends SceneTree

## 战斗后回商店 / 回布阵截图：阵亡摊平 + 受击链在飞 + auto_place 重新上阵后，棋子是否放正。
## 用法：godot --path . -s scripts/capture_post_battle_pose.gd -- --out=DIR

const RUN_DEMO := preload("res://view/run_demo.tscn")
const UNITS := ["otter_towel", "corgi_wiggle", "hamster_cheek", "snore_cotton", "sparrow_chorus"]

var _out := "/Users/work/loaf-line-artifacts/post-battle-pose"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(_out)
	var sv := SubViewport.new()
	sv.size = Vector2i(720, 1560)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	await process_frame
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	for i in UNITS.size():
		run.debug("add_bench", {"unit_id": UNITS[i], "star": 1 + (i % 2)})
	run.auto_place_best()
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	## 阵亡一只并播到摊平终值
	var battle: Battle = run.battle()
	var dead_slot := Board.Slot.FRONT_LEFT
	var alive_slot := Board.Slot.BACK_MIDDLE
	battle.get_combatant(Battle.Side.PLAYER, dead_slot).mark_fainted()
	demo._refresh_battle_cards()
	demo._fx.play(Battle.Side.PLAYER, dead_slot, &"faint")
	var dead_sprite: TextureRect = demo._player_slots[dead_slot].get_node("VBoxContainer/Sprite")
	UnitMotion.of(dead_sprite).advance(1.0)
	## 我方存活与敌方各挂一条活跃受击链，立刻结算回商店（auto_place 重新上阵）
	for hit_pair in [[Battle.Side.PLAYER, alive_slot], [Battle.Side.ENEMY, 0]]:
		demo._present_event(
			{
				"type": "hit",
				"side": int(hit_pair[0]),
				"slot": int(hit_pair[1]),
				"amount": 3,
				"target_side": int(hit_pair[0]),
				"target_slot": int(hit_pair[1]),
			}
		)
	for _i in 3:
		await process_frame
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	RunEndChrome.handle_settle_pressed(demo)
	Engine.time_scale = 0.0
	await _shot(sv, "post_battle_shop.png")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.go_to_lineup()
	demo._refresh_phase()
	await _shot(sv, "post_battle_lineup.png")
	quit(0)


func _shot(sv: SubViewport, name: String) -> void:
	for _i in 8:
		await process_frame
	var img: Image = sv.get_texture().get_image()
	var path := "%s/%s" % [_out, name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())
