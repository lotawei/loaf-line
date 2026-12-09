# P0-04 难度曲线：20 种子 0 通关，「本趟通关」爽点摸不到

- **优先级**：P0（demo 的核心爽点不可达）
- **位置**：`sim/run_loop.gd:32-90 _ENEMY_PLANS`、`:682 _star_multiplier`、`sim/run_economy.gd`
- **状态**：**已修（2026-12-08）** —— 40 局逐回合胜率 100/100/75/85/63/50/65/50（R1→R8），通关可达；主要来自「一次命中只结算一次挡伤」+ 敌阵曲线重排 + 星级倍率 1.9×/4.2×。

## 实测（`evidence/difficulty_probe.gd`）

策略：贪心买光货架 + 按 `data/units` 的 `preferred_row` 自动摆位（模拟不看攻略的普通玩家），跳商店事件。

```
20 局：平均胜场 4.50 / 8   通关 0   失败 17   卡死 3
各回合落败次数：R5=11, R6=12, R7=12, R8=17
```

单局样本（前 6 行）：

```
seed  1  wins=7 hearts=0 phase=RUN_OVER lost=[8,9,10,11]
seed  2  wins=5 hearts=0 phase=RUN_OVER lost=[6,7,8,9]
seed  5  wins=4 hearts=0 phase=RUN_OVER lost=[5,6,7,8]
seed  8  wins=5 hearts=0 phase=RUN_OVER lost=[5,6,8,9]
seed  9  wins=6 hearts=0 phase=RUN_OVER lost=[5,8,9,10]
seed 12  wins=7 hearts=0 phase=RUN_OVER lost=[8,9,10,11]
```

注：`lost` 里的 9/10/11 是超出 8 回合的循环计数，因为败局后 `return_to_shop()` 仍在推进回合（见下「附带问题」）。

## 分析

- 敌阵第 4 回合就上 2★，第 6/7/8 回合直接 **5 只 2★**（`_ENEMY_PLANS` 6/7/8），玩家每回合只多 10 金 + 利息。
- 玩家侧升星靠三合一，需要拿 3 张同名牌；货架是 6 只里纯随机 5 格，且可刷新 1 金——实际升星速度追不上敌阵的线性拉满。
- 结果是「第 5 回合开始每局都死在同一段」，玩家第一印象是「这游戏打不过」，不是「这游戏有意思」。

## 附带问题

`return_to_shop()` 的守卫 `if _wins >= WINS_TO_CLEAR or _hearts <= 0: return false`（`run_loop.gd:452`）在 `SETTLE` 阶段恒假，属死判断，可直接删；也让探针的回合计数虚高。

## 建议

- 目标：普通玩家 **40~60% 通关**（demo 要让人看到结局页）。
- 把 `_ENEMY_PLANS` 挪进 `data/stages/`（见 P2-06），配一个 `enemy_scale.json`（每回合星级/数量曲线），调参不碰代码。
- 待调方向（按性价比）：R4 之后逐步上 2★ 而不是一步到位；玩家利息上限 +5 提到 +8，或每回合基础金 10→12；或把「商店事件接受 = 1 金换增益」的门槛降低，让接受事件成为正收益。
- 用探针做回归：每次调数值跑 20 种子，看通关率是否落在目标区间。

## 验收标准

同一探针、同一策略：通关率 40~60%，落败集中在 R6 以后，卡死 0。
