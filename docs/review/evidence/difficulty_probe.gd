extends SceneTree

## 难度探针：批量种子自动对局，量化 demo 的通关率 / 断崖回合。
##
## 用法（必须放在项目根目录跑，class_name 全局类只在 res:// 内可见）：
##   cd /Users/work/game/loaf-line
##   cp docs/review/evidence/difficulty_probe.gd .
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s difficulty_probe.gd
##   rm difficulty_probe.gd && git status --short
##
## 策略：跳商店事件 → 贪心买光货架 → 按 data/units 的 preferred_row 自动摆位。
## 输出：每局胜场/心数/结局 + 每回合落败次数直方图。
## 注意：卡死局（phase 仍是 BATTLE）会单独计入，不计为落败 —— 那是 P0-01/P0-02 的症状。

const FRONT := [0, 1]
const BACK := [2, 3, 4]
const SEED_FROM := 1
const SEED_TO := 20
const MAX_BEATS := 400

var _catalog: UnitCatalog


func _init() -> void:
	_catalog = UnitCatalog.new()
	_catalog.load_all()
	var total_wins := 0
	var clears := 0
	var over := 0
	var stalled := 0
	var round_loss := {}
	for seed_v in range(SEED_FROM, SEED_TO + 1):
		var r := _play(seed_v)
		total_wins += int(r["wins"])
		match str(r["phase"]):
			"RUN_CLEAR":
				clears += 1
			"RUN_OVER":
				over += 1
			_:
				stalled += 1
		for rd in r["lost_rounds"]:
			round_loss[rd] = int(round_loss.get(rd, 0)) + 1
		print(
			"seed %2d  wins=%d hearts=%d phase=%s lost_rounds=%s"
			% [seed_v, int(r["wins"]), int(r["hearts"]), str(r["phase"]), str(r["lost_rounds"])]
		)
	var n: float = float(SEED_TO - SEED_FROM + 1)
	print(
		"--- %d 局：平均胜场 %.2f · 通关 %d · 失败 %d · 卡死 %d"
		% [int(n), float(total_wins) / n, clears, over, stalled]
	)
	print("--- 各回合落败次数：%s" % str(round_loss))
	quit()


func _play(seed_v: int) -> Dictionary:
	var run := RunLoop.new(_catalog)
	run.start_run(seed_v)
	var lost_rounds: Array = []
	for _round in 16:
		_action_shop(run)
		_auto_place(run)
		if not run.go_to_lineup():
			break
		if not run.begin_battle():
			break
		var beats := 0
		while beats < MAX_BEATS and int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
			beats += 1
			run.step_battle()
		var snap: Dictionary = run.snapshot()
		if int(snap["phase"]) == RunLoop.Phase.SETTLE:
			if not bool(run.settle_info()["won"]):
				lost_rounds.append(int(snap["round_index"]))
			run.return_to_shop()
	var final_snap: Dictionary = run.snapshot()
	var phase_name := "UNFINISHED"
	match int(final_snap["phase"]):
		RunLoop.Phase.RUN_CLEAR:
			phase_name = "RUN_CLEAR"
		RunLoop.Phase.RUN_OVER:
			phase_name = "RUN_OVER"
	return {
		"wins": int(final_snap["wins"]),
		"hearts": int(final_snap["hearts"]),
		"phase": phase_name,
		"lost_rounds": lost_rounds,
	}


func _action_shop(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	for _pass in 3:
		var offers: Array = run.shop_offers()
		var bought := false
		for i in offers.size():
			if bool((offers[i] as Dictionary).get("sold", false)):
				continue
			if run.buy_shop_slot(i):
				bought = true
		if not bought:
			break


func _auto_place(run: RunLoop) -> void:
	for _pass in 10:
		if run.bench_count() == 0:
			return
		var placed := false
		for bi in run.bench_count():
			var piece: Dictionary = run.bench_piece(bi)
			var def := _catalog.get_unit(str(piece.get("unit_id", "")))
			var order: Array = (
				FRONT + BACK if str(def.get("preferred_row", "front")) == "front" else BACK + FRONT
			)
			for slot in order:
				if run.field_piece(slot).is_empty() and run.place_from_bench(bi, slot):
					placed = true
					break
			if placed:
				break
		if not placed:
			return
