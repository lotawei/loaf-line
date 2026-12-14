extends RefCounted

## 战斗事件流里能真实判定「饰品代价生效」的信号；只读事件与战斗单位状态，不改规则。
## 没有真实信号（如暖垫开场更慢、铃铛纸箱被挤、蝴蝶结多承伤、创可贴少 1 血）不在此伪造。
## 由 RunDemoBattlePlayback 通过 preload 引用，避免新增全局 class 需要重新扫描工程缓存。

const LINES := {
	"lemon_slice": "柠檬片：有人酸得提前醒了",
	"mini_boots": "迷你雨靴：走路留下水洼",
	"small_quilt": "小被子：回了一口血，还是睡半拍",
	"yarn_ball": "毛线球：滚过去缠住脚了",
	"old_box": "旧纸箱：躲在箱里少动一拍",
}


static func detect(ev: Dictionary, battle: Battle) -> String:
	if battle == null:
		return ""
	var etype := str(ev.get("type", ""))
	if etype == "status_cleared":
		if str(ev.get("status", "")) == "drowsy" and str(ev.get("source", "")) == "lemon_slice":
			return "lemon_slice"
		return ""
	if etype == "status_applied":
		if str(ev.get("status", "")) != "drowsy":
			return ""
		var src := str(ev.get("source", ""))
		if src == "small_quilt" or src == "yarn_ball":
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
	return str(LINES.get(item_id, ""))
