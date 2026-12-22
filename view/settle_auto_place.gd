class_name SettleAutoPlace
extends RefCounted

## C 方案：结算收尾自动一键上阵。
## 阵亡棋子按创可贴规则回备战席之后（sim/run_memory.gd，规则不动），玩家不必再手点
## 「一键上阵」：结算结束、进商店/上阵页之前，这里把备战席按战力补回空位。
## 只转手一次 RunLoop.auto_place_best()（只填空位、按战力降序），因此：
##   · 不造假棋子 —— 备战席不够就留正常空位；
##   · 幂等 —— 再调一次，棋盘与备战席逐格不变（同一只不会占两格）；
##   · 敌方无感 —— 只碰玩家的 _bench / _field。
## 补位之后棋盘就是真状态，旧的开战快照必须作废：幽灵格随之消失，
## 只在顶部提示条（view/lineup_notice.gd）留一句人话。

const NOTE_CORE_KEY := "lineup.settle_auto_note"
const NOTE_REST_KEY := "lineup.settle_auto_rest"


static func fainted_count(run: RunLoop, pre_battle: Dictionary) -> int:
	## 本场阵亡 = 开战前站在场上、现在带创可贴躺在备战席的那几只。
	if run == null:
		return 0
	var want: Dictionary = {}
	for slot in pre_battle:
		var uid := int(pre_battle[slot])
		if uid > 0:
			want[uid] = true
	if want.is_empty():
		return 0
	var count := 0
	for i in run.bench_count():
		var piece: Dictionary = run.bench_piece(i)
		if not want.has(int(piece.get("uid", 0))):
			continue
		if bool(piece.get("bandage", false)):
			count += 1
	return count


static func note_text(fainted: int, placed: int) -> String:
	if fainted <= 0:
		return ""
	var text := I18n.t(NOTE_CORE_KEY, {"count": fainted})
	if placed < fainted:
		text += I18n.t(NOTE_REST_KEY, {"placed": placed, "rest": fainted - placed})
	return text


static func apply(run: RunLoop, pre_battle: Dictionary = {}) -> Dictionary:
	## 必须紧跟在 run.return_to_shop() 成功之后（或已在商店/上阵页）调用：
	## auto_place_best 只在这两个相位工作，结算相位点了也不会动。
	var fainted := fainted_count(run, pre_battle)
	var placed := 0
	if run != null:
		placed = run.auto_place_best()
	pre_battle.clear()
	return {
		"fainted": fainted,
		"placed": placed,
		"note": note_text(fainted, placed),
	}


static func lineup_hint(run: RunLoop, pre_battle: Dictionary) -> String:
	## 兜底：万一没走到补位（旧流程直接调 sim），棋盘上还有幽灵格时仍要说清棋子没丢。
	var ghosts := LineupCards.ghost_count(run, pre_battle)
	if ghosts > 0:
		return LineupCards.ghost_hint(ghosts)
	return ""
