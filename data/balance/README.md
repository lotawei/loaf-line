# 数值表（给策划看的大白话版）

这一层只管两件事：**一局的经济数字**和**全局乘区**。以前它们写死在代码里
（`sim/run_economy.gd`、`sim/run_loop.gd`），改一次要动代码；现在改 json 就行，
代码只负责读表和算公式。

- `data/balance/economy.json`：发多少金、利息、刷新价、卖价下限、几条命、几格货架/备战席、稀有度价格（关长度 = `data/stages/runs/<id>.json` 的 `rounds.length`，不在 economy.json）。
- `data/balance/tuning.json`：星级倍率、稀有度倍率、全局缩放。
- 代码入口：`sim/balance.gd`。**唯一的公式入口是 `Balance.final_stat()`**，别处不许再算一套倍率。

> 改表 = 改玩法。改完必须跑下面的探针，把胜率曲线和验收带对一遍再提 PR。
> 不接受「我觉得差不多」；探针结果是唯一证据。

## 一、economy.json：一局的每一分钱

| 字段 | 当前值 | 什么意思 |
| --- | --- | --- |
| `starting_gold` | 10 | 开局给多少金 |
| `gold_per_round` | 6 | 每回合固定发金（不含利息和胜利奖励）。6 金 ≈ 一回合 5~6 个动作；发到 12 就能一回合买光货架，没有取舍，所以别往上加 |
| `gold_per_win` | 2 | 每赢一场额外奖励（滚雪球，但不够躺着赢） |
| `interest_per_stack` | 5 | 每存 5 金算 1 金利息 |
| `interest_cap` | 5 | 利息封顶 5 金（存 25 金以上不再多拿） |
| `reroll_cost` | 1 | 刷新货架一次的钱 |
| `sell_refund_floor` | 1 | 卖东西最少回多少钱（卖价公式的下限，防止卖掉等于白扔） |
| `starting_hearts` | 6 | 开局几条命，输一场掉 1（关卡可用 `economy.overrides.starting_hearts` 覆盖） |
| `shop_slot_count` | 5 | 货架几格 |

> 关长度 / 通关所需胜场 = 关卡 `rounds.length`（`stage_1` 为 8 回合），不再有全局 `wins_to_clear`。
| `bench_slot_count` | 8 | 备战席几格。攒 3★ 要同时放 2 个 2★ + 第三只，6 格必爆，所以别往下调 |
| `rarity_price.common` | 1 | 常见棋子的价格 |
| `rarity_price.uncommon` | 2 | 少见棋子的价格 |
| `rarity_price.rare` | 3 | 稀有棋子的价格 |

卖价规则（不在表里，是公式）：1★ 回收 1 份本体价、2★ 回 2 份、3★ 回 4 份，
且不低于 `sell_refund_floor`。卖价必须低于「重新攒一张」的成本，否则就是零成本试错。

### 货架抽卡权重（在关卡 `data/stages/runs/<id>.json` 的 `rounds[].shop_weights`，不是 economy.json）

商店池 24 只（旧 6 + 处世哲学三批 18 只，`data/roster/pool_24.json`）的稀有度定价走上面的 `rarity_price`（1/2/3 金）；
**抽到哪个稀有度**的权重逐回合写在关卡 `rounds[].shop_weights`：每回合 `[common, uncommon, rare]`，
不再有「超出取最后一档」的 clamp（R7/R8 也显式写值）。`stage_1` 当前：

| 回合 | common | uncommon | rare |
| --- | --- | --- | --- |
| 1 | 88 | 10 | 2 |
| 2 | 84 | 13 | 3 |
| 3 | 78 | 17 | 5 |
| 4 | 70 | 22 | 8 |
| 5 | 62 | 26 | 12 |
| 6 | 54 | 31 | 15 |
| 7 | 54 | 31 | 15 |
| 8 | 54 | 31 | 15 |

早期常见为主（便宜、好凑 2★），后期少见/稀有逐档爬升。池内同名封顶 2 张
（`SHOP_MAX_COPIES`），所以 5 格全压一档时会溢出到别档。**改权重会改变抽卡序列（RNG 消耗变了），
必须整表重跑探针**，不要只微调一格就宣称零漂移。

## 二、tuning.json：乘区怎么叠

乘区顺序（**顺序改了就是改玩法，必须重跑探针**）：

```
最终数值 = 基底 × 星级倍率 × 稀有度倍率 × 全局倍率 × 事件/饰品倍率
           (data/units)  (tuning)     (tuning)      (tuning)     (预留参数 extra_mult)
```

| 字段 | 当前值 | 什么意思 |
| --- | --- | --- |
| `star_multiplier.1` | 1.0 | 1★ 不吃乘区，作为基准 |
| `star_multiplier.2` | 1.9 | 2★ = 1.9×（3 张换 1 只） |
| `star_multiplier.3` | 4.2 | 3★ = 4.2×（9 张换 1 只）。合成后腾出的格子还能再放两只，所以攒大件才有意义 |
| `rarity_multiplier.*` | 全 1.0 | 稀有度乘区，**现在全 1.0 = 不生效**，属于预留位；动它就等于所有棋子一起变强/变弱 |
| `global_multiplier` | 1.0 | 一键整体放大/缩小所有数值，**现在 1.0 = 不生效**；只在做「难度档」时才动 |

血量/攻击的取整在代码里固定为 `maxi(1, int(round(最终数值)))`，表里改不了取整方式。

## 三、验收带（跑探针看这两列）

**探针命令（一条，40 局 × 8 回合，固定 seed 1~40）：**

```
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s scripts/balance_probe.gd
```

`--stage=<id>` 选关卡（默认 `stage_1`）、`--leader=<id>` 选带队人（默认无）。基线 CSV 入库
`tests/fixtures/balance/stage_1_seed1_40.csv` 与 `_summary.csv`，`tests/unit/test_balance_baseline.gd`
逐字节比对；改关卡任意数字会让测试红。

只跑前 5 局、结果另存：

```
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s scripts/balance_probe.gd -- --limit=5 --out=/tmp/probe.csv
```

输出两样东西：stdout 两张 CSV 表（`## per-run` 每局明细、`## summary` 回合汇总），
以及落盘 `<out>`（默认 `/Users/work/loaf-line-artifacts/balance/probe.csv`）与
`probe_summary.csv`。

`## summary` 的两列怎么读：

- `win_rate`：该回合的胜率（0~1）。**低于下限 = 这一回合劝退**，**高于上限 = 没有挑战**。
- `avg_power_ratio`：我方战力 / 敌方战力 的平均值（我方战力 = (攻×2 + 血) × 星级 × 稀有度）。
  1.0 左右 = 势均力敌；远高于 1 却输 = 说明光看数值不准，得看技能。

**当前基线（40 局 × 8 回合，seed 1~40）：**

> 2026-12 更新：商店池 12 → 24 只（旧 6 + 处世哲学三批 18 只）后的基线，验收带未动。
> 旧 6 只池的基线是 1.000 / 1.000 / 0.675 / 0.750 / 0.350 / 0.275 / 0.350 / 0.450。
> 24 池下新棋既有「出手即放技能」的辅助/控制，也有成长/复仇/自保型；敌阵 R4~R8 按 24 池重排（18 只新棋都出现）。

| 回合 | 胜率 | 战力比 | 验收带（胜率） |
| --- | --- | --- | --- |
| 1 | 1.000 | 2.913 | 0.95 ~ 1.00（教学局，必须赢） |
| 2 | 1.000 | 2.018 | 0.90 ~ 1.00 |
| 3 | 0.525 | 1.002 | 0.55 ~ 0.85 |
| 4 | 0.600 | 0.748 | 0.60 ~ 0.90 |
| 5 | 0.625 | 0.836 | 0.25 ~ 0.55（第一个坎） |
| 6 | 0.525 | 1.104 | 0.15 ~ 0.45（最紧的一段） |
| 7 | 0.575 | 0.929 | 0.20 ~ 0.50 |
| 8 | 0.525 | 0.853 | 0.25 ~ 0.55 |

> M2 扩池目标带另看 R3~R8 ≈ 0.40~0.60；seed 41~80 复跑：1.000 / 1.000 / 0.450 / 0.600 / 0.425 / 0.500 / 0.550 / 0.450。

判读规则：

1. 任一回合掉出验收带 → 要么改回去，要么先跟策划确认「这一回合就是要更难/更易」，再**主动**改这张表和验收带，别偷偷把带子挪宽。
2. 想看零漂移：表里的值和代码里的兜底常量同值时，探针结果必须**逐字节相同**（同一 seed、同一策略）。拿改动前后两次的 `probe.csv` 直接 `diff`，一个字都不该差。
3. 第 7、8 回合胜率不是单调下降是正常的：每回合的存活玩家不同（前面输的已经换 seed 重开），样本会变。

## 四、改了数字之后怎么验

1. 改 `data/balance/*.json`。
2. 跑上面那条探针命令，看 `## summary` 是否还在验收带里。
3. 跑全量测试：`./scripts/run_tests.sh`（`tests/unit/test_balance_tables.gd` 会拦「表与常量不一致」「字段缺失」「乘区顺序被改」）。
4. 跑 lint：`./scripts/lint.sh`。
5. PR 说明里贴改动前后的 `## summary` 两张表，并写清是「有意的数值改动」还是「零漂移」。

## 五、什么算 bug（会和不会自己兜底）

- **缺字段 / 缺文件**：代码不会崩，会退回代码里的兜底常量（`sim/run_economy.gd` 的 `STARTING_GOLD` 等、
  `sim/balance.gd` 的 `FALLBACK_STAR_MULT`），并 `push_warning` 提示补表。
  **警告不是可以无视的**：线上出现警告就等于「策划改的表没生效」，按 bug 处理。
- **星级别写错**（比如 `"star_multiplier"` 少一级）：缺的那一级走兜底 + 警告，不会变成 0 倍。
- **改了表但没跑探针**：视为未完成，PR 不接受。
