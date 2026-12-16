class_name FeedbackScheduler
extends RefCounted

## 战斗反馈调度：消费 sim 事件批次 → UI / 镜头 / haptic 指令。
## 不改规则、不为单角色在 sim 打补丁。金样湿毛巾的三星信息链仅 view 编排。

const STATUS_LABELS := {
	"wet": "湿",
	"drowsy": "犯困",
	"stretch": "伸懒腰",
	"miss_prone": "易空",
	"play_dead": "装死",
	"damage_reduce": "减伤 1 拍",
	"nap_blanket": "盖巾",
	"raincoat": "雨衣",
	## 处世哲学首批 6 只的状态：状态签不显示原始 id
	"hesitate": "犹豫",
	"blend": "和光同尘",
	"wuwei_lay": "无为而治",
	"envy_curse": "德不配位",
	"bury_head": "埋头",
}

const BUBBLE_FRAMES := 3
const GOLD_ENEMY_FRONT_SLOTS := [0, 1]  ## Board.Slot.FRONT_LEFT / FRONT_RIGHT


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
				(
					cmds
					. append(
						{
							"kind": "bubble",
							"side": int(ev.get("side", 0)),
							"slot": int(ev.get("slot", 0)),
							"text": text,
							"frames": BUBBLE_FRAMES,
							"skill_id": sid,
						}
					)
				)
				_push_haptic(cmds, "medium", speed)
				_lean_pose(cmds, ev, sid)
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
							"label": STATUS_LABELS.get(st, st),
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
							"text": "免疫",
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
							"text": "扑空",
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
								"text": "没目标",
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
							"text": "毛团挡下",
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
							"label": STATUS_LABELS["play_dead"],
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
	## 跳过行动的气泡文案：把「为什么没出手」直接写在卡片上。
	var labels := {
		"drowsy": "犯困 · 歇一拍",
		"play_dead": "装死中 · 歇一拍",
		"hide": "藏着 · 歇一拍",
		"bath": "泡澡 · 歇一拍",
		"slipper": "拖鞋 · 歇一拍",
		"hesitate": "犹豫 · 歇一拍",
		"lay_flat": "躺平悟道 · 歇一拍",
	}
	return str(labels.get(reason, "歇一拍"))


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
						"label": STATUS_LABELS["wet"],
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
							"label": STATUS_LABELS["wet"],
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
					"label": STATUS_LABELS["damage_reduce"],
					"beats": 1,
				}
			)
		)
		cmds.append({"kind": "pad_shake", "frames": 2})
	if not already_soft:
		_push_haptic(cmds, "soft", speed)


func _lean_pose(cmds: Array, ev: Dictionary, skill_id: String) -> void:
	var side := int(ev.get("side", 0))
	var slot := int(ev.get("slot", 0))
	match skill_id:
		"yawn":
			cmds.append({"kind": "decal", "decal": "yawn_cloud", "side": side, "slot": slot})
			cmds.append({"kind": "pose", "side": side, "slot": slot, "pose": "yawn", "frames": 3})
		"share_treat":
			cmds.append(
				{"kind": "pose", "side": side, "slot": slot, "pose": "share_fish", "frames": 2}
			)
		"tail_guard":
			cmds.append(
				{"kind": "pose", "side": side, "slot": slot, "pose": "tail_guard", "frames": 3}
			)
		"chorus_distract":
			cmds.append({"kind": "decal", "decal": "notes", "side": side, "slot": slot})
			cmds.append({"kind": "pose", "side": side, "slot": slot, "pose": "sing", "frames": 3})
		"wet_towel":
			cmds.append(
				{"kind": "pose", "side": side, "slot": slot, "pose": "swing_towel", "frames": 2}
			)
		_:
			pass


func _push_haptic(cmds: Array, haptic: String, speed: float, settlement: bool = false) -> void:
	if speed >= 2.5 and not settlement and haptic != "heavy":
		return
	cmds.append({"kind": "haptic", "haptic": haptic})
