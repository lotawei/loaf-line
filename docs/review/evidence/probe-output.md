# 原始输出留档（2026-12-06）

环境：macOS 27.0.1 / Apple Silicon，`/Applications/Godot.app/Contents/MacOS/Godot` → `4.7.2.stable.official.ed1daf0bf`
项目：`/Users/work/game/loaf-line`，HEAD `610bbef`

---

## 1. GUT 全量测试

```
$ /Applications/Godot.app/Contents/MacOS/Godot --headless --path . \
    -s addons/gut/gut_cmdln.gd -gexit

Scripts              20
Tests               117
Passing Tests       117
Asserts            1193
Time              1.14s

---- All tests passed! ----

WARNING: 833 ObjectDB instances were leaked at exit
ERROR:   8 resources still in use at exit
```

结论：测试全绿；退出泄漏见 ENG-02（判断为测试卫生，非运行时泄漏）。

---

## 2. 难度探针（`evidence/difficulty_probe.gd`，20 种子）

```
seed  1  wins=7 hearts=0 phase=RUN_OVER lost_rounds=[8, 9, 10, 11]
seed  2  wins=5 hearts=0 phase=RUN_OVER lost_rounds=[6, 7, 8, 9]
seed  3  wins=7 hearts=0 phase=RUN_OVER lost_rounds=[8, 9, 10, 11]
seed  4  wins=2 hearts=5 phase=RUNNING lost_rounds=[]
seed  5  wins=4 hearts=0 phase=RUN_OVER lost_rounds=[5, 6, 7, 8]
seed  6  wins=4 hearts=0 phase=RUN_OVER lost_rounds=[5, 6, 7, 8]
seed  7  wins=4 hearts=0 phase=RUN_OVER lost_rounds=[5, 6, 7, 8]
seed  8  wins=5 hearts=0 phase=RUN_OVER lost_rounds=[5, 6, 8, 9]
seed  9  wins=6 hearts=0 phase=RUN_OVER lost_rounds=[5, 8, 9, 10]
seed 10  wins=5 hearts=0 phase=RUN_OVER lost_rounds=[6, 7, 8, 9]
seed 11  wins=4 hearts=0 phase=RUN_OVER lost_rounds=[5, 6, 7, 8]
seed 12  wins=7 hearts=0 phase=RUN_OVER lost_rounds=[8, 9, 10, 11]
seed 13  wins=4 hearts=0 phase=RUN_OVER lost_rounds=[5, 6, 7, 8]
seed 14  wins=4 hearts=0 phase=RUN_OVER lost_rounds=[5, 6, 7, 8]
seed 15  wins=2 hearts=5 phase=RUNNING lost_rounds=[]
seed 16  wins=4 hearts=0 phase=RUN_OVER lost_rounds=[5, 6, 7, 8]
seed 17  wins=4 hearts=0 phase=RUN_OVER lost_rounds=[5, 6, 7, 8]
seed 18  wins=2 hearts=5 phase=RUNNING lost_rounds=[]
seed 19  wins=4 hearts=0 phase=RUN_OVER lost_rounds=[5, 6, 7, 8]
seed 20  wins=6 hearts=0 phase=RUN_OVER lost_rounds=[7, 8, 9, 10]
--- 20 局：平均胜场 4.50 · 通关 0 · 失败 17
--- 各回合落败次数：{ 8: 17, 9: 8, 10: 5, 11: 3, 6: 12, 7: 12, 5: 11 }
```

说明：
- 当时用的探针版本把「卡死」记成了 `phase=RUNNING`（seed 4 / 15 / 18，共 3 局）；当前 `evidence/difficulty_probe.gd` 已改为输出 `STALLED` 并单独计数。
- `lost_rounds` 里 >8 的回合号来自败局后 `return_to_shop()` 继续推进回合（见 P0-04「附带问题」），不影响「第 5~8 回合是断崖」的结论。

**复核（交付前重跑了一次 `evidence/difficulty_probe.gd`）**：

```
--- 20 局：平均胜场 4.50 · 通关 0 · 失败 17 · 卡死 3
--- 各回合落败次数：{ 8: 17, 9: 8, 10: 5, 11: 3, 6: 12, 7: 12, 5: 11 }
```

数字与首轮一致，`卡死` 已正确单列（不再混入 `RUNNING`）。

---

## 3. 卡死复现（`evidence/stall_hist_probe.gd`，seed 4 第 3 回合）

```
round 1: 10 拍结束, 胜=player, 心=5, 胜场=1
round 2: 13 拍结束, 胜=player, 心=5, 胜场=2
round 3: 卡死！beat=600 未结束
我方场上: ["0:snore_cotton★1", "1:otter_towel★1", "2:corgi_wiggle★1", "3:hamster_cheek★1", "4:possum_flop★1"]
P slot0 snore_cotton   hp=4/5  P slot1 otter_towel hp=5/5 drowsy:1  P slot2 corgi_wiggle hp=4/4
P slot3 hamster_cheek  hp=3/3  P slot4 possum_flop hp=4/4
E slot0 otter_towel    hp=4/5  E slot1 snore_cotton hp=5/5  E slot2 corgi_wiggle hp=4/4
E slot4 hamster_cheek  hp=3/3
```

卡死状态下最近 100 拍事件直方图：

```
{ "tick": 100, "skip": 23, "basic_attack": 77, "skill": 61, "hit": 61,
  "fur_drop": 72, "habit": 127, "heal": 61, "fur_block": 55, "status_applied": 22 }
```

最近 12 条（尾部循环形态）：

```
{ "type": "basic_attack", "side": 0, "slot": 0, "target_side": 1, "target_slot": 0, "damage": 2, ... }
{ "type": "fur_block", "side": 1, "slot": 0, "from_slot": 2, "amount": 2 }
{ "type": "habit", "effect": "drop_fur_on_hit", "blocked": true, "side": 1, "slot": 0 }
{ "type": "skill", "side": 0, "slot": 0, "skill_id": "yawn", ... }
{ "type": "skip", "side": 1, "slot": 0, "reason": "drowsy" }
```

判读：77 次普攻 → 55 次被 `fur_block` 全额归零（含 2 点伤害的 100% 吸收）；剩余命中被 `heal`（`share_treat`，无冷却）按 1:1 抹平 → hp 永不下降 → `is_finished()` 永假。

---

## 4. 补充：单独 2v2 毛茸茸不会卡死

为排除「毛茸茸本身必然死锁」的误判，单独构造 2 只毛茸茸 vs 2 只毛茸茸：

```
fluffy tier P=2 E=2
300 拍后 finished=true winner=player
事件：fur_block=17, hit=9 (其中 0 伤 0), 总事件=174
```

结论：**需要「毛球 + 无冷却治疗」叠加才死锁**（P0-01 的三因缺一不可），这也解释了为什么单独测系伤的用例一直是绿的。
