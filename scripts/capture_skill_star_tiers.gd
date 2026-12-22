extends SceneTree

## 技能星级分层验收截图（产物：/Users/work/loaf-line-artifacts/skill-star-tiers）：
##   01-09  旧 6 的 3★ 机制落地瞬间（整排哈欠/装死吓退/双目标分食/反伤/毛巾两甩/整排易空）
##   10-12  2★ vs 3★ 技能横幅星阶徽章（银/金）
##   13-15  同一配方 chorus_notes 在 2★ / 3★ 下的表现档位对比
##   16-17  技能说明面板：旧 6 已实装 3★ 文案 / 18 只未实装文案的「待实装」标注
## 全部走真实 RunLoop + RunDemo 回放路径，不另画一套假 UI。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const OUT := "/Users/work/loaf-line-artifacts/skill-star-tiers"
const MARGIN := 18


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	CaptureWindow.configure(root, Vector2i(720, 1560))
	await _shot_yawn_3star()
	await _shot_possum_3star()
	await _shot_hamster_3star()
	await _shot_corgi_3star()
	await _shot_otter_3star()
	await _shot_sparrow_3star()
	await _shot_banner("otter_towel", 2, "10-banner-2star")
	await _shot_banner("otter_towel", 3, "11-banner-3star")
	await _shot_vfx_tier(2, "13-vfx-impact-2star")
	await _shot_vfx_tier(3, "14-vfx-impact-3star")
	await _shot_info_panel("otter_towel", 3, "16-skill-info-otter-3star-live")
	await _shot_info_panel("owl_tilt", 3, "17-skill-info-owl-3star-pending")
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


## 布好双方棋子并开战；敌方默认由关卡给，这里按需覆写敌阵保证镜头里目标齐全。
func _stage(players: Array, enemies: Array) -> Control:
	var demo := await _new_demo()
	var run: RunLoop = demo._run
	assert(run.go_to_lineup())
	for entry in players:
		assert(
			bool(
				run.debug(
					"add_bench", {"unit_id": str(entry[0]), "star": int(entry[1])}
				)
			)
		)
		assert(run.place_from_bench(0, int(entry[2])))
	assert(run.begin_battle())
	demo._playing = false
	demo._refresh_phase()
	var battle: Battle = run.battle()
	for entry in enemies:
		var unit_id := str(entry[0])
		var star := int(entry[1])
		var def: Dictionary = demo._catalog.get_unit(unit_id)
		var skill: Dictionary = demo._catalog.get_skill_for_star(
			str(def.get("skill_id", "")), star
		)
		battle.place_with_skill(Battle.Side.ENEMY, int(entry[2]), unit_id, -1, skill)
		var unit: Combatant = battle.get_combatant(Battle.Side.ENEMY, int(entry[2]))
		unit.star = star
		unit.atk = SkillInfoCopy.scaled_stat(
			int(def.get("atk", 1)), star, str(def.get("rarity", "common"))
		)
		unit.max_hp = SkillInfoCopy.scaled_stat(
			int(def.get("hp", 1)), star, str(def.get("rarity", "common"))
		)
		unit.hp = unit.max_hp
	## 开场事件不重放，只从当前 cursor 开始接住我们要演的技能事件。
	demo._event_cursor = battle.events().size()
	demo._playback.refresh_cards()
	await process_frame
	return demo


func _freeze_vfx(demo: Control, age: float) -> void:
	for child in demo._vfx.get_children():
		if child is VfxEffect:
			var effect := child as VfxEffect
			effect.set_process(false)
			effect._impact_fired = true
			effect.impact_target = null
			effect._age = age
			effect._tick_recipe(0.0)
			effect.queue_redraw()


func _caption(demo: Control, text: String) -> void:
	var label := Label.new()
	label.name = "CaptureCaption"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 0)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("#3B2A28"))
	label.add_theme_stylebox_override("normal", UiArt.flat_style("chip_paper", 12, 6, 12, 6))
	demo.add_child(label)
	await process_frame
	await process_frame
	label.z_index = 150
	var top := 96.0
	if demo._enemy_wrap != null:
		top = maxf(86.0, demo._enemy_wrap.global_position.y - 66.0)
	label.global_position = Vector2((720.0 - label.size.x) * 0.5, top)


func _save(demo: Control, name: String, frames: int = 4) -> void:
	for _i in frames:
		await process_frame
	var img: Image = demo.get_viewport().get_texture().get_image()
	if img == null:
		push_error("截图失败：%s" % name)
		return
	var path := "%s/%s.png" % [OUT, name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _crop_and_save(demo: Control, panels: Array, pad: int, name: String) -> void:
	await process_frame
	var rect := Rect2()
	var first := true
	for panel in panels:
		if panel == null:
			continue
		var r: Rect2 = (panel as Control).get_global_rect()
		rect = r if first else rect.merge(r)
		first = false
	if first:
		return
	rect = rect.grow(float(pad))
	var img: Image = demo.get_viewport().get_texture().get_image()
	var clipped := rect.intersection(Rect2(Vector2.ZERO, Vector2(img.get_width(), img.get_height())))
	if clipped.size.x < 2.0 or clipped.size.y < 2.0:
		return
	var crop := img.get_region(Rect2i(clipped))
	var path := "%s/%s.png" % [OUT, name]
	var err := crop.save_png(path)
	print("saved ", path, " err=", err, " size=", crop.get_width(), "x", crop.get_height())


func _prep_enemy_hp(battle: Battle, slots: Array, hp: int = 30) -> void:
	for slot in slots:
		var unit := battle.get_combatant(Battle.Side.ENEMY, int(slot))
		if unit != null:
			unit.max_hp = hp
			unit.hp = hp


func _shot_yawn_3star() -> void:
	var demo := await _stage(
		[["snore_cotton", 3, Board.Slot.FRONT_LEFT]],
		[[
			"otter_towel",
			3,
			Board.Slot.FRONT_LEFT
		], ["hamster_cheek", 3, Board.Slot.FRONT_RIGHT]]
	)
	var battle: Battle = demo._run.battle()
	_prep_enemy_hp(battle, [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT], 24)
	var caster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var left := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle._skills.after_basic_attack(caster, left)
	demo._playback.drain_events()
	demo._playback.flush_cast()
	_freeze_vfx(demo, 0.075)
	await _caption(demo, "3★ 打哈欠：对面前排整排犯困 1 拍 + 自己获得 1 点护盾")
	await _save(demo, "01-yawn-3star-row")
	await _crop_and_save(
		demo,
		[
			demo._enemy_slots[Board.Slot.FRONT_LEFT],
			demo._enemy_slots[Board.Slot.FRONT_RIGHT],
			demo._player_slots[Board.Slot.FRONT_LEFT],
		],
		MARGIN,
		"01b-yawn-3star-row-crop"
	)
	demo.queue_free()
	await process_frame


func _shot_possum_3star() -> void:
	var demo := await _stage(
		[["possum_flop", 3, Board.Slot.FRONT_LEFT]],
		[["sparrow_chorus", 3, Board.Slot.FRONT_LEFT]]
	)
	var battle: Battle = demo._run.battle()
	var possum := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	possum.enter_play_dead(2, 1)
	enemy.apply_status("miss_prone", 1)
	possum._emit_cb = Callable(battle, "_emit")
	battle._perform_action(enemy)
	demo._playback.drain_events()
	demo._playback.flush_cast()
	await _caption(demo, "3★ 翻肚皮装死：装死期间对面打空 → 立刻起身，打空者犹豫 1 拍")
	await _save(demo, "02-possum-3star-miss-wake")
	await _crop_and_save(
		demo,
		[
			demo._enemy_slots[Board.Slot.FRONT_LEFT],
			demo._player_slots[Board.Slot.FRONT_LEFT],
		],
		MARGIN,
		"02b-possum-3star-miss-wake-crop"
	)
	demo.queue_free()
	await process_frame


func _shot_hamster_3star() -> void:
	var demo := await _stage(
		[
			["possum_flop", 3, Board.Slot.FRONT_LEFT],
			["otter_towel", 3, Board.Slot.FRONT_RIGHT],
			["hamster_cheek", 3, Board.Slot.BACK_MIDDLE],
		],
		[["sparrow_chorus", 3, Board.Slot.FRONT_LEFT]]
	)
	var battle: Battle = demo._run.battle()
	var healer := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE)
	var ally_a := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally_b := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	ally_a.hp = maxi(1, ally_a.max_hp - 6)
	ally_b.hp = maxi(1, ally_b.max_hp - 7)
	healer.hp = maxi(1, healer.max_hp - 2)
	battle._skills._emit_skill(healer)
	battle._do_heal_lowest_ally(healer)
	demo._playback.drain_events()
	demo._playback.flush_cast()
	_freeze_vfx(demo, 0.09)
	await _caption(demo, "3★ 分小鱼干：给生命最低的两只队友各治疗 1，自己也回 1")
	await _save(demo, "03-hamster-3star-heal-two-and-self")
	await _crop_and_save(
		demo,
		[
			demo._player_slots[Board.Slot.FRONT_LEFT],
			demo._player_slots[Board.Slot.FRONT_RIGHT],
			demo._player_slots[Board.Slot.BACK_MIDDLE],
		],
		MARGIN,
		"03b-hamster-3star-heal-two-and-self-crop"
	)
	demo.queue_free()
	await process_frame


func _shot_corgi_3star() -> void:
	var demo := await _stage(
		[
			["otter_towel", 3, Board.Slot.FRONT_LEFT],
			["corgi_wiggle", 3, Board.Slot.BACK_LEFT],
		],
		[["sparrow_chorus", 3, Board.Slot.FRONT_LEFT]]
	)
	var battle: Battle = demo._run.battle()
	var front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var attacker := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	for unit in [front, corgi, attacker]:
		unit.max_hp = 40
		unit.hp = 40
	battle._apply_damage(attacker, front, 8)
	demo._playback.drain_events()
	demo._playback.flush_cast()
	_freeze_vfx(demo, 0.07)
	await _caption(demo, "3★ 摇尾巴吸伤：同时照顾两只前排，并把吸来伤害的 25% 甩回攻击者")
	await _save(demo, "04-corgi-3star-reflect")
	await _crop_and_save(
		demo,
		[
			demo._player_slots[Board.Slot.FRONT_LEFT],
			demo._player_slots[Board.Slot.BACK_LEFT],
			demo._enemy_slots[Board.Slot.FRONT_LEFT],
		],
		MARGIN,
		"04b-corgi-3star-reflect-crop"
	)
	demo.queue_free()
	await process_frame


func _shot_otter_3star() -> void:
	var demo := await _stage(
		[["otter_towel", 3, Board.Slot.FRONT_LEFT]],
		[["possum_flop", 3, Board.Slot.FRONT_LEFT]]
	)
	var battle: Battle = demo._run.battle()
	_prep_enemy_hp(battle, [Board.Slot.FRONT_LEFT], 30)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	otter.max_hp = 26
	otter.hp = 26
	battle._resolve_actor_turn_inner(otter)
	demo._playback.drain_events()
	demo._playback.flush_cast()
	_freeze_vfx(demo, 0.075)
	await _caption(demo, "3★ 湿毛巾：来回甩两次（两次都按自身攻击）+ 自己减伤 1 持续 1 拍")
	await _save(demo, "05-otter-3star-double-swing")
	await _crop_and_save(
		demo,
		[
			demo._player_slots[Board.Slot.FRONT_LEFT],
			demo._enemy_slots[Board.Slot.FRONT_LEFT],
		],
		MARGIN,
		"05b-otter-3star-double-swing-crop"
	)
	demo.queue_free()
	await process_frame


func _shot_sparrow_3star() -> void:
	var demo := await _stage(
		[["sparrow_chorus", 3, Board.Slot.BACK_RIGHT]],
		[[
			"possum_flop",
			3,
			Board.Slot.FRONT_LEFT
		], ["hamster_cheek", 3, Board.Slot.FRONT_RIGHT]]
	)
	var battle: Battle = demo._run.battle()
	_prep_enemy_hp(battle, [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT], 24)
	var caster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var left := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle._skills.after_basic_attack(caster, left)
	demo._playback.drain_events()
	demo._playback.flush_cast()
	_freeze_vfx(demo, 0.075)
	await _caption(demo, "3★ 合唱干扰：变身三重唱，让对面前排整排易空 1 拍")
	await _save(demo, "06-sparrow-3star-row-miss-prone")
	await _crop_and_save(
		demo,
		[
			demo._enemy_slots[Board.Slot.FRONT_LEFT],
			demo._enemy_slots[Board.Slot.FRONT_RIGHT],
			demo._player_slots[Board.Slot.BACK_RIGHT],
		],
		MARGIN,
		"06b-sparrow-3star-row-miss-prone-crop"
	)
	demo.queue_free()
	await process_frame


func _shot_banner(unit_id: String, star: int, name: String) -> void:
	var demo := await _stage(
		[[unit_id, star, Board.Slot.FRONT_LEFT]],
		[["possum_flop", 3, Board.Slot.FRONT_LEFT]]
	)
	var battle: Battle = demo._run.battle()
	_prep_enemy_hp(battle, [Board.Slot.FRONT_LEFT], 30)
	var caster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	battle._resolve_actor_turn_inner(caster)
	demo._playback.drain_events()
	demo._playback.flush_cast()
	_freeze_vfx(demo, 0.07)
	demo.set_process(false)
	demo._skill_banner.tick(0.25)
	await process_frame
	await process_frame
	assert(demo._skill_banner.cast_star() == star, "技能横幅应带 %d★" % star)
	assert(demo._skill_banner.star_badge_visible(), "%d★ 技能横幅应显示星阶徽章" % star)
	await _save(demo, name)
	var stage_rect: Rect2 = (demo._skill_stage as Control).get_global_rect().grow(28.0)
	var img: Image = demo.get_viewport().get_texture().get_image()
	var clipped := stage_rect.intersection(
		Rect2(Vector2.ZERO, Vector2(img.get_width(), img.get_height()))
	)
	var crop := img.get_region(Rect2i(clipped))
	var path := "%s/%sb-crop.png" % [OUT, name]
	crop.save_png(path)
	print("saved ", path, " size=", crop.get_width(), "x", crop.get_height())
	demo.queue_free()
	await process_frame


func _shot_vfx_tier(star: int, name: String) -> void:
	var demo := await _stage(
		[["otter_towel", 1, Board.Slot.FRONT_LEFT]],
		[["possum_flop", 3, Board.Slot.FRONT_LEFT]]
	)
	var from := VfxPlayer.center_of(demo._player_slots[Board.Slot.FRONT_LEFT])
	var target: Control = demo._enemy_slots[Board.Slot.FRONT_LEFT]
	var to := VfxPlayer.center_of(target)
	var effect: VfxEffect = demo._vfx.play("impact_burst", from, to, target, star)
	effect.set_process(false)
	effect._impact_fired = true
	effect.impact_target = null
	effect._age = 0.12
	effect._tick_recipe(0.0)
	effect.queue_redraw()
	var rays := 0
	for layer in effect.layers():
		if layer.kind == VfxLayer.KIND_WEDGE or layer.kind == VfxLayer.KIND_BURST:
			rays = maxi(rays, layer._rays)
	print("vfx tier star=%d layers=%d rays=%d life=%.3f" % [star, effect.layers().size(), rays, effect.life_sec()])
	await _save(demo, name)
	await _crop_and_save(
		demo, [target], MARGIN + 18, "%sb-crop" % name
	)
	demo.queue_free()
	await process_frame


func _shot_info_panel(unit_id: String, star: int, name: String) -> void:
	var demo := await _stage(
		[[unit_id, star, Board.Slot.FRONT_LEFT]],
		[["possum_flop", 1, Board.Slot.FRONT_LEFT]]
	)
	demo.set_process(false)
	demo._skill_info.show_battle_slot(true, Board.Slot.FRONT_LEFT)
	await process_frame
	await process_frame
	await _save(demo, name, 2)
	demo.queue_free()
	await process_frame
