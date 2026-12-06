extends GutTest

## 六体五态动画表：idle 循环、faint 停末帧、hit 可在 cancel_frames 打断 attack/skill。


func test_lean_units_load_five_state_sheets_from_animation_json() -> void:
	for unit_id in UnitSprites.LEAN_IDS:
		var player := UnitAnimPlayer.load_for(unit_id)
		assert_not_null(player, "%s 应能加载 animation.json + 横条表" % unit_id)
		assert_eq(player.unit_id, unit_id)
		assert_eq(String(player.state), "idle")
		assert_true(player.texture() != null, "%s idle 第 0 帧应有贴图" % unit_id)
		for st in ["idle", "attack", "skill", "hit", "faint"]:
			assert_true(player.has_state(st), "%s 缺态 %s" % [unit_id, st])
			assert_gt(player.frame_count(st), 0, "%s/%s 帧数" % [unit_id, st])


func test_idle_loops_and_faint_holds_last_frame() -> void:
	var player := UnitAnimPlayer.load_for("snore_cotton")
	assert_not_null(player)
	var idle_frames := player.frame_count("idle")
	assert_eq(idle_frames, 4)
	## 推进超过一轮仍停在 idle 并循环
	for _i in range(idle_frames * 3):
		player.advance(1.0 / 8.0)
	assert_eq(String(player.state), "idle")
	assert_true(player.frame_index >= 0 and player.frame_index < idle_frames)

	assert_true(player.play(&"faint"))
	var faint_n := player.frame_count("faint")
	for _j in range(faint_n + 4):
		player.advance(1.0 / 8.0)
	assert_eq(String(player.state), "faint")
	assert_eq(player.frame_index, faint_n - 1, "faint 停末帧")
	assert_true(player.is_holding_last())


func test_hit_can_cancel_attack_on_cancel_frames_then_recovers_to_idle() -> void:
	var player := UnitAnimPlayer.load_for("otter_towel")
	assert_not_null(player)
	assert_true(player.play(&"attack"))
	## cancel_frames 含 0、1：当前帧 0 应可被 hit 打断
	assert_true(player.can_interrupt_with(&"hit"))
	assert_true(player.play(&"hit"))
	assert_eq(String(player.state), "hit")
	var hit_n := player.frame_count("hit")
	for _i in range(hit_n + 1):
		player.advance(1.0 / 8.0)
	assert_eq(String(player.state), "idle", "hit 播完回 idle")


func test_attack_recovers_to_idle_without_loop() -> void:
	var player := UnitAnimPlayer.load_for("corgi_wiggle")
	assert_not_null(player)
	assert_true(player.play(&"attack"))
	var n := player.frame_count("attack")
	for _i in range(n + 1):
		player.advance(1.0 / 8.0)
	assert_eq(String(player.state), "idle")


func test_faint_cuts_in_from_skill_without_hard_stack() -> void:
	var player := UnitAnimPlayer.load_for("possum_flop")
	assert_not_null(player)
	assert_true(player.play(&"skill"))
	assert_true(player.play(&"faint"), "faint 从 skill 切起手，不硬叠")
	assert_eq(String(player.state), "faint")
	assert_eq(player.frame_index, 0)


func test_unit_sprites_sheet_helpers_match_animation_json() -> void:
	assert_true(UnitSprites.all_lean_formal())
	var meta := UnitSprites.load_animation_meta("sparrow_chorus")
	assert_false(meta.is_empty())
	assert_eq(str(meta.get("name", "")), "麻雀合唱")
	var atlases := UnitSprites.load_state_frames("hamster_cheek", "skill")
	assert_gt(atlases.size(), 0)
	assert_true(atlases[0] is AtlasTexture)
