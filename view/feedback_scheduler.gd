class_name FeedbackScheduler
extends RefCounted

## 战斗反馈调度：消费 sim 事件批次 → UI / 镜头 / haptic 指令；金样湿毛巾三星信息链仅 view 编排（helper 在 FeedbackSchedulerParts）。

const BUBBLE_FRAMES := 3
const GOLD_ENEMY_FRONT_SLOTS := FeedbackSchedulerParts.GOLD_ENEMY_FRONT_SLOTS  ## Board.Slot.FRONT_LEFT / FRONT_RIGHT


static func status_label(status: String) -> String:
	return RunDemoBattleFeed.status_name(status)


func schedule(events: Array, opts: Dictionary = {}) -> Array:
	var skill_names: Dictionary = opts.get("skill_names", {})
	var speed := float(opts.get("speed", 1.0))
	var gold_wet := bool(opts.get("gold_wet_towel", true))
	var cmds: Array = []
	var has_skill := false
	var wet_towel_casters: Array = []
	for ev in events:
		if str(ev.get("type", "")) == "skill":
			has_skill = true
			if str(ev.get("skill_id", "")) == "wet_towel":
				wet_towel_casters.append(ev)

	var emitted_rigid := false
	var emitted_soft_status := false

	for ev in events:
		match str(ev.get("type", "")):
			"tick":
				(
					cmds
					. append(
						{
							"kind": "highlight",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
						}
					)
				)
				if not has_skill:
					_push_haptic(cmds, "light", speed)
			"skill":
				var sid := str(ev.get("skill_id", ""))
				var text := str(skill_names.get(sid, sid))
				var caster_side := int(ev.get("side", 0))
				var caster_slot := int(ev.get("slot", 0))
				(
					cmds
					. append(
						{
							"kind": "bubble",
							"side": caster_side,
							"slot": caster_slot,
							"text": text,
							"frames": BUBBLE_FRAMES,
							"skill_id": sid,
						}
					)
				)
				_push_haptic(cmds, "medium", speed)
				SkillPoseMap.append_cmds(cmds, ev, sid)
				var star := _caster_star(opts, caster_side, caster_slot, ev)
				SkillVfxTells.append_cmds(cmds, ev, sid, star)
			"hit":
				(
					cmds
					. append(
						{
							"kind": "float_number",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"amount": -int(ev.get("amount", 0)),
							"is_heal": false,
						}
					)
				)
				(
					cmds
					. append(
						{
							"kind": "squash",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"frames": 2,
						}
					)
				)
				if not emitted_rigid:
					_push_haptic(cmds, "rigid", speed)
					emitted_rigid = true
			"heal":
				(
					cmds
					. append(
						{
							"kind": "float_number",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"amount": int(ev.get("amount", 0)),
							"is_heal": true,
						}
					)
				)
				_push_haptic(cmds, "soft", speed)
			"status_applied":
				var st := str(ev.get("status", ""))
				(
					cmds
					. append(
						{
							"kind": "status_icon",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"status": st,
							"label": status_label(st),
							"beats": int(ev.get("beats", 1)),
						}
					)
				)
				if not emitted_soft_status:
					_push_haptic(cmds, "soft", speed)
					emitted_soft_status = true
			"skip":
				## 犯困 / 装死 / 藏起来等跳过行动：卡片给气泡并撤掉 tick 落的「出手」标，否则玩家只看到轮到它却什么都没发生。
				(
					cmds
					. append(
						{
							"kind": "bubble",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"text": _skip_bubble_text(str(ev.get("reason", ""))),
							"frames": BUBBLE_FRAMES,
						}
					)
				)
				(
					cmds
					. append(
						{
							"kind": "unhighlight",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
						}
					)
				)
			"status_immune":
				## 大智若愚：被控时卡片上直接写「免疫」
				(
					cmds
					. append(
						{
							"kind": "bubble",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"text": I18n.t("battle.bubble.immune"),
							"frames": BUBBLE_FRAMES,
						}
					)
				)
			"miss":
				(
					cmds
					. append(
						{
							"kind": "bubble",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"text": I18n.t("battle.bubble.miss"),
							"frames": BUBBLE_FRAMES,
						}
					)
				)
			"cancel":
				if str(ev.get("reason", "")) == "no_target":
					(
						cmds
						. append(
							{
								"kind": "bubble",
								"side": int(ev.get("side", 0)),
								"slot": int(ev.get("slot", 0)),
								"text": I18n.t("battle.bubble.no_target"),
								"frames": BUBBLE_FRAMES,
							}
						)
					)
			"fur_block":
				(
					cmds
					. append(
						{
							"kind": "bubble",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"text": I18n.t("battle.bubble.fur_block"),
							"frames": BUBBLE_FRAMES,
						}
					)
				)
			"puddle":
				(
					cmds
					. append(
						{
							"kind": "decal",
							"decal": "puddle",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
						}
					)
				)
			"play_dead":
				(
					cmds
					. append(
						{
							"kind": "pose",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"pose": "belly_up",
							"frames": 3,
						}
					)
				)
				(
					cmds
					. append(
						{
							"kind": "status_icon",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"status": "play_dead",
							"label": status_label("play_dead"),
							"beats": 1,
						}
					)
				)
				_push_haptic(cmds, "soft", speed)
			"revive":
				(
					cmds
					. append(
						{
							"kind": "float_number",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"amount": int(ev.get("hp", 1)),
							"is_heal": true,
						}
					)
				)
				_push_haptic(cmds, "soft", speed)
			"faint":
				(
					cmds
					. append(
						{
							"kind": "pose",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"pose": "faint",
							"frames": 1,
						}
					)
				)
				_push_haptic(cmds, "heavy", speed)
			"battle_end":
				var winner := str(ev.get("winner", ""))
				if winner == "player":
					_push_haptic(cmds, "success", speed, true)
				elif winner == "enemy":
					_push_haptic(cmds, "warning", speed, true)
			_:
				pass

	if gold_wet and not wet_towel_casters.is_empty():
		_append_gold_wet_towel(cmds, events, wet_towel_casters, speed, emitted_soft_status)

	return cmds


func _skip_bubble_text(reason: String) -> String:
	return FeedbackSchedulerParts.skip_bubble_text(reason)


func _append_gold_wet_towel(cmds, events, casters, speed, already_soft) -> void:
	FeedbackSchedulerParts.append_gold_wet_towel(self, cmds, events, casters, speed, already_soft)


func _caster_star(opts: Dictionary, side: int, slot: int, ev: Dictionary) -> int:
	return FeedbackSchedulerParts.caster_star(opts, side, slot, ev)


func _push_haptic(cmds: Array, haptic: String, speed: float, settlement: bool = false) -> void:
	FeedbackSchedulerParts.push_haptic(cmds, haptic, speed, settlement)
