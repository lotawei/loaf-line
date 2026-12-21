class_name FeedbackScheduler
extends RefCounted

## 战斗反馈调度：消费 sim 事件批次 → UI / 镜头 / haptic 指令。
## 不改规则、不为单角色在 sim 打补丁。金样湿毛巾的三星信息链仅 view 编排。

const BUBBLE_FRAMES := 3
const GOLD_ENEMY_FRONT_SLOTS := [0, 1]  ## Board.Slot.FRONT_LEFT / FRONT_RIGHT


static func status_label(status: String) -> String:
	## 状态签文案与战斗日志共用 RunDemoBattleFeed.status_name（data/i18n battle.status.*）。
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
		var etype := str(ev.get("type", ""))
		match etype:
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
				## 犯困 / 装死 / 藏起来等跳过行动：卡片上给一句气泡，并撤掉 tick 落的「出手」标，
				## 否则玩家只看到轮到了它、却什么也没发生。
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
	## 跳过行动的气泡文案：把「为什么没出手」直接写在卡片上（battle.skip_bubble.<reason>）。
	var key := "battle.skip_bubble." + reason
	return I18n.t(key) if I18n.has(key) else I18n.t("battle.skip_bubble.default")


func _append_gold_wet_towel(
	cmds: Array, events: Array, casters: Array, speed: float, already_soft: bool
) -> void:
	## 金样：信息链「湿毛巾 → 前排湿 → 自身减伤 1 拍」。三星规则数据后置时由 view 编排。
	var wet_slots: Dictionary = {}
	for ev in events:
		var t := str(ev.get("type", ""))
		if t == "puddle" or (t == "hit" and int(ev.get("side", -1)) == 1):
			wet_slots["%d:%d" % [int(ev.get("side", 0)), int(ev.get("slot", 0))]] = ev
	## 演示信息链：对敌方前排两格补「湿」+ 水洼（不改 sim 伤害目标）
	for slot in GOLD_ENEMY_FRONT_SLOTS:
		var key := "%d:%d" % [1, slot]
		if not wet_slots.has(key):
			cmds.append({"kind": "decal", "decal": "puddle", "side": 1, "slot": slot})
			(
				cmds
				. append(
					{
						"kind": "status_icon",
						"side": 1,
						"slot": slot,
						"status": "wet",
						"label": status_label("wet"),
						"beats": 1,
					}
				)
			)
		else:
			## 已有 puddle/hit：确保挂湿标
			var has_wet := false
			for c in cmds:
				if (
					str(c.get("kind", "")) == "status_icon"
					and str(c.get("status", "")) == "wet"
					and int(c.get("side", -1)) == 1
					and int(c.get("slot", -1)) == slot
				):
					has_wet = true
					break
			if not has_wet:
				(
					cmds
					. append(
						{
							"kind": "status_icon",
							"side": 1,
							"slot": slot,
							"status": "wet",
							"label": status_label("wet"),
							"beats": 1,
						}
					)
				)

	for caster in casters:
		(
			cmds
			. append(
				{
					"kind": "pose",
					"side": int(caster.get("side", 0)),
					"slot": int(caster.get("slot", 0)),
					"pose": "towel_cover",
					"frames": 2,
				}
			)
		)
		(
			cmds
			. append(
				{
					"kind": "status_icon",
					"side": int(caster.get("side", 0)),
					"slot": int(caster.get("slot", 0)),
					"status": "damage_reduce",
					"label": status_label("damage_reduce"),
					"beats": 1,
				}
			)
		)
		cmds.append({"kind": "pad_shake", "frames": 2})
	if not already_soft:
		_push_haptic(cmds, "soft", speed)


## 星级优先读事件字段，其次 opts.caster_stars["side:slot"]，再退回 1。
func _caster_star(opts: Dictionary, side: int, slot: int, ev: Dictionary) -> int:
	if ev.has("star"):
		return clampi(int(ev.get("star", 1)), 1, 3)
	var stars: Variant = opts.get("caster_stars", {})
	if typeof(stars) == TYPE_DICTIONARY:
		var key := "%d:%d" % [side, slot]
		if stars.has(key):
			return clampi(int(stars[key]), 1, 3)
	return 1


func _push_haptic(cmds: Array, haptic: String, speed: float, settlement: bool = false) -> void:
	if speed >= 2.5 and not settlement and haptic != "heavy":
		return
	cmds.append({"kind": "haptic", "haptic": haptic})
