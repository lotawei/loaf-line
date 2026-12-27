class_name FeedbackSchedulerParts
extends RefCounted

## 战斗反馈调度的 helper 块：跳过气泡文案 / 金样湿毛巾三星信息链 / 星级解析 /
## 触觉倍速过滤 原样从 view/feedback_scheduler.gd 迁出（行为 / 指令表 / 文案零变化）。
## 全 static，`host` 为 FeedbackScheduler 实例：动态调 host.status_label /
## host._push_haptic（不写具体类型、不反向引用 FeedbackScheduler 以避免
## class_name 循环引用，同 view/tutorial_flow.gd / view/synergy_banner.gd）。

const GOLD_ENEMY_FRONT_SLOTS := [0, 1]  ## Board.Slot.FRONT_LEFT / FRONT_RIGHT


static func skip_bubble_text(reason: String) -> String:
	## 跳过行动的气泡文案：把「为什么没出手」直接写在卡片上（battle.skip_bubble.<reason>）。
	var key := "battle.skip_bubble." + reason
	return I18n.t(key) if I18n.has(key) else I18n.t("battle.skip_bubble.default")


static func append_gold_wet_towel(
	host, cmds: Array, events: Array, casters: Array, speed: float, already_soft: bool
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
						"label": host.status_label("wet"),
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
							"label": host.status_label("wet"),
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
					"label": host.status_label("damage_reduce"),
					"beats": 1,
				}
			)
		)
		cmds.append({"kind": "pad_shake", "frames": 2})
		if not already_soft:
			host._push_haptic(cmds, "soft", speed)


static func caster_star(opts: Dictionary, side: int, slot: int, ev: Dictionary) -> int:
	## 星级优先读事件字段，其次 opts.caster_stars["side:slot"]，再退回 1。
	if ev.has("star"):
		return clampi(int(ev.get("star", 1)), 1, 3)
	var stars: Variant = opts.get("caster_stars", {})
	if typeof(stars) == TYPE_DICTIONARY:
		var key := "%d:%d" % [side, slot]
		if stars.has(key):
			return clampi(int(stars[key]), 1, 3)
	return 1


static func push_haptic(
	cmds: Array, haptic: String, speed: float, settlement: bool = false
) -> void:
	if speed >= 2.5 and not settlement and haptic != "heavy":
		return
	cmds.append({"kind": "haptic", "haptic": haptic})
