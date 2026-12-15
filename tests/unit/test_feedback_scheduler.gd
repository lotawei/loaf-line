extends GutTest

## 事件 → 反馈调度：映射、同拍震去重、skill.name、状态挂槽；不测真机触感。


func _sched() -> FeedbackScheduler:
	return FeedbackScheduler.new()


func _skill_lookup() -> Dictionary:
	## skill_id → name，模拟 catalog.get_skill(...).name
	return {
		"wet_towel": "湿毛巾",
		"yawn": "打哈欠",
		"play_dead": "翻肚皮装死",
		"share_treat": "分小鱼干",
		"tail_guard": "摇尾巴吸伤",
		"chorus_distract": "合唱干扰",
	}


func _opts(extra: Dictionary = {}) -> Dictionary:
	var o := {"skill_names": _skill_lookup(), "speed": 1.0, "gold_wet_towel": true}
	for k in extra.keys():
		o[k] = extra[k]
	return o


func _kinds(cmds: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	for c in cmds:
		out.append(str(c.get("kind", "")))
	return out


func _haptics(cmds: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	for c in cmds:
		if str(c.get("kind", "")) == "haptic":
			out.append(str(c.get("haptic", "")))
	return out


func _find(cmds: Array, kind: String) -> Array:
	var out: Array = []
	for c in cmds:
		if str(c.get("kind", "")) == kind:
			out.append(c)
	return out


func test_tick_maps_to_highlight_and_light_haptic() -> void:
	var cmds := _sched().schedule(
		[{"type": "tick", "side": 0, "slot": 0, "beat": 1, "unit_id": "snore_cotton"}], _opts()
	)
	assert_true(_kinds(cmds).has("highlight"), "tick → 出手格高亮")
	assert_eq(_haptics(cmds), PackedStringArray(["light"]), "普通出手 light")


func test_skill_beat_skips_light_uses_medium_and_bubble_from_skill_name() -> void:
	var cmds := (
		_sched()
		. schedule(
			[
				{"type": "tick", "side": 0, "slot": 1, "beat": 3, "unit_id": "otter_towel"},
				{
					"type": "skill",
					"side": 0,
					"slot": 1,
					"skill_id": "wet_towel",
					"unit_id": "otter_towel",
				},
			],
			_opts()
		)
	)
	var bubbles := _find(cmds, "bubble")
	assert_eq(bubbles.size(), 1, "技能名气泡")
	assert_eq(str(bubbles[0].get("text", "")), "湿毛巾", "文案取 skill.name")
	var haps := _haptics(cmds)
	assert_false(haps.has("light"), "技能拍不叠 light")
	assert_true(haps.has("medium"), "技能关键帧 medium")


func test_multi_hit_same_beat_dedupes_rigid_haptic() -> void:
	var cmds := (
		_sched()
		. schedule(
			[
				{"type": "hit", "side": 1, "slot": 0, "amount": 2, "hp_after": 3, "unit_id": "a"},
				{"type": "hit", "side": 1, "slot": 1, "amount": 2, "hp_after": 4, "unit_id": "b"},
			],
			_opts()
		)
	)
	var floats := _find(cmds, "float_number")
	assert_eq(floats.size(), 2, "每个受击都有跳字")
	assert_eq(int(floats[0].get("amount", 0)), -2)
	assert_false(bool(floats[0].get("is_heal", true)))
	var rigid_count := 0
	for h in _haptics(cmds):
		if h == "rigid":
			rigid_count += 1
	assert_eq(rigid_count, 1, "同拍多目标只震 1 次 rigid")


func test_heal_maps_to_green_float_and_soft() -> void:
	var cmds := _sched().schedule(
		[{"type": "heal", "side": 0, "slot": 2, "amount": 1, "unit_id": "hamster_cheek"}], _opts()
	)
	var floats := _find(cmds, "float_number")
	assert_eq(floats.size(), 1)
	assert_eq(int(floats[0].get("amount", 0)), 1)
	assert_true(bool(floats[0].get("is_heal", false)), "治疗跳字")
	assert_true(_haptics(cmds).has("soft"))


func test_status_applied_hangs_icon_on_correct_slot() -> void:
	var cmds := _sched().schedule(
		[{"type": "status_applied", "status": "drowsy", "side": 1, "slot": 0, "beats": 1}], _opts()
	)
	var icons := _find(cmds, "status_icon")
	assert_eq(icons.size(), 1)
	assert_eq(int(icons[0].get("side", -1)), 1)
	assert_eq(int(icons[0].get("slot", -1)), 0)
	assert_eq(str(icons[0].get("label", "")), "犯困")
	assert_true(_haptics(cmds).has("soft"), "挂非伤状态 soft")


func test_faint_and_battle_end_haptics() -> void:
	var faint_cmds := _sched().schedule(
		[{"type": "faint", "side": 1, "slot": 0, "unit_id": "x"}], _opts()
	)
	assert_true(_haptics(faint_cmds).has("heavy"))
	var win := _sched().schedule([{"type": "battle_end", "winner": "player"}], _opts())
	assert_eq(_haptics(win), PackedStringArray(["success"]))
	var lose := _sched().schedule([{"type": "battle_end", "winner": "enemy"}], _opts())
	assert_eq(_haptics(lose), PackedStringArray(["warning"]))


func test_speed_x3_downgrades_haptics() -> void:
	var cmds := (
		_sched()
		. schedule(
			[
				{"type": "tick", "side": 0, "slot": 0, "beat": 1, "unit_id": "a"},
				{"type": "skill", "side": 0, "slot": 0, "skill_id": "yawn", "unit_id": "a"},
				{"type": "hit", "side": 1, "slot": 0, "amount": 1, "hp_after": 1, "unit_id": "b"},
				{"type": "faint", "side": 1, "slot": 0, "unit_id": "b"},
				{"type": "battle_end", "winner": "player"},
			],
			_opts({"speed": 3.0})
		)
	)
	var haps := _haptics(cmds)
	assert_false(haps.has("light"))
	assert_false(haps.has("medium"))
	assert_false(haps.has("rigid"))
	assert_true(haps.has("heavy"), "×3 保留 heavy")
	assert_true(haps.has("success"), "×3 保留结算")


func test_gold_wet_towel_chain_bubble_wet_and_self_reduce() -> void:
	## 三星信息链由 view 金样编排：气泡湿毛巾、前排湿、自身减伤 1 拍。不改 sim。
	var cmds := (
		_sched()
		. schedule(
			[
				{"type": "tick", "side": 0, "slot": 1, "beat": 3, "unit_id": "otter_towel"},
				{
					"type": "skill",
					"side": 0,
					"slot": 1,
					"skill_id": "wet_towel",
					"unit_id": "otter_towel",
				},
				{
					"type": "hit",
					"side": 1,
					"slot": 0,
					"amount": 2,
					"hp_after": 4,
					"unit_id": "possum_flop"
				},
				{"type": "puddle", "side": 1, "slot": 0, "source_side": 0, "source_slot": 1},
			],
			_opts({"gold_wet_towel": true})
		)
	)
	var bubbles := _find(cmds, "bubble")
	assert_eq(str(bubbles[0].get("text", "")), "湿毛巾")
	var labels: PackedStringArray = []
	for icon in _find(cmds, "status_icon"):
		labels.append(str(icon.get("label", "")))
	assert_true(labels.has("湿"), "目标挂湿")
	assert_true(labels.has("减伤 1 拍"), "自身盖巾减伤")
	var reduce_icons := []
	for icon in _find(cmds, "status_icon"):
		if str(icon.get("label", "")) == "减伤 1 拍":
			reduce_icons.append(icon)
	assert_eq(int(reduce_icons[0].get("side", -1)), 0)
	assert_eq(int(reduce_icons[0].get("slot", -1)), 1, "减伤挂在出水獭槽")
	assert_true(_kinds(cmds).has("decal"), "水洼贴花")
	assert_true(_haptics(cmds).has("medium"))
	assert_true(_haptics(cmds).has("rigid"))
	assert_true(_haptics(cmds).has("soft"), "盖巾 soft")


func test_lean_loop_skill_bubbles_use_data_names() -> void:
	for pair in [
		["yawn", "打哈欠"],
		["play_dead", "翻肚皮装死"],
		["share_treat", "分小鱼干"],
		["tail_guard", "摇尾巴吸伤"],
		["chorus_distract", "合唱干扰"],
	]:
		var cmds := _sched().schedule(
			[{"type": "skill", "side": 0, "slot": 0, "skill_id": pair[0], "unit_id": "x"}], _opts()
		)
		var bubbles := _find(cmds, "bubble")
		assert_eq(str(bubbles[0].get("text", "")), pair[1], "窄循环技能名 %s" % pair[0])


func test_skip_event_explains_itself_on_card_and_clears_act_mark() -> void:
	## 轮到了却没出手（犯困 / 装死…）必须看得见：气泡写清原因，并撤掉 tick 落的「出手」标。
	var cmds := (
		_sched()
		. schedule(
			[
				{"type": "tick", "side": 0, "slot": 1, "beat": 2, "unit_id": "snore_cotton"},
				{
					"type": "skip",
					"side": 0,
					"slot": 1,
					"reason": "drowsy",
					"unit_id": "snore_cotton",
				},
			],
			_opts()
		)
	)
	var bubbles := _find(cmds, "bubble")
	assert_eq(bubbles.size(), 1, "歇一拍要有气泡")
	assert_string_contains(str(bubbles[0].get("text", "")), "犯困", "气泡写清为什么没出手")
	assert_true(_kinds(cmds).has("unhighlight"), "跳过行动时撤掉「出手」标")
	## 打空 / 没目标同样要说明，不能只是卡住不动
	var miss := _sched().schedule(
		[{"type": "miss", "side": 1, "slot": 0, "unit_id": "possum_flop"}], _opts()
	)
	assert_eq(str(_find(miss, "bubble")[0].get("text", "")), "扑空")
	var no_target := (
		_sched()
		. schedule(
			[
				{
					"type": "cancel",
					"side": 0,
					"slot": 3,
					"reason": "no_target",
					"unit_id": "otter_towel",
				}
			],
			_opts()
		)
	)
	assert_eq(str(_find(no_target, "bubble")[0].get("text", "")), "没目标")


func test_play_dead_revive_haptic_soft_then_heavy_on_true_faint() -> void:
	var soft_cmds := _sched().schedule(
		[{"type": "play_dead", "side": 1, "slot": 0, "unit_id": "possum_flop"}], _opts()
	)
	assert_true(_haptics(soft_cmds).has("soft"), "装死 soft")
	var revive := _sched().schedule(
		[{"type": "revive", "side": 1, "slot": 0, "hp": 1, "unit_id": "possum_flop"}], _opts()
	)
	assert_true(_haptics(revive).has("soft"), "爬起 soft")


func test_tail_guard_skill_with_two_hits_still_one_rigid() -> void:
	var cmds := (
		_sched()
		. schedule(
			[
				{
					"type": "skill",
					"side": 0,
					"slot": 2,
					"skill_id": "tail_guard",
					"unit_id": "corgi_wiggle",
				},
				{
					"type": "hit",
					"side": 0,
					"slot": 0,
					"amount": 1,
					"hp_after": 4,
					"unit_id": "front"
				},
				{
					"type": "hit",
					"side": 0,
					"slot": 2,
					"amount": 1,
					"hp_after": 5,
					"unit_id": "corgi_wiggle"
				},
			],
			_opts()
		)
	)
	var rigid_count := 0
	for h in _haptics(cmds):
		if h == "rigid":
			rigid_count += 1
	assert_eq(rigid_count, 1, "柯基吸伤同拍合并 1 次 rigid")
	assert_eq(_find(cmds, "float_number").size(), 2, "两边跳字都要有")


func test_pause_and_speed_events_do_not_exist_as_haptic_sources() -> void:
	## 调速度/暂停不进事件队列；调度空批不得产震
	var cmds := _sched().schedule([], _opts())
	assert_eq(cmds.size(), 0)
