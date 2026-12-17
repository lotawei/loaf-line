extends GutTest

## 战斗结算「本场之最」：统计累计、uid 快照（卖棋不变）、纯函数称号判定（平局/门槛/不凑）。

const STAT_FIELDS := [
	"damage_dealt",
	"damage_taken",
	"shield_absorbed",
	"healed",
	"shielded",
	"skips",
	"misses",
	"actions",
	"skills_cast",
	"kills",
	"died_beat",
]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _fixed_run_battle() -> RunLoop:
	## 固定回合 1 对局：水獭毛巾 / 呼噜棉棉 / 仓鼠腮帮 打 负鼠翻车 / 仓鼠腮帮。
	var run := RunLoop.new(_catalog())
	run.start_run(1)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	assert_true(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1}))
	assert_true(run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1}))
	assert_true(run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1}))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_RIGHT))
	assert_true(run.place_from_bench(0, Board.Slot.BACK_MIDDLE))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var guard := 0
	while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE and guard < 200:
		run.step_battle()
		guard += 1
	return run


func _fighter(
	uid: int,
	damage_dealt: int,
	damage_taken: int,
	healed: int = 0,
	skips: int = 0,
	shielded: int = 0,
	slot: int = 0,
) -> Dictionary:
	return {
		"uid": uid,
		"unit_id": "otter_towel",
		"name": "水獭毛巾",
		"star": 2,
		"slot": slot,
		"damage_dealt": damage_dealt,
		"damage_taken": damage_taken,
		"shield_absorbed": 0,
		"healed": healed,
		"shielded": shielded,
		"skips": skips,
		"misses": 0,
		"actions": 0,
		"skills_cast": 0,
		"kills": 0,
		"died_beat": -1,
	}


func test_fixed_battle_stats_snapshot_and_freeze_after_sell() -> void:
	var run := _fixed_run_battle()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE, "固定对局应打完进结算")
	var report := run.last_battle_report
	assert_true(bool(report.get("won", false)), "固定对局玩家应获胜")
	assert_eq(int(report.get("round_index", 0)), 1)
	var list: Array = report.get("combatants", [])
	assert_eq(list.size(), 3, "只快照我方上阵的 3 只")
	var by_uid: Dictionary = {}
	for entry in list:
		var e: Dictionary = entry
		by_uid[int(e["uid"])] = e
		for field in STAT_FIELDS:
			assert_true(e.has(field), "快照缺少统计字段 %s" % field)
	assert_eq(str(by_uid[1]["name"]), "水獭毛巾")
	assert_eq(str(by_uid[1]["unit_id"]), "otter_towel")
	assert_eq(int(by_uid[1]["star"]), 1)
	assert_eq(int(by_uid[1]["slot"]), 0)
	## 固定数值：水獭打 4 掉 4；呼噜打 3 杀 1；仓鼠打 4 奶 2 杀 1。
	assert_eq(int(by_uid[1]["damage_dealt"]), 4)
	assert_eq(int(by_uid[1]["damage_taken"]), 4)
	assert_eq(int(by_uid[1]["actions"]), 2)
	assert_eq(int(by_uid[1]["skills_cast"]), 2)
	assert_eq(int(by_uid[1]["died_beat"]), -1)
	assert_eq(int(by_uid[2]["damage_dealt"]), 3)
	assert_eq(int(by_uid[2]["kills"]), 1)
	assert_eq(int(by_uid[2]["misses"]), 0)
	assert_eq(int(by_uid[2]["skips"]), 0)
	assert_eq(int(by_uid[3]["damage_dealt"]), 4)
	assert_eq(int(by_uid[3]["healed"]), 2)
	assert_eq(int(by_uid[3]["kills"]), 1)
	## 平局：水獭与仓鼠伤害同为 4，uid 小的水獭拿输出王；仓鼠拿奶妈。
	var awards := BattleAwards.select(report)
	assert_eq(awards.size(), 2, "3 只参战者里只有治疗数据够第二条，不凑第三条")
	assert_eq(str(awards[0]["id"]), "top_damage")
	assert_eq(int(awards[0]["uid"]), 1)
	assert_eq(str(awards[0]["line"]), "造成 4 伤害")
	assert_eq(str(awards[1]["id"]), "healer")
	assert_eq(int(awards[1]["uid"]), 3)
	assert_eq(str(awards[1]["line"]), "回血 2 护盾 0")
	## 快照冻结：回商店卖棋 / 新买棋子 / 2 合 1 都不改变已出的快照。
	var frozen := run.last_battle_report
	assert_true(run.return_to_shop(), "结算后能回商店")
	assert_true(run.sell_field(0), "卖掉刚参战的水獭")
	assert_true(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1}))
	assert_true(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1}))
	assert_eq(run.last_battle_report, frozen, "卖棋/补棋后上一场快照原样保留")


func test_skips_misses_shield_and_died_beat_stats() -> void:
	## 麻雀 vs 负鼠：负鼠装死跳 1 拍、被打空 1 次、第 6 拍阵亡；麻雀拿 1 杀。
	var catalog := _catalog()
	var battle := Battle.new(catalog)
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "sparrow_chorus")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop")
	assert_eq(battle.run_until_end(40), &"player")
	var sparrow := battle.combatant_stats(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var possum := battle.combatant_stats(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(int(sparrow["damage_dealt"]), 5)
	assert_eq(int(sparrow["actions"]), 3)
	assert_eq(int(sparrow["skills_cast"]), 3)
	assert_eq(int(sparrow["kills"]), 1)
	assert_eq(int(possum["misses"]), 1, "打偏次数与 miss 事件一致")
	assert_eq(int(possum["skips"]), 1, "装死跳过与 skip 事件一致")
	assert_eq(int(possum["died_beat"]), 6, "首次阵亡拍")
	assert_eq(int(possum["damage_taken"]), 5)
	## 护盾：+2 护盾后吃 3 伤害 → 吸收 2、实际掉 1；攻击方伤害统计按 3 算。
	var shield_battle := Battle.new(catalog)
	shield_battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	shield_battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	shield_battle.start()
	var defender := shield_battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var attacker := shield_battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	defender._add_shield(2)
	shield_battle._apply_damage(attacker, defender, 3)
	var d_stats := shield_battle.combatant_stats(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(int(d_stats["shielded"]), 2, "护盾获得量记账")
	assert_eq(int(d_stats["shield_absorbed"]), 2)
	assert_eq(int(d_stats["damage_taken"]), 3, "承受 = 护盾吸收 2 + 实际掉血 1")
	var a_stats := shield_battle.combatant_stats(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(int(a_stats["damage_dealt"]), 3, "打出的伤害含被护盾吸收部分")


func test_award_selection_tie_break_unique_and_thresholds() -> void:
	## 平局：输出王按 uid 小；同一棋子不能拿第二个称号。
	var report := {
		"combatants":
		[
			_fighter(2, 10, 20, 0, 0, 0, 0),
			_fighter(1, 10, 5, 0, 0, 0, 1),
			_fighter(3, 4, 12, 0, 0, 0, 2),
			_fighter(4, 1, 3, 5, 0, 0, 3),
		]
	}
	var awards := BattleAwards.select(report)
	assert_eq(awards.size(), 3, "最多 3 条")
	assert_eq(str(awards[0]["id"]), "top_damage")
	assert_eq(int(awards[0]["uid"]), 1, "伤害同为 10，取 uid 小者")
	assert_eq(str(awards[0]["title"]), "输出王")
	assert_eq(str(awards[0]["line"]), "造成 10 伤害")
	assert_eq(str(awards[1]["id"]), "iron_wall")
	assert_eq(int(awards[1]["uid"]), 2, "铁壁：承受 20 最高")
	assert_eq(str(awards[1]["title"]), "铁壁")
	assert_eq(str(awards[1]["line"]), "承受 20 伤害")
	assert_eq(str(awards[2]["id"]), "healer")
	assert_eq(int(awards[2]["uid"]), 4, "奶妈：回血 5 最高")
	assert_eq(str(awards[2]["line"]), "回血 5 护盾 0")
	var uids: Array = []
	for award in awards:
		uids.append(int(award["uid"]))
		for key in ["id", "title", "uid", "unit_id", "name", "star", "slot", "value", "line"]:
			assert_true(award.has(key), "称号缺少字段 %s" % key)
	assert_eq(uids.size(), 3)
	assert_ne(uids[0], uids[1])
	assert_ne(uids[1], uids[2])
	assert_ne(uids[0], uids[2])
	## uid 相同（都 0）时按 slot 小者。
	var slot_tie := BattleAwards.select(
		{"combatants": [_fighter(0, 7, 0, 0, 0, 0, 3), _fighter(0, 7, 0, 0, 0, 0, 1)]}
	)
	assert_eq(slot_tie.size(), 1)
	assert_eq(int(slot_tie[0]["slot"]), 1, "同值同 uid 取 slot 小者")
	## 无数据 / 全员 0 伤害不显示；单一持数据者只拿输出王；摸鱼大师门槛 skips >= 1。
	assert_eq(BattleAwards.select({}), [], "空快照不出称号")
	assert_eq(
		BattleAwards.select({"combatants": [_fighter(1, 0, 8, 5, 3)]}), [], "全员 0 伤害（如开局即败）整块不显示"
	)
	var single := BattleAwards.select({"combatants": [_fighter(1, 5, 9, 4, 2)]})
	assert_eq(single.size(), 1, "同一棋子只能拿一个称号，不强行凑")
	assert_eq(str(single[0]["id"]), "top_damage")
	var slacker := (
		BattleAwards
		. select(
			{
				"combatants":
				[
					_fighter(1, 8, 0, 0, 0, 0, 0),
					_fighter(2, 2, 0, 0, 3, 0, 1),
					_fighter(3, 1, 0, 0, 0, 0, 2),
				]
			}
		)
	)
	assert_eq(slacker.size(), 2, "摸鱼大师达标（skips=3），其他门槛不足不凑第三条")
	assert_eq(str(slacker[1]["id"]), "slacker")
	assert_eq(str(slacker[1]["title"]), "摸鱼大师")
	assert_eq(str(slacker[1]["line"]), "歇了 3 拍")
