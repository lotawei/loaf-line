extends GutTest

## 五态代码动效（UnitMotion）+ BattleFx 接线：
## 待机呼吸 / 攻击挤压前倾 / 受击压扁回弹 / 技能上抬 / 死亡旋转摊平淡出，
## 参数只从 data/vfx/flat_motion.json 来；空槽不缩放不旋转；重画路径（reset / release）精确复原。

const CONFIG_PATH := "res://data/vfx/flat_motion.json"


func _pair(with_texture := true) -> Array:
	## 返回 [sprite, motion]；关掉节点 _process，单测自己按步长推进（不受帧率影响）。
	var sprite := TextureRect.new()
	sprite.size = Vector2(104, 104)
	if with_texture:
		sprite.texture = UnitArtFlat.load_composite("otter_towel")
	add_child_autofree(sprite)
	var motion := UnitMotion.attach(sprite)
	motion.set_process(false)
	return [sprite, motion]


func _cfg() -> Dictionary:
	return UnitMotion.config()


func test_config_file_has_all_five_states_and_matches_squash_constant() -> void:
	assert_true(FileAccess.file_exists(CONFIG_PATH), "五态参数必须在 data/vfx/flat_motion.json")
	var cfg := _cfg()
	for key in ["idle", "attack", "hit", "skill", "faint", "pose"]:
		assert_true(cfg.has(key), "flat_motion.json 缺 %s 块" % key)
	assert_almost_eq(float(cfg["idle"]["breath_scale"]), 0.02, 0.0001, "待机呼吸 ±2%")
	assert_almost_eq(float(cfg["idle"]["period_sec"]), 2.4, 0.0001, "待机呼吸 2.4s")
	var hit_squash: Array = cfg["hit"]["squash"]
	assert_almost_eq(float(hit_squash[0]), BattleFx.SQUASH_SCALE.x, 0.0001, "受击挤压 = 既有 squash 宽")
	assert_almost_eq(float(hit_squash[1]), BattleFx.SQUASH_SCALE.y, 0.0001, "受击挤压 = 既有 squash 高")
	var atk_squash: Array = cfg["attack"]["squash"]
	assert_almost_eq(float(atk_squash[0]), BattleFx.SQUASH_SCALE.x, 0.0001, "攻击挤压复用同一组常量")
	assert_gt(float(cfg["attack"]["lean_deg"]), 0.0, "攻击要前倾")
	assert_eq(float(cfg["hit"]["lean_deg"]), 0.0, "受击不在这里歪（歪斜归 VfxHitFeedback，禁双抖）")
	assert_gte(float(cfg["faint"]["fade_alpha"]), 0.3, "死亡淡出别淡到看不见")
	assert_lt(float(cfg["faint"]["fade_alpha"]), 1.0, "死亡要淡出")


func test_attach_is_idempotent_and_keeps_sprite_path() -> void:
	var pair := _pair()
	var sprite: TextureRect = pair[0]
	var motion: UnitMotion = pair[1]
	assert_not_null(motion)
	assert_eq(motion.name, UnitMotion.NODE_NAME)
	assert_true(motion.get_parent() == sprite, "动效挂在 Sprite 下面，不动节点路径")
	var again := UnitMotion.attach(sprite)
	assert_true(again == motion, "重复挂载复用同一个节点，不重建")
	assert_true(UnitMotion.of(sprite) == motion)
	assert_null(UnitMotion.of(null))
	var plain := TextureRect.new()
	add_child_autofree(plain)
	assert_null(UnitMotion.of(plain), "没挂动效的立绘（名单卡/像素逐帧）返回 null")


func test_idle_breathing_is_plus_minus_two_percent_around_feet() -> void:
	var pair := _pair()
	var sprite: TextureRect = pair[0]
	var motion: UnitMotion = pair[1]
	motion.advance(0.0)
	assert_almost_eq(sprite.scale.x, 1.0, 0.0001, "t=0 不呼吸")
	assert_almost_eq(sprite.rotation_degrees, 0.0, 0.0001, "待机不转")
	assert_almost_eq(sprite.modulate.a, 1.0, 0.0001, "待机不透明")
	motion.advance(0.6)
	assert_almost_eq(sprite.scale.x, 1.02, 0.0005, "1/4 周期吸到 +2%")
	assert_almost_eq(sprite.scale.y, 1.02, 0.0005, "呼吸等比")
	assert_almost_eq(sprite.pivot_offset.y, sprite.size.y, 0.01, "缩放绕框底（脚底不浮空）")
	assert_almost_eq(sprite.pivot_offset.x, sprite.size.x * 0.5, 0.01, "枢轴在底边中点")
	motion.advance(0.6)
	assert_almost_eq(sprite.scale.x, 1.0, 0.0005, "半周期回到 1.0")
	motion.advance(0.6)
	assert_almost_eq(sprite.scale.x, 0.98, 0.0005, "3/4 周期呼到 -2%")


func test_attack_squashes_then_recovers_to_idle() -> void:
	var pair := _pair()
	var sprite: TextureRect = pair[0]
	var motion: UnitMotion = pair[1]
	assert_true(motion.play(UnitMotion.STATE_ATTACK), "attack 可播")
	motion.advance(0.0)
	assert_almost_eq(sprite.scale.x, 1.12, 0.0005, "起手就是峰值（宽）")
	assert_almost_eq(sprite.scale.y, 0.82, 0.0005, "起手就是峰值（扁）")
	var sec := float(_cfg()["attack"]["sec"])
	motion.advance(sec * 0.5)
	assert_gt(sprite.rotation_degrees, 0.0, "攻击中段前倾")
	assert_lt(sprite.scale.y, 1.0, "中段还没弹回")
	motion.advance(sec)
	assert_eq(motion.state(), UnitMotion.STATE_IDLE, "播完回待机")
	assert_almost_eq(sprite.scale.x, 1.0, 0.0005, "回弹到原比例")
	assert_almost_eq(sprite.rotation_degrees, 0.0, 0.0005, "前倾归零")


func test_hit_squashes_without_tilting() -> void:
	## 白闪 + 卡片抖动归 VfxHitFeedback 链；这里只压扁回弹，自己不歪（否则同一拍歪两次）。
	var pair := _pair()
	var sprite: TextureRect = pair[0]
	var motion: UnitMotion = pair[1]
	motion.play(UnitMotion.STATE_HIT)
	motion.advance(0.0)
	assert_almost_eq(sprite.scale.x, BattleFx.SQUASH_SCALE.x, 0.0005, "受击峰值宽")
	assert_almost_eq(sprite.scale.y, BattleFx.SQUASH_SCALE.y, 0.0005, "受击峰值高")
	assert_almost_eq(sprite.rotation_degrees, 0.0, 0.0005, "受击不自己转")
	motion.advance(float(_cfg()["hit"]["sec"]) + 0.01)
	assert_eq(motion.state(), UnitMotion.STATE_IDLE, "受击播完回待机")
	assert_almost_eq(sprite.scale.x, 1.0, 0.0005, "受击回弹到 1")


func test_skill_lifts_and_lears_then_returns() -> void:
	var pair := _pair()
	var sprite: TextureRect = pair[0]
	var motion: UnitMotion = pair[1]
	motion.play(UnitMotion.STATE_SKILL)
	var sec := float(_cfg()["skill"]["sec"])
	motion.advance(sec * 0.5)
	assert_gt(sprite.scale.y, 1.0, "技能中段上抬（拉高）")
	assert_lt(sprite.scale.x, 1.0, "技能中段收窄")
	assert_lt(sprite.rotation_degrees, 0.0, "技能中段前倾（负角度）")
	motion.advance(sec)
	assert_eq(motion.state(), UnitMotion.STATE_IDLE, "技能播完回待机")
	assert_almost_eq(sprite.scale.y, 1.0, 0.0005, "回正")
	assert_almost_eq(sprite.rotation_degrees, 0.0, 0.0005, "角度归零")


func test_faint_rotates_flattens_fades_and_holds() -> void:
	var pair := _pair()
	var sprite: TextureRect = pair[0]
	var motion: UnitMotion = pair[1]
	motion.play(UnitMotion.STATE_FAINT)
	motion.advance(0.0)
	assert_almost_eq(sprite.rotation_degrees, 0.0, 0.0005, "死亡起手不转")
	var sec := float(_cfg()["faint"]["sec"])
	motion.advance(sec)
	assert_almost_eq(sprite.rotation_degrees, 90.0, 0.01, "摊平 90°")
	assert_almost_eq(sprite.scale.y, 0.84, 0.0005, "摊平压扁")
	assert_almost_eq(sprite.modulate.a, 0.55, 0.0005, "淡出到 0.55")
	assert_true(motion.is_settled(), "死亡停在终值")
	motion.advance(2.0)
	assert_almost_eq(sprite.rotation_degrees, 90.0, 0.01, "延时后仍保持摊平")
	assert_almost_eq(sprite.modulate.a, 0.55, 0.0005, "延时后仍保持淡出")
	assert_eq(motion.state(), UnitMotion.STATE_FAINT, "死亡不回待机")


func test_play_is_idempotent_and_force_restarts() -> void:
	var pair := _pair()
	var motion: UnitMotion = pair[1]
	assert_true(motion.play(UnitMotion.STATE_HIT), "第一次播 hit")
	motion.advance(0.05)
	assert_false(motion.play(UnitMotion.STATE_HIT), "同状态重复喊不重启（重画每帧都会再喊一次）")
	assert_almost_eq(motion.elapsed(), 0.05, 0.0001, "时间没被清零")
	assert_true(motion.play(UnitMotion.STATE_HIT, true), "force 才重启")
	assert_almost_eq(motion.elapsed(), 0.0, 0.0001, "force 后从头计时")
	assert_false(motion.play(&"bogus_state"), "未知状态不接")


func test_reset_and_release_restore_sprite_exactly() -> void:
	var pair := _pair()
	var sprite: TextureRect = pair[0]
	var motion: UnitMotion = pair[1]
	motion.play(UnitMotion.STATE_FAINT)
	motion.advance(1.0)
	UnitMotion.release(sprite)
	assert_eq(motion.state(), UnitMotion.STATE_IDLE, "release 后回待机")
	assert_false(motion.is_settled())
	assert_almost_eq(sprite.scale.x, 1.0, 0.0001, "缩放写回 1")
	assert_almost_eq(sprite.scale.y, 1.0, 0.0001, "缩放写回 1")
	assert_almost_eq(sprite.rotation_degrees, 0.0, 0.0001, "旋转写回 0")
	assert_almost_eq(sprite.modulate.a, 1.0, 0.0001, "透明度写回 1")
	UnitMotion.release(null)
	var plain := TextureRect.new()
	UnitMotion.release(plain)
	plain.free()


func test_belly_up_pose_is_zero_degrees_for_flat_art() -> void:
	## 旧像素负鼠是站姿（装死要转 90° 摊平）；扁平矢量负鼠本来就仰面朝天，再转 90° 会竖起来。
	var pair := _pair()
	var sprite: TextureRect = pair[0]
	var motion: UnitMotion = pair[1]
	motion.set_pose("belly_up")
	motion.advance(0.0)
	assert_almost_eq(sprite.rotation_degrees, 0.0, 0.0005, "扁平负鼠装死不转 90°")
	assert_almost_eq(float(_cfg()["pose"]["belly_up_deg"]), 0.0, 0.0001, "pose 参数表也是 0°")


func test_empty_slot_without_texture_never_transforms() -> void:
	var pair := _pair(false)
	var sprite: TextureRect = pair[0]
	var motion: UnitMotion = pair[1]
	motion.play(UnitMotion.STATE_ATTACK)
	motion.advance(0.1)
	assert_almost_eq(sprite.scale.x, 1.0, 0.0001, "空槽不缩放")
	assert_almost_eq(sprite.rotation_degrees, 0.0, 0.0001, "空槽不旋转")
	assert_almost_eq(sprite.modulate.a, 1.0, 0.0001, "空槽不变透明")


func test_battle_fx_routes_states_to_motion_and_skips_squash_write() -> void:
	var pair := _pair()
	var sprite: TextureRect = pair[0]
	var motion: UnitMotion = pair[1]
	var fx := BattleFx.new()
	fx.motions["0:0"] = motion
	fx.play(0, 0, &"attack")
	assert_eq(motion.state(), UnitMotion.STATE_ATTACK, "play 路由到代码动效（逐帧表缺席也不崩）")
	fx.play_skill(0, 0)
	assert_eq(motion.state(), UnitMotion.STATE_SKILL, "play_skill 强制起播")
	fx.cancel(0, 0)
	assert_eq(motion.state(), UnitMotion.STATE_IDLE, "cancel 回待机")
	fx.push_squash("0:0", 2)
	fx.apply_sprite_fx(sprite, "0:0")
	assert_eq(motion.state(), UnitMotion.STATE_HIT, "push_squash → 受击挤压（交代码动效，不直接写 scale）")
	motion.advance(0.0)
	assert_almost_eq(sprite.scale.y, BattleFx.SQUASH_SCALE.y, 0.0005, "峰值来自动效而不是重画")


func test_no_motion_sprite_keeps_legacy_absolute_write() -> void:
	## 像素兜底 / 老单测：没有动效节点时，apply_sprite_fx 照旧直接写 scale / rotation。
	var sprite := TextureRect.new()
	add_child_autofree(sprite)
	var fx := BattleFx.new()
	fx.push_squash("0:0", 2)
	fx.apply_sprite_fx(sprite, "0:0")
	assert_almost_eq(sprite.scale.x, BattleFx.SQUASH_SCALE.x, 0.0001, "旧路径仍写绝对挤压值")
	fx.pose_tag["0:0"] = "belly_up"
	fx.apply_sprite_fx(sprite, "0:0")
	assert_almost_eq(sprite.rotation_degrees, 90.0, 0.0001, "旧像素路径 belly_up 仍转 90°")
