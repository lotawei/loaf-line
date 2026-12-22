extends RefCounted

## 战斗事件流里能真实判定「饰品代价生效」的信号；只读事件与战斗单位状态，不改规则。
## 暖垫没有代价（cost 为空）故无代价信号；铃铛/蝴蝶结/创可贴只在新事件（item_proc / hp_shift）真实发生时提示。
## 由 RunDemoBattlePlayback 通过 preload 引用，避免新增全局 class 需要重新扫描工程缓存。

const LINE_KEYS := {
	"lemon_slice": "battle.item_signal.lemon_slice",
	"mini_boots": "battle.item_signal.mini_boots",
	"small_quilt": "battle.item_signal.small_quilt",
	"yarn_ball": "battle.item_signal.yarn_ball",
	"old_box": "battle.item_signal.old_box",
	"bell_collar": "battle.item_signal.bell_collar",
	"bow": "battle.item_signal.bow",
	"bandage": "battle.item_signal.bandage",
	"park_bench": "battle.item_signal.park_bench",
	"morning_fan": "battle.item_signal.morning_fan",
}


static func detect(ev: Dictionary, battle: Battle) -> String:
	if battle == null:
		return ""
	var etype := str(ev.get("type", ""))
	if etype == "item_proc":
		var proc_id := str(ev.get("item_id", ""))
		return proc_id if LINE_KEYS.has(proc_id) else ""
	if etype == "hp_shift":
		var hp_src := str(ev.get("source", ""))
		if hp_src == "bandage" or hp_src == "park_bench":
			return hp_src
		return ""
	if etype == "status_cleared":
		if str(ev.get("status", "")) == "drowsy" and str(ev.get("source", "")) == "lemon_slice":
			return "lemon_slice"
		return ""
	if etype == "status_applied":
		if str(ev.get("status", "")) != "drowsy":
			return ""
		var src := str(ev.get("source", ""))
		if src == "small_quilt" or src == "yarn_ball" or src == "morning_fan":
			return src
		return ""
	if etype == "puddle":
		## 自己行动后在自己格子留水洼：source_side/slot 与格子一致，且单位确实戴着迷你雨靴。
		if int(ev.get("source_side", -1)) != int(ev.get("side", -2)):
			return ""
		if int(ev.get("source_slot", -1)) != int(ev.get("slot", -2)):
			return ""
		var unit: Combatant = battle.get_combatant(int(ev.get("side", 0)), int(ev.get("slot", 0)))
		if unit != null and unit.item_id() == "mini_boots":
			return "mini_boots"
		return ""
	if etype == "skip" and str(ev.get("reason", "")) == "hide":
		var boxed: Combatant = battle.get_combatant(int(ev.get("side", 0)), int(ev.get("slot", 0)))
		if boxed != null and boxed.item_id() == "old_box":
			return "old_box"
	return ""


static func line_for(item_id: String) -> String:
	if not LINE_KEYS.has(item_id):
		return ""
	return I18n.t(str(LINE_KEYS[item_id]))
