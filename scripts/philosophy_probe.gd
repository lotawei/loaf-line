extends SceneTree

## 处世哲学首批（6 技能 + 3 羁绊）数值探针：确定性、死循环与上限检查。
##
## 用法：
##   "$GODOT_BIN" --headless --path . -s scripts/philosophy_probe.gd
##
## 检查项（不依赖商店池；新 6 只未进 _LEAN_UNIT_IDS，这里直接摆上 Battle）：
##   ① 无死循环：每局都在 90 拍内结束（打满由 force_finish 按剩余血量判）
##   ② 无无限叠盾：单场全场最大护盾 / 单场护盾总发放有界（<= 90 拍上限内的线性增长）
##   ③ 无无限真伤 / 无限免死：躺平学真伤、天命人命硬按「每单位每场上限」封顶
##   ④ 确定性：同摆位同 seed 跑两遍，事件序列 hash 一致
##
## 末行 `[philosophy_probe] RESULT PASS|FAIL ...` 供脚本抓取；有 FAIL 时退出码 1。

const MAX_BEATS := 90
const UNIT_IDS := [
	"capybara_drift", "whale_float", "shiba_sigh", "owl_tilt", "fox_envy", "snakehead_guard"
]
const STRESS_BASE := ["snore_cotton", "possum_flop", "hamster_cheek", "otter_towel", "sparrow_chorus"]
const STRESS_HABITS := ["laoyoutiao", "tianmingren", "tangpingxue"]
## 90 拍上限内的硬上界（远超正常值即说明有失控循环）
const SHIELD_CAP := 120
const SHIELD_GAIN_CAP := 400

var _catalog: UnitCatalog
var _failures: int = 0
var _worst_beats: int = 0
var _worst_shield: int = 0
var _worst_shield_gain: int = 0
var _max_true_hits: int = 0
var _max_cheat_deaths: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_catalog = UnitCatalog.new()
	_catalog.load_all()
	_scan_mirror_rotations()
	_scan_habit_stress()
	_scan_skill_loops()
	var verdict := "PASS" if _failures == 0 else "FAIL"
	print(
		(
			"[philosophy_probe] RESULT %s failures=%d worst_beats=%d max_shield=%d shield_gain=%d max_true_hits=%d max_cheat_deaths=%d"
			% [
				verdict,
				_failures,
				_worst_beats,
				_worst_shield,
				_worst_shield_gain,
				_max_true_hits,
				_max_cheat_deaths,
			]
		)
	)
	quit(0 if _failures == 0 else 1)


func _scan_mirror_rotations() -> void:
	## 6 只新棋镜像摆满 5 格（轮转 6 套，每只都进 5 套），双方同阵容连打 90 拍。
	for rotation in UNIT_IDS.size():
		var ids: Array = []
		for i in Board.SLOT_COUNT:
			ids.append(UNIT_IDS[(rotation + i) % UNIT_IDS.size()])
		var first := _run_mirror(ids, [])
		var second := _run_mirror(ids, [])
		var ok: bool = first["signature"] == second["signature"]
		_check(ok, "mirror#%d determinism signature mismatch" % rotation)
		_check_outcome("mirror#%d" % rotation, first)
		print(
			(
				"[philosophy_probe] mirror#%d %s beats=%d winner=%s max_shield=%d shield_gain=%d true_hits=%d cheat=%d"
				% [
					rotation,
					str(ids),
					int(first["beats"]),
					str(first["winner"]),
					int(first["max_shield"]),
					int(first["shield_gain"]),
					int(first["true_hits"]),
					int(first["cheat_deaths"]),
				]
			)
		)


func _scan_habit_stress() -> void:
	## 3 条新羁绊顶满档（4/4/3）：5 只不同 id 各补三条哲学羁绊，双方镜像。
	var first := _run_mirror(STRESS_BASE, STRESS_HABITS)
	var second := _run_mirror(STRESS_BASE, STRESS_HABITS)
	_check(first["signature"] == second["signature"], "habit_stress determinism mismatch")
	_check_outcome("habit_stress", first)
	print(
		(
			"[philosophy_probe] habit_stress beats=%d winner=%s max_shield=%d shield_gain=%d true_hits=%d cheat=%d"
			% [
				int(first["beats"]),
				str(first["winner"]),
				int(first["max_shield"]),
				int(first["shield_gain"]),
				int(first["true_hits"]),
				int(first["cheat_deaths"]),
			]
		)
	)


func _scan_skill_loops() -> void:
	## 单技能极端局：我方 5 只同名新棋 vs 敌方 5 只常见老棋（含反方向），查无限叠盾 / 死循环。
	for unit_id in UNIT_IDS:
		var result := _run_side_battle(unit_id, "hamster_cheek")
		_check_outcome("loop_%s" % unit_id, result)
		print(
			(
				"[philosophy_probe] loop_%s beats=%d winner=%s max_shield=%d shield_gain=%d true_hits=%d"
				% [
					unit_id,
					int(result["beats"]),
					str(result["winner"]),
					int(result["max_shield"]),
					int(result["shield_gain"]),
					int(result["true_hits"]),
				]
			)
		)
	var reverse := _run_side_battle("hamster_cheek", "owl_tilt")
	_check_outcome("loop_reverse_owl_tilt", reverse)
	print(
		(
			"[philosophy_probe] loop_reverse_owl_tilt beats=%d winner=%s max_shield=%d shield_gain=%d"
			% [
				int(reverse["beats"]),
				str(reverse["winner"]),
				int(reverse["max_shield"]),
				int(reverse["shield_gain"]),
			]
		)
	)


func _run_mirror(ids: Array, extra_habits: Array) -> Dictionary:
	var battle := Battle.new(_catalog)
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			battle.place(side, slot, str(ids[slot]))
			var unit := battle.get_combatant(side, slot)
			for habit_id in extra_habits:
				if not unit.has_habit(str(habit_id)):
					unit.habits.append(str(habit_id))
	return _play(battle)


func _run_side_battle(player_id: String, enemy_id: String) -> Dictionary:
	var battle := Battle.new(_catalog)
	for slot in range(Board.SLOT_COUNT):
		battle.place(Battle.Side.PLAYER, slot, player_id)
		battle.place(Battle.Side.ENEMY, slot, enemy_id)
	return _play(battle)


func _play(battle: Battle) -> Dictionary:
	battle.start()
	var guard := 0
	var max_shield := 0
	while not battle.is_finished() and guard < MAX_BEATS:
		battle.step()
		guard += 1
		for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
			for slot in range(Board.SLOT_COUNT):
				var unit: Combatant = battle.get_combatant(side, slot)
				if unit != null and unit.is_alive():
					max_shield = maxi(max_shield, unit._shield_value())
	if not battle.is_finished():
		battle.force_finish()
	var events: Array = battle.events()
	var shield_gain := 0
	var true_hits := 0
	var cheat_deaths := 0
	var signature := 17
	for ev in events:
		match str(ev.get("type", "")):
			"shield_gain":
				shield_gain += int(ev.get("amount", 0))
			"habit":
				if str(ev.get("effect", "")) == "lay_flat_front_damage":
					true_hits += 1
				elif str(ev.get("effect", "")) == "death_cheat_once":
					cheat_deaths += 1
		signature = (signature * 131 + str(ev).hash()) % 2147483647
	return {
		"beats": battle.beat_count(),
		"finished": battle.is_finished(),
		"winner": battle.winner(),
		"max_shield": max_shield,
		"shield_gain": shield_gain,
		"true_hits": true_hits,
		"cheat_deaths": cheat_deaths,
		"events": events.size(),
		"signature": signature,
	}


func _check_outcome(label: String, result: Dictionary) -> void:
	var beats := int(result["beats"])
	var max_shield := int(result["max_shield"])
	var shield_gain := int(result["shield_gain"])
	var true_hits := int(result["true_hits"])
	var cheat_deaths := int(result["cheat_deaths"])
	_worst_beats = maxi(_worst_beats, beats)
	_worst_shield = maxi(_worst_shield, max_shield)
	_worst_shield_gain = maxi(_worst_shield_gain, shield_gain)
	_max_true_hits = maxi(_max_true_hits, true_hits)
	_max_cheat_deaths = maxi(_max_cheat_deaths, cheat_deaths)
	_check(bool(result["finished"]), "%s battle did not finish" % label)
	_check(beats <= MAX_BEATS, "%s exceeded beat cap: %d" % [label, beats])
	_check(max_shield <= SHIELD_CAP, "%s shield runaway: %d" % [label, max_shield])
	_check(shield_gain <= SHIELD_GAIN_CAP, "%s shield gain runaway: %d" % [label, shield_gain])
	## 真伤每单位每场最多 2 次（3 档躺平学），免死每单位每场 1 次（2 档天命人）。
	_check(true_hits <= 10 * 2, "%s true damage runaway: %d" % [label, true_hits])
	_check(cheat_deaths <= 10, "%s cheat death runaway: %d" % [label, cheat_deaths])


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	_failures += 1
	print("[philosophy_probe] FAIL ", message)
