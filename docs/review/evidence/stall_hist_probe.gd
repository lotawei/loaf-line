extends SceneTree

## 卡死探针：复现「双方各 2 只毛茸茸 + 各 1 只仓鼠 → 战斗永不结束」并给出事件直方图。
##
## 用法（放在项目根目录跑）：
##   cd /Users/work/game/loaf-line
##   cp docs/review/evidence/stall_hist_probe.gd .
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s stall_hist_probe.gd
##   rm stall_hist_probe.gd && git status --short
##
## 会打印：卡死状态下最近 100 拍的事件类型直方图 + 最近 12 条事件。
## 判定：若 100 拍内 hit 几乎都被 fur_block 吃掉、heal 与 hit 数量相当 → 命中 P0-01。

const BEATS_BEFORE_WINDOW := 200
const WINDOW := 100

var _catalog: UnitCatalog


func _init() -> void:
	_catalog = UnitCatalog.new()
	_catalog.load_all()
	var run := RunLoop.new(_catalog)
	run.start_run(4)  # seed 4 第 3 回合为已知卡死局面
	for r in 2:
		_shop(run)
		_place(run)
		run.go_to_lineup()
		run.begin_battle()
		var g := 0
		while g < 400 and int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
			g += 1
			run.step_battle()
		run.return_to_shop()
	_shop(run)
	_place(run)
	run.go_to_lineup()
	run.begin_battle()
	var b: Battle = run.battle()
	for i in BEATS_BEFORE_WINDOW:
		run.step_battle()
	var before := b.events().size()
	for i in WINDOW:
		run.step_battle()
	var all_evs: Array = b.events()
	var hist := {}
	for i in range(before, all_evs.size()):
		var t := str((all_evs[i] as Dictionary).get("type", "?"))
		hist[t] = int(hist.get(t, 0)) + 1
	print("finished=%s  最近 %d 拍事件直方图：%s" % [str(b.is_finished()), WINDOW, str(hist)])
	print("最近 12 条：")
	for i in range(maxi(0, all_evs.size() - 12), all_evs.size()):
		print("  ", str(all_evs[i]))
	_dump_units(b, run)
	quit()


func _dump_units(b: Battle, run: RunLoop) -> void:
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for s in Board.SLOT_COUNT:
			var u: Combatant = b.get_combatant(side, s)
			if u == null:
				continue
			print(
				(
					"  %s slot%d %s hp=%d/%d playdead=%s hidden=%s slipper=%s bathing=%s statuses=%s"
					% [
						"P" if side == 0 else "E",
						s,
						u.unit_id,
						u.hp,
						u.max_hp,
						str(u.is_play_dead()),
						str(u._is_hidden()),
						str(u._is_slipper()),
						str(u._is_bathing()),
						str(u._statuses),
					]
				)
			)


func _shop(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	for _p in 3:
		var offers: Array = run.shop_offers()
		var bought := false
		for i in offers.size():
			if bool((offers[i] as Dictionary).get("sold", false)):
				continue
			if run.buy_shop_slot(i):
				bought = true
		if not bought:
			break


func _place(run: RunLoop) -> void:
	var front := [0, 1]
	var back := [2, 3, 4]
	for _p in 10:
		if run.bench_count() == 0:
			return
		var placed := false
		for bi in run.bench_count():
			var piece: Dictionary = run.bench_piece(bi)
			var def := _catalog.get_unit(str(piece.get("unit_id", "")))
			var order: Array = (
				front + back if str(def.get("preferred_row", "front")) == "front" else back + front
			)
			for slot in order:
				if run.field_piece(slot).is_empty() and run.place_from_bench(bi, slot):
					placed = true
					break
			if placed:
				break
		if not placed:
			return
