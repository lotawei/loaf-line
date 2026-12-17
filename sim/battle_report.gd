class_name BattleReport
extends RefCounted

## 战斗结束那一刻对我方参战者做统计快照（绑定棋子实例 uid，不按 unit_id 聚合）。
## 由 RunLoop 在战斗结束 / 放弃本场 / 调试结算时调用；快照生成后，卖棋、2 合 1、
## 阵亡回席都不影响这份字典；不进存档。


static func build(run: RunLoop, won: bool) -> Dictionary:
	## 结构：{"round_index": int, "won": bool, "combatants": [{uid, unit_id, name, star, slot, 11 项统计}]}
	var combatants: Array = []
	if run._battle != null:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = run._battle.get_combatant(Battle.Side.PLAYER, slot)
			if unit == null:
				continue
			var piece: Dictionary = {}
			if run._field[slot] != null:
				piece = run._field[slot] as Dictionary
			var unit_id := unit.unit_id
			var def := run._catalog.get_unit(unit_id)
			var stats := run._battle.combatant_stats(Battle.Side.PLAYER, slot)
			var entry := {
				"uid": int(piece.get("uid", unit.meta_uid())),
				"unit_id": unit_id,
				"name": str(def.get("name", unit_id)),
				"star": int(piece.get("star", 1)),
				"slot": slot,
			}
			for key in stats.keys():
				entry[key] = stats[key]
			combatants.append(entry)
	return {"round_index": run._round_index, "won": won, "combatants": combatants}
