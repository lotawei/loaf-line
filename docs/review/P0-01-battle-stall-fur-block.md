# P0-01 战斗可永久卡死：毛球全免伤 + 受击补毛球 + 治疗无冷却

- **优先级**：P0（阻断，试玩即事故）
- **位置**：`sim/habit_runtime.gd:121 on_hit_resolved`、`:438 _drop_fur`、`:455 _try_fur_block`；`sim/battle.gd:453 _on_ally_hurt`；`data/skills/share_treat.json`
- **状态**：**已修（2026-12-08）** —— 毛团挡伤封顶改读 `data/habits/fluffy.json` 的 `blocks: 1`（原来硬编码 2）；伤害被完全挡下时不再补新毛（`on_hit_resolved(..., allow_fur_drop=false)`）；同一次命中只结算一次挡伤。**残留**：`share_treat.json` 仍无冷却字段，但配合毛团封顶后已不再造成死锁（40 局 0 卡死）。

## 现象

seed 4 第 3 回合，跑到 600 拍仍未结束，双方血几乎满：

```
round 3: 卡死！beat=600 未结束
P slot0 snore_cotton hp=4/5   E slot0 otter_towel hp=4/5
P slot1 otter_towel  hp=5/5   E slot1 snore_cotton hp=5/5
P slot2 corgi_wiggle hp=4/4   E slot2 corgi_wiggle hp=4/4
P slot3 hamster_cheek hp=3/3  E slot4 hamster_cheek hp=3/3
```

卡死状态下最近 100 拍的事件直方图：

```
tick=100  basic_attack=77  hit=61  fur_block=55  fur_drop=72  heal=61
```

即：77 次普攻里 55 次被毛球 **全额** 挡下，剩下 6 次真实掉血被 6 次治疗抹平。

## 根因（三处叠加，缺一不成立）

1. **毛球全免伤，不看伤害量** —— `_try_fur_block()` 命中即 `return 0`，2 点伤害和 20 点伤害效果相同，只消耗 1 颗毛球。
2. **被挡也算「受击」，反手补一颗毛球** —— `on_hit_resolved()` 不管 `_amount` 是否为 0 都 `_drop_fur()`。于是「挡一次 → 补一颗」形成闭环，毛球供给无限。
3. **治疗无冷却** —— `share_treat.json` 的 trigger 是 `on_battle_start_or_ally_hurt`，`battle.gd:453 _on_ally_hurt()` 在**每次任何队友受伤**时都触发，奶 1 点、无 CD、无回合上限。

两侧各 2 只毛茸茸（呼噜棉棉 + 柯基摇摇）＝ 双方永久金身；再各带一只仓鼠腮帮 = 伤害永远填不回来。

## 为什么测试没发现

`test_habit_synergies.gd` / 组合关用例走的是「单点断言 + 跑 N 拍」，没有「打不死要判负」的验收口径；且这需要两侧同时凑齐毛茸茸 ×2 + 仓鼠，随机对局才撞得上。

## 建议

- `_try_fur_block()` 改成**吸收 N 点**（复用 `blocks` 字段语义）而不是整次归零；
- `_drop_fur()` 只在 `amount > 0` 时补充，或毛球总数上限 2~3、每回合衰减；
- `share_treat` 加 CD（每只仓鼠每 N 拍 1 次）或改成「战斗开始 + 队友阵亡」触发，去掉「每次受伤」；
- 顺手补一条回归用例：两侧 2 毛茸茸 + 1 仓鼠，`run_until_end(200)` 必须返回结果。

## 验收标准

用 `evidence/difficulty_probe.gd` 跑 20 种子：**卡死局 = 0**；且人工构造「双毛茸茸 + 仓鼠」对局在 150 拍内必然分出胜负。
