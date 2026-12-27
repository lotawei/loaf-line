extends GutTest

## view/feedback_scheduler_parts.gd（FeedbackSchedulerParts：跳过气泡文案 / 金样湿毛巾
## 三星信息链 / 星级解析 / 触觉倍速过滤）直测 + FeedbackScheduler 4 个薄委托 /
## 常量别名 / 源码契约。从 view/feedback_scheduler.gd 原样迁出：行为 / 指令表 / 文案不变。

const PARTS_SCRIPT := preload("res://view/feedback_scheduler_parts.gd")


func _sched() -> FeedbackScheduler:
	return FeedbackScheduler.new()


func _skill_lookup() -> Dictionary:
	return {"wet_towel": "湿毛巾", "yawn": "打哈欠"}


func _opts(extra: Dictionary = {}) -> Dictionary:
	var o := {"skill_names": _skill_lookup(), "speed": 1.0, "gold_wet_towel": true}
	for k in extra.keys():
		o[k] = extra[k]
	return o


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


func _has_static_method(script: GDScript, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return int(m.get("flags", 0)) & METHOD_FLAG_STATIC != 0
	return false


func _gold_events() -> Array:
	return [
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
			"unit_id": "possum_flop",
		},
	]


func test_thin_delegates_const_alias_and_source_contract() -> void:
	var sched := _sched()
	for method_name in [
		"schedule",
		"status_label",
		"_skip_bubble_text",
		"_append_gold_wet_towel",
		"_caster_star",
		"_push_haptic",
	]:
		assert_true(sched.has_method(method_name), "FeedbackScheduler.%s 保留" % method_name)
	for method_name in ["skip_bubble_text", "append_gold_wet_towel", "caster_star", "push_haptic"]:
		assert_true(
			_has_static_method(PARTS_SCRIPT, method_name),
			"FeedbackSchedulerParts.%s 是 static" % method_name
		)
	assert_eq(
		FeedbackScheduler.GOLD_ENEMY_FRONT_SLOTS,
		FeedbackSchedulerParts.GOLD_ENEMY_FRONT_SLOTS,
		"常量别名同源"
	)
	assert_eq(FeedbackScheduler.GOLD_ENEMY_FRONT_SLOTS, [0, 1], "敌方前排两格")
	assert_eq(FeedbackScheduler.BUBBLE_FRAMES, 3, "气泡帧数仍在宿主")

	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/feedback_scheduler.gd")
	)
	assert_ne(src, "", "读到 view/feedback_scheduler.gd 源码")
	assert_true(
		src.split("\n").size() <= 300,
		"feedback_scheduler.gd 应 ≤300 行（现 %d）" % src.split("\n").size()
	)
	for gone in [
		'battle.skip_bubble." + reason',
		'"towel_cover"',
		'"damage_reduce"',
		'"pad_shake"',
		'return clampi(int(ev.get("star", 1)), 1, 3)',
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 feedback_scheduler.gd：%s" % gone)
	for delegate in [
		"FeedbackSchedulerParts.skip_bubble_text(reason)",
		"FeedbackSchedulerParts.append_gold_wet_towel(self, cmds, events, casters, speed, already_soft)",
		"FeedbackSchedulerParts.caster_star(opts, side, slot, ev)",
		"FeedbackSchedulerParts.push_haptic(cmds, haptic, speed, settlement)",
	]:
		assert_true(src.contains(delegate), "feedback_scheduler.gd 应委托：%s" % delegate)

	var parts_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/feedback_scheduler_parts.gd")
	)
	assert_ne(parts_src, "", "读到 view/feedback_scheduler_parts.gd 源码")
	assert_false(parts_src.contains("FeedbackScheduler.new()"), "helper 不反向引用 FeedbackScheduler")
	assert_false(parts_src.contains("FeedbackScheduler."), "helper 不反向引用 FeedbackScheduler 静态入口")
	assert_true(parts_src.contains("host.status_label("), "helper 走 host.status_label")
	assert_true(parts_src.contains("host._push_haptic("), "helper 走 host._push_haptic")


func test_skip_bubble_text_known_and_unknown_reason() -> void:
	for reason in ["drowsy", "play_dead", "hide", "bath", "slipper", "hesitate", "lay_flat"]:
		assert_eq(
			FeedbackSchedulerParts.skip_bubble_text(reason),
			I18n.t("battle.skip_bubble." + reason),
			"已知 reason %s 走 battle.skip_bubble.*" % reason
		)
	assert_eq(FeedbackSchedulerParts.skip_bubble_text("drowsy"), "犯困 · 歇一拍", "文案来自数据表")
	assert_eq(
		FeedbackSchedulerParts.skip_bubble_text("no_such_reason_xyz"),
		I18n.t("battle.skip_bubble.default"),
		"未知 reason 回落 default"
	)
	assert_eq(
		_sched()._skip_bubble_text("drowsy"),
		FeedbackSchedulerParts.skip_bubble_text("drowsy"),
		"host 薄委托同源"
	)


func test_caster_star_priority_and_clamp() -> void:
	var opts := {"caster_stars": {"1:2": 3, "0:0": 2}}
	assert_eq(FeedbackSchedulerParts.caster_star(opts, 0, 1, {}), 1, "未命中槽位 → 1")
	assert_eq(FeedbackSchedulerParts.caster_star(opts, 1, 2, {}), 3, "opts.caster_stars 命中")
	assert_eq(FeedbackSchedulerParts.caster_star(opts, 0, 0, {}), 2, "opts.caster_stars 另一槽")
	assert_eq(FeedbackSchedulerParts.caster_star(opts, 1, 2, {"star": 2}), 2, "事件字段优先于 opts")
	assert_eq(FeedbackSchedulerParts.caster_star(opts, 1, 2, {"star": 9}), 3, "事件 star 夹到 3")
	assert_eq(FeedbackSchedulerParts.caster_star(opts, 1, 2, {"star": 0}), 1, "事件 star 夹到 1")
	assert_eq(
		FeedbackSchedulerParts.caster_star({"caster_stars": {"0:1": 5}}, 0, 1, {}), 3, "opts 值夹到 3"
	)
	assert_eq(
		FeedbackSchedulerParts.caster_star({"caster_stars": {"0:1": -2}}, 0, 1, {}), 1, "opts 值夹到 1"
	)
	assert_eq(
		FeedbackSchedulerParts.caster_star({"caster_stars": "bad"}, 0, 1, {}),
		1,
		"caster_stars 非字典回落 1"
	)
	assert_eq(_sched()._caster_star(opts, 1, 2, {"star": 2}), 2, "host 薄委托同源")


func test_push_haptic_speed_gate_and_exceptions() -> void:
	var cmds: Array = []
	FeedbackSchedulerParts.push_haptic(cmds, "light", 1.0)
	assert_eq(_haptics(cmds), PackedStringArray(["light"]), "常速落 light")
	cmds.clear()
	FeedbackSchedulerParts.push_haptic(cmds, "light", 2.5)
	assert_eq(cmds.size(), 0, "×2.5 起静音 light")
	FeedbackSchedulerParts.push_haptic(cmds, "rigid", 3.0)
	assert_eq(cmds.size(), 0, "×3 静音 rigid")
	FeedbackSchedulerParts.push_haptic(cmds, "heavy", 3.0)
	assert_eq(_haptics(cmds), PackedStringArray(["heavy"]), "heavy 例外保留")
	cmds.clear()
	FeedbackSchedulerParts.push_haptic(cmds, "success", 3.0, true)
	assert_eq(_haptics(cmds), PackedStringArray(["success"]), "结算 settlement 例外")
	cmds.clear()
	FeedbackSchedulerParts.push_haptic(cmds, "warning", 3.0, true)
	assert_eq(_haptics(cmds), PackedStringArray(["warning"]), "结算 warning 例外")
	cmds.clear()
	FeedbackSchedulerParts.push_haptic(cmds, "light", 2.49)
	assert_eq(_haptics(cmds), PackedStringArray(["light"]), "未到 2.5 阈值仍落")

	var host_cmds: Array = []
	_sched()._push_haptic(host_cmds, "medium", 1.0)
	assert_eq(_haptics(host_cmds), PackedStringArray(["medium"]), "host 薄委托同源")
	var host_silent: Array = []
	_sched()._push_haptic(host_silent, "medium", 3.0)
	assert_eq(host_silent.size(), 0, "host 薄委托同样静音")
	var host_settle: Array = []
	_sched()._push_haptic(host_settle, "success", 3.0, true)
	assert_eq(_haptics(host_settle), PackedStringArray(["success"]), "host 薄委托保留结算")


func test_append_gold_wet_towel_fills_wet_pose_reduce_shake() -> void:
	var sched := _sched()
	var events := _gold_events()
	var cmds: Array = []
	FeedbackSchedulerParts.append_gold_wet_towel(sched, cmds, events, [events[1]], 1.0, false)
	var decals := _find(cmds, "decal")
	assert_eq(decals.size(), 1, "slot0 已有 hit → 只给 slot1 补水洼")
	assert_eq(int(decals[0].get("side", -1)), 1, "水洼落敌方")
	assert_eq(int(decals[0].get("slot", -1)), 1, "补在缺口槽")
	var wet_icons: Array = []
	var reduce_icons: Array = []
	for icon in _find(cmds, "status_icon"):
		if str(icon.get("status", "")) == "wet":
			wet_icons.append(icon)
			assert_eq(str(icon.get("label", "")), sched.status_label("wet"), "湿标文案走 status_label")
		elif str(icon.get("status", "")) == "damage_reduce":
			reduce_icons.append(icon)
			assert_eq(
				str(icon.get("label", "")),
				sched.status_label("damage_reduce"),
				"减伤标签走 status_label"
			)
	assert_eq(wet_icons.size(), 2, "敌方前排两格都挂湿标（已有 hit 的槽补挂不重复）")
	assert_eq(int(wet_icons[0].get("slot", -1)), 0, "slot0 由 hit 存在补挂湿标")
	assert_eq(int(wet_icons[1].get("slot", -1)), 1, "slot1 新补湿标")
	assert_eq(reduce_icons.size(), 1, "施法者自身减伤 1 拍")
	assert_eq(int(reduce_icons[0].get("side", -1)), 0, "减伤挂我方")
	assert_eq(int(reduce_icons[0].get("slot", -1)), 1, "减伤挂水獭槽")
	assert_eq(int(reduce_icons[0].get("beats", 0)), 1, "减伤 1 拍")
	var poses := _find(cmds, "pose")
	assert_eq(poses.size(), 1, "施法者盖巾姿势")
	assert_eq(str(poses[0].get("pose", "")), "towel_cover", "towel_cover")
	assert_eq(int(poses[0].get("frames", 0)), 2, "盖巾 2 帧")
	assert_eq(_find(cmds, "pad_shake").size(), 1, "草墩抖一下")
	assert_eq(_haptics(cmds), PackedStringArray(["soft"]), "already_soft=false 补 soft")

	## already_soft=true：不再补 soft 触觉，其余指令一致
	var soft_cmds: Array = []
	FeedbackSchedulerParts.append_gold_wet_towel(sched, soft_cmds, events, [events[1]], 1.0, true)
	assert_eq(_haptics(soft_cmds), PackedStringArray(), "already_soft=true 不再补 soft")
	assert_eq(soft_cmds.size(), cmds.size() - 1, "只少一条 soft haptic")

	## 已有 wet 标（已有 puddle/hit 的槽走 else 分支）不重复挂
	var again: Array = []
	for c in cmds:
		if (
			str(c.get("kind", "")) == "status_icon"
			and str(c.get("status", "")) == "wet"
			and int(c.get("slot", -1)) == 0
		):
			again.append(c.duplicate(true))
	var pre_wet := again.size()
	FeedbackSchedulerParts.append_gold_wet_towel(sched, again, events, [], 1.0, true)
	var wet_again := 0
	var wet_slot0 := 0
	for icon in _find(again, "status_icon"):
		if str(icon.get("status", "")) == "wet":
			wet_again += 1
			if int(icon.get("slot", -1)) == 0:
				wet_slot0 += 1
	assert_eq(pre_wet, 1, "预置 slot0 湿标 1 枚")
	assert_eq(wet_slot0, 1, "已有湿标不重复挂（slot0 仍 1 枚）")
	assert_eq(wet_again, 2, "slot0 保留 + slot1 新补 = 2 枚")


func test_schedule_gold_chain_matches_parts_by_value() -> void:
	var sched := _sched()
	var events := _gold_events()
	var with_gold := sched.schedule(events, _opts({"gold_wet_towel": true}))
	var without_gold := sched.schedule(events, _opts({"gold_wet_towel": false}))
	assert_true(with_gold.size() > without_gold.size(), "gold_wet_towel=true 追加信息链指令")
	var expected: Array = without_gold.duplicate(true)
	FeedbackSchedulerParts.append_gold_wet_towel(sched, expected, events, [events[1]], 1.0, false)
	assert_eq(with_gold, expected, "schedule 金样链路 == 直调 helper（逐值同源）")


func test_schedule_skip_and_status_chain_still_route_through_parts() -> void:
	var sched := _sched()
	var skip_cmds := sched.schedule(
		[{"type": "skip", "side": 0, "slot": 1, "reason": "drowsy", "unit_id": "snore_cotton"}],
		_opts()
	)
	assert_eq(
		str(_find(skip_cmds, "bubble")[0].get("text", "")),
		FeedbackSchedulerParts.skip_bubble_text("drowsy"),
		"schedule 跳过气泡文案走 helper"
	)
	var star_cmds := sched.schedule(
		[{"type": "skill", "side": 0, "slot": 0, "skill_id": "yawn", "star": 3, "unit_id": "x"}],
		_opts()
	)
	var star2_cmds := sched.schedule(
		[{"type": "skill", "side": 0, "slot": 0, "skill_id": "yawn", "star": 2, "unit_id": "x"}],
		_opts()
	)
	assert_eq(
		_find(star_cmds, "bubble").size(), _find(star2_cmds, "bubble").size(), "星级解析经薄委托仍产出同样气泡"
	)
	assert_eq(_haptics(star_cmds), PackedStringArray(["medium"]), "技能拍 medium 触觉保留")
