extends GutTest

## battle-fx-transients-extract：BattleFx 的一次性特效与血条反馈时钟块拆到 BattleFxTransients 后的契约。
## 只验证原样搬迁（薄委托 / 行数红线 / 常量别名 / advance 与四时钟基线 / 门控与最大值合并 / flush 与 clear）。

const HOST_PATH := "res://view/battle_fx.gd"
const HELPER_PATH := "res://view/battle_fx_transients.gd"
const HOST_MAX_LINES := 260
const HELPER_MAX_LINES := 240


class _FakeHost:
	extends RefCounted
	var pose_tag: Dictionary = {}
	var played: Array = []

	func play(side: int, slot: int, anim_state: StringName) -> void:
		played.append([side, slot, String(anim_state)])


func _digest(tag: String, data: Variant) -> String:
	var txt := JSON.stringify(data, "", true)
	return "%s %s" % [tag, txt.sha256_text()]


func _dump(fx: BattleFx) -> Dictionary:
	return {
		"slot_anims": fx.slot_anims.keys(),
		"rigs": fx.rigs.keys(),
		"motions": fx.motions.keys(),
		"squash_left": fx.squash_left.duplicate(true),
		"flash_left": fx.flash_left.duplicate(true),
		"flash_kind": fx.flash_kind.duplicate(true),
		"spark_left": fx.spark_left.duplicate(true),
		"hit_flash_left": fx.hit_flash_left.duplicate(true),
		"hp_states": fx.hp_states.duplicate(true),
		"decal_ids": fx.decal_ids.duplicate(true),
		"pose_tag": fx.pose_tag.duplicate(true),
	}


func _seed_hp(fx: BattleFx) -> void:
	fx.hp_states["0:0"] = {
		"unit_id": "corgi_wag",
		"max_hp": 6,
		"hp": 3,
		"trail": 6.0,
		"target": 3.0,
		"lag_from": 6.0,
		"lag_age": 0.0,
		"lag_delay": 0.12,
		"lag_catch": 0.18,
		"lag_active": true,
		"flash_left": 0.2,
		"pop_left": 0.15,
	}
	fx.hp_states["1:2"] = {
		"unit_id": "otter_towel",
		"max_hp": 5,
		"hp": 5,
		"trail": 4.0,
		"target": 5.0,
		"lag_from": 4.0,
		"lag_age": 0.0,
		"lag_delay": 0.1,
		"lag_catch": 0.0,
		"lag_active": true,
		"flash_left": 0.0,
		"pop_left": 0.0,
	}


func _seed_pushes(fx: BattleFx) -> void:
	fx.push_flash("0:0", 0.5)
	fx.push_flash("0:0", 0.2, "hit")
	fx.push_flash("1:1", 0.3, "hit")
	fx.push_spark("0:0", 0.4)
	fx.push_spark("0:0", 0.1)
	fx.push_hit_flash("0:0", 0.12)
	fx.push_hit_flash("0:0", 0.30)
	fx.push_squash("0:0", 2)
	fx.push_squash("0:1", 1)
	fx.push_decal("0:0", "  splash  ")
	fx.push_decal("0:1", "   ")
	fx.push_pose("0:0", "belly_up")
	fx.push_pose("0:1", "")
	fx.push_pose("bad", "faint")


func test_thin_delegates_and_source_contract() -> void:
	var src := FileAccess.get_file_as_string(HOST_PATH)
	var helper := FileAccess.get_file_as_string(HELPER_PATH)
	assert_gt(helper.length(), 0, "helper 文件存在")
	assert_lte(src.split("\n").size(), HOST_MAX_LINES, "battle_fx.gd 应 ≤260 行")
	assert_lte(helper.split("\n").size(), HELPER_MAX_LINES, "helper 应 ≤240 行")
	var delegates := [
		"BattleFxTransients.flush_transients(self)",
		"return BattleFxTransients.advance(self, delta, speed)",
		"BattleFxTransients.push_flash(self, key, sec, kind)",
		"BattleFxTransients.push_spark(self, key, sec)",
		"BattleFxTransients.push_hit_flash(self, key, sec)",
		"return BattleFxTransients._tick_hit_flash(self, dt)",
		"return BattleFxTransients._tick_hp(self, dt)",
		"return BattleFxTransients._tick_spark(self, dt)",
		"return BattleFxTransients._tick_flash(self, dt)",
		"BattleFxTransients.push_squash(self, key, frames)",
		"BattleFxTransients.push_decal(self, key, decal_id)",
		"return BattleFxTransients.decal_id_of(self, key)",
		"BattleFxTransients.push_pose(self, key, pose)",
		"return BattleFxTransients._tick_squash(self, dt)",
		"return BattleFxTransients.texture_for(self, key, fallback)",
		"BattleFxTransients.apply_sprite_fx(self, sprite, key)",
	]
	for call in delegates:
		assert_true(src.contains(call), "宿主薄委托逐条转调：%s" % call)
	# 搬迁后的实现不得残留在宿主
	assert_false(src.contains('st["lag_age"]'), "血条时钟实现已迁出宿主")
	assert_false(src.contains("flash_left.erase(key)"), "闪白时钟实现已迁出宿主")
	# helper 全 static
	var bare_funcs := 0
	var static_funcs := 0
	for line in helper.split("\n"):
		if line.begins_with("static func "):
			static_funcs += 1
		elif line.begins_with("func "):
			bare_funcs += 1
	assert_eq(bare_funcs, 0, "helper 全部函数是 static")
	assert_gte(static_funcs, 15, "helper 至少 15 个 static 函数")
	# helper 不得反向引用 BattleFx（注释行除外）
	for line in helper.split("\n"):
		var stripped := line.strip_edges()
		if stripped.begins_with("#"):
			continue
		assert_false(stripped.contains("BattleFx."), "helper 不反向引用 BattleFx：%s" % stripped)


func test_const_aliases_share_the_same_truth() -> void:
	var src := FileAccess.get_file_as_string(HOST_PATH)
	assert_eq(BattleFxTransients.FRAME_SEC, 0.125, "FRAME_SEC 真值在 helper")
	assert_eq(BattleFx.FRAME_SEC, BattleFxTransients.FRAME_SEC, "宿主 FRAME_SEC 别名同源")
	assert_eq(BattleFxTransients.SQUASH_SCALE, Vector2(1.12, 0.82))
	assert_eq(BattleFx.SQUASH_SCALE, BattleFxTransients.SQUASH_SCALE, "宿主 SQUASH_SCALE 别名同源")
	assert_true(src.contains("const FRAME_SEC := BattleFxTransients.FRAME_SEC"))
	assert_true(src.contains("const SQUASH_SCALE := BattleFxTransients.SQUASH_SCALE"))


func test_advance_and_clock_snapshots_match_baseline() -> void:
	# 基线取自拆分前探针（拆前拆后逐字节一致）
	var fx := BattleFx.new()
	_seed_pushes(fx)
	_seed_hp(fx)
	assert_eq(
		_digest("push", _dump(fx)),
		"push 00fa3a8b0b2703bdc38138ed76e961d7539a70bc26cdd0e17d84de90683a1bec",
		"push_* 后字典快照基线"
	)
	assert_eq(fx.decal_id_of("0:0"), "splash")
	assert_eq(fx.decal_id_of("9:9"), "")
	var deltas := [
		[0.01, 1.0], [0.05, 1.0], [0.11, 1.0], [0.07, 2.0], [0.5, 0.5], [1.0, 3.0], [2.0, 1.0]
	]
	var expected := [
		"adv0 e15dabab398ee4600dfd0213d73fe0cab8aad651d38eb155e1ef66ef73d184dd",
		"adv1 63e87b3392613596579b3a0044f0c231903dd2e1138b7452b9c29ae7f2c52003",
		"adv2 97877645b126ee2be087ecc9a4de8eb79561b6b4cdabbd7f8b336d4c076f861e",
		"adv3 d598f6f8a33ef1e9e2197cc8f0f8660f62954acb5da8eed11b7238be7f587d18",
		"adv4 ee506f64df0fc0c906dfc8a12516823638ebe6809740712e4fcd53eaf3b53e3b",
		"adv5 ee506f64df0fc0c906dfc8a12516823638ebe6809740712e4fcd53eaf3b53e3b",
		"adv6 ee506f64df0fc0c906dfc8a12516823638ebe6809740712e4fcd53eaf3b53e3b",
	]
	var changed_log: Array = []
	for i in range(deltas.size()):
		var d: Array = deltas[i]
		var ch := fx.advance(float(d[0]), float(d[1]))
		changed_log.append("%d:%s" % [i, str(ch)])
		assert_eq(_digest("adv%d" % i, _dump(fx)), expected[i], "advance 第 %d 组快照基线" % i)
	assert_eq(
		",".join(changed_log),
		"0:true,1:true,2:true,3:true,4:true,5:false,6:false",
		"advance 的 changed 返回值基线（时钟归零后返回 false）"
	)
	assert_false(BattleFx.new().advance(0.1, 1.0), "空宿主 advance 返回 false")


func test_push_flash_spark_hit_flash_max_merge_and_owner_gate() -> void:
	assert_ne(VfxLibrary.hit_feedback_owner(), "", "前置：当前数据 impact_burst 接管命中反馈")
	var fx := BattleFx.new()
	fx.push_flash("k", 0.5, "hit")
	assert_false(fx.flash_left.has("k"), "命中通道有负责人：旧命中染色不写")
	fx.push_hit_flash("k", 0.2)
	assert_false(fx.hit_flash_left.has("k"), "命中通道有负责人：旧命中闪白不写")
	fx.push_flash("k", 0.5)
	fx.push_flash("k", 0.2)
	assert_eq(float(fx.flash_left["k"]), 0.5, "技能高亮取最大值合并")
	assert_eq(str(fx.flash_kind["k"]), "skill")
	fx.push_flash("k", 0.9)
	assert_eq(float(fx.flash_left["k"]), 0.9, "更大值覆盖")
	fx.push_spark("k", 0.4)
	fx.push_spark("k", 0.1)
	assert_eq(float(fx.spark_left["k"]), 0.4, "星花取最大值合并")
	fx.push_spark("k", 0.6)
	assert_eq(float(fx.spark_left["k"]), 0.6)
	# 临时让负责人空缺，验证未接管时的旧命中通道仍按最大值合并
	var saved: Dictionary = VfxRecipe._recipe_cache.duplicate(true)
	VfxRecipe._recipe_cache["impact_burst"] = VfxRecipe.MISSING_RECIPE
	var owner_free := VfxLibrary.hit_feedback_owner()
	fx.push_flash("h", 0.3, "hit")
	fx.push_flash("h", 0.1, "hit")
	fx.push_hit_flash("h", 0.12)
	fx.push_hit_flash("h", 0.30)
	var merged_flash := float(fx.flash_left.get("h", 0.0))
	var merged_kind := str(fx.flash_kind.get("h", ""))
	var merged_hit := float(fx.hit_flash_left.get("h", 0.0))
	VfxRecipe._recipe_cache = saved
	assert_eq(owner_free, "", "缺配方时没人接管命中通道")
	assert_eq(merged_flash, 0.3, "无负责人时命中染色取最大值合并")
	assert_eq(merged_kind, "hit")
	assert_eq(merged_hit, 0.3, "无负责人时命中闪白取最大值合并")


func test_push_squash_decal_pose_baselines() -> void:
	var fx := BattleFx.new()
	fx.push_squash("k", 2)
	assert_almost_eq(float(fx.squash_left["k"]), 2.0 * BattleFx.FRAME_SEC, 0.0001, "挤压按帧数折秒")
	fx.push_squash("k", 1)
	assert_almost_eq(float(fx.squash_left["k"]), 0.25, 0.0001, "更小帧数不覆盖")
	fx.push_squash("k", 3)
	assert_almost_eq(float(fx.squash_left["k"]), 0.375, 0.0001, "更大帧数覆盖")
	fx.push_decal("k", "   ")
	assert_false(fx.decal_ids.has("k"), "空贴花忽略")
	fx.push_decal("k", " splash ")
	assert_eq(str(fx.decal_ids["k"]), "splash", "贴花去空白")
	assert_eq(fx.decal_id_of("k"), "splash")
	fx.push_pose("k", "")
	assert_false(fx.pose_tag.has("k"), "空姿态忽略")
	fx.push_pose("k", "belly_up")
	assert_eq(str(fx.pose_tag["k"]), "belly_up", "姿态落表")
	# faint 触发 host.play，无冒号的 key 只落表不播
	var fake := _FakeHost.new()
	BattleFxTransients.push_pose(fake, "1:2", "faint")
	assert_eq(fake.played, [[1, 2, "faint"]], "faint 调 host.play")
	assert_eq(str(fake.pose_tag.get("1:2", "")), "faint")
	BattleFxTransients.push_pose(fake, "weird", "faint")
	assert_eq(str(fake.pose_tag.get("weird", "")), "faint", "无冒号 key 仍落表")
	assert_eq(fake.played.size(), 1, "无冒号 key 不触发 play")
	# 真实宿主：没有逐帧播放器 / rig 时 faint 也只是落表不报错
	var real := BattleFx.new()
	real.push_pose("3:4", "faint")
	assert_eq(str(real.pose_tag.get("3:4", "")), "faint")


func test_flush_transients_keeps_anim_state_and_clear_clears_all() -> void:
	var fx := BattleFx.new()
	fx.motions["0:0"] = "motion"
	fx.rigs["0:0"] = "rig"
	fx.slot_anims["0:0"] = "player"
	fx.decal_ids["0:0"] = "splash"
	fx.pose_tag["0:0"] = "belly_up"
	fx.flash_left["0:0"] = 0.5
	fx.flash_kind["0:0"] = "skill"
	fx.spark_left["0:0"] = 0.4
	fx.hit_flash_left["0:0"] = 0.2
	fx.squash_left["0:0"] = 0.25
	_seed_hp(fx)
	fx.flush_transients()
	assert_true(fx.flash_left.is_empty(), "flush 清闪白")
	assert_true(fx.flash_kind.is_empty(), "flush 清闪白类型")
	assert_true(fx.spark_left.is_empty(), "flush 清星花")
	assert_true(fx.hit_flash_left.is_empty(), "flush 清命中闪白")
	assert_true(fx.squash_left.is_empty(), "flush 清挤压")
	assert_true(fx.hp_states.is_empty(), "flush 清血条状态")
	assert_true(fx.motions.has("0:0"), "flush 保留 motions 状态机")
	assert_true(fx.rigs.has("0:0"), "flush 保留 rigs 状态机")
	assert_true(fx.slot_anims.has("0:0"), "flush 保留 slot_anims 状态机")
	assert_true(fx.decal_ids.has("0:0"), "flush 保留贴花")
	assert_true(fx.pose_tag.has("0:0"), "flush 保留姿态")
	fx.clear()
	for name in [
		"slot_anims",
		"motions",
		"rigs",
		"squash_left",
		"flash_left",
		"flash_kind",
		"spark_left",
		"hit_flash_left",
		"decal_ids",
		"pose_tag",
		"hp_states",
	]:
		var d: Dictionary = fx.get(name)
		assert_true(d.is_empty(), "clear 清空 %s" % name)


func _sprite(unit_id: String) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.size = Vector2(104, 104)
	sprite.texture = UnitArtFlat.load_composite(unit_id)
	add_child_autofree(sprite)
	return sprite


func test_advance_drives_slot_anims_and_rigs() -> void:
	var fx := BattleFx.new()
	var player := UnitAnimPlayer.load_for("snore_cotton")
	assert_not_null(player, "旧像素棋子有逐帧表")
	fx.slot_anims["0:0"] = player
	var rig := UnitRig.attach(_sprite("snore_cotton"), "snore_cotton")
	assert_not_null(rig, "分件 rig 可挂在立绘上")
	fx.rigs["0:0"] = rig
	var before_frame := player.frame_index
	var changed := fx.advance(0.125, 1.0)
	assert_true(changed, "播放器前进帧时 advance 返回 true")
	assert_ne(player.frame_index, before_frame, "slot_anims 播放器随 dt 前进一帧")
	assert_almost_eq(rig.elapsed_ms(), 125.0, 0.01, "rig 按 dt*1000 毫秒推进")
	fx.advance(0.05, 2.0)
	assert_almost_eq(rig.elapsed_ms(), 225.0, 0.01, "倍速作用在 rig 推进上（dt*speed*1000）")
	# 只留时钟的宿主：四时钟归零后 advance 返回 false
	var quiet := BattleFx.new()
	quiet.flash_left["k"] = 0.1
	quiet.flash_kind["k"] = "skill"
	quiet.spark_left["k"] = 0.1
	quiet.squash_left["k"] = 0.1
	assert_true(quiet.advance(0.5, 1.0), "时钟未清时有变化")
	assert_false(quiet.advance(0.1, 1.0), "时钟清空后无变化")
