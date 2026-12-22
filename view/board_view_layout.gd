class_name BoardViewLayout
extends RefCounted

## 阵容预览 / 上阵 / 战场共用站位：敌上玩下；我方前 2 靠上（靠近敌）、后 3 在下。


static func player_row_order() -> Array:
	## 从上到下绘制：先前排，再后排。
	return [
		[Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT],
		[Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT],
	]


static func enemy_row_order() -> Array:
	## 敌方从上到下：先后排（远端），再前排（靠近我方）。
	return [
		[Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT],
		[Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT],
	]


static func player_front_is_toward_enemy() -> bool:
	var rows: Array = player_row_order()
	return rows[0].has(Board.Slot.FRONT_LEFT) and rows[0].has(Board.Slot.FRONT_RIGHT)


static func enemy_deploying_label() -> String:
	return I18n.t("battle.deploying")


static func enemy_side_label() -> String:
	## 开战按钮与敌方后排之间的侧标签（zh 中文文本见文案表，不用中点以免缺字方块）。
	return I18n.t("battle.side.enemy")


static func player_side_label() -> String:
	## 与敌方侧对称；不用中点。
	return I18n.t("battle.side.player")
