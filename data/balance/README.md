# 数值表（给策划看的大白话版）

这一层只管两件事：**一局的经济数字**和**全局乘区**。以前它们写死在代码里
（`sim/run_economy.gd`、`sim/run_loop.gd`），改一次要动代码；现在改 json 就行，
代码只负责读表和算公式。

- `data/balance/economy.json`：发多少金、利息、刷新价、卖价下限与倍率、升星要几张（`merge_copies`）、几条命、几格货架/备战席、稀有度价格（关长度 = `data/stages/runs/<id>.json` 的 `rounds.length`，不在 economy.json）。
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
| `sell_refund_multiplier` | `{1: 1, 2: 1, 3: 2}` | 卖出回几份本体价（按星级）。2 合 1 成本 1 / 2 / 4 张 → 回收 1 / 1 / 2 份，永远低于重攒成本 |
| `merge_copies` | 2 | **2 合 1**：几张同名同星合成下一星（1★×2→2★，2★×2→3★，3★ 共 4 张）。代码只读这里，`_merge_once` 不写死张数 |
| `starting_hearts` | 6 | 全局默认几条命，输一场掉 1；关卡可用 `economy.overrides.starting_hearts` 覆盖（`stage_1` = **5 心**） |
| `shop_slot_count` | 5 | 货架几格 |

| `bench_slot_count` | 8 | 备战席几格。2 合 1 下攒 3★ 要同时放 2 个 2★，格子太少会卡住合成，所以别往下调 |
| `rarity_price.common` | 1 | 常见棋子的价格 |
| `rarity_price.uncommon` | 2 | 少见棋子的价格 |
| `rarity_price.rare` | 3 | 稀有棋子的价格 |

> 关长度 / 通关所需胜场 = 关卡 `rounds.length`（`stage_1` 为 **6 回合 / 6 胜**），不再有全局 `wins_to_clear`。

卖价规则：`sell_refund(base, star) = max(sell_refund_floor, base × sell_refund_multiplier[star])`。
2 合 1 下合成成本 = `merge_copies^(star-1)` 张 1★（1 / 2 / 4），当前回收 **1★ 1 份、2★ 1 份、3★ 2 份**：
1★ 原价回收（没合就不亏），**2★/3★ 的卖价都严格低于重攒成本**（2★ 卖 1 张 < 成本 2 张；3★ 卖 2 张 < 成本 4 张），
不会出现「卖 3★ 零成本试错」。`tests/unit/test_lean_run_loop.gd` 对三档稀有度 × 三档星级逐项断言卖 < 成本。
> 旧的 3 合 1 卖价（2★ 2 份 / 3★ 4 份）在 2 合 1 下等于零成本试错，已随 `merge_copies=2` 一并重定。

### 货架抽卡权重（在关卡 `data/stages/runs/<id>.json` 的 `rounds[].shop_weights`，不是 economy.json）

商店池 24 只（旧 6 + 处世哲学三批 18 只，`data/roster/pool_24.json`）的稀有度定价走上面的 `rarity_price`（1/2/3 金）；
**抽到哪个稀有度**的权重逐回合写在关卡 `rounds[].shop_weights`：每回合 `[common, uncommon, rare]`，
`stage_1` 当前 6 档（6 回合 / 6 胜；败场推进超过第 6 回合时 `StageTables` 夹到第 6 档，敌阵/权重复用最终档）：

| 回合 | common | uncommon | rare |
| --- | --- | --- | --- |
| 1 | 88 | 10 | 2 |
| 2 | 80 | 16 | 4 |
| 3 | 72 | 21 | 7 |
| 4 | 66 | 25 | 9 |
| 5 | 60 | 28 | 12 |
| 6 | 54 | 31 | 15 |

早期常见为主（便宜、好凑 2★），后期少见/稀有逐档爬升，终点仍是 54/31/15。池内同名封顶 2 张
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
| `star_multiplier.2` | 1.9 | 2★ = 1.9×（2 合 1：2 张换 1 只） |
| `star_multiplier.3` | 4.2 | 3★ = 4.2×（2 合 1：4 张换 1 只）。合成后腾出的格子还能再放三只 1★（4.2 + 3×1.0 = 7.2×），攒大件仍划算 |
| `rarity_multiplier.*` | 全 1.0 | 稀有度乘区，**现在全 1.0 = 不生效**，属于预留位；动它就等于所有棋子一起变强/变弱 |
| `global_multiplier` | 1.0 | 一键整体放大/缩小所有数值，**现在 1.0 = 不生效**；只在做「难度档」时才动 |

血量/攻击的取整在代码里固定为 `maxi(1, int(round(最终数值)))`，表里改不了取整方式。

## 三、验收带（跑探针看这两列）

**探针命令（一条，40 局 × 关卡回合数（stage_1 = 6 回合），固定 seed 1~40；`--rounds=` 可显式覆盖）：**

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

**当前基线（40 局 × 6 回合 / 6 胜 / 5 心，seed 1~40）：**

> 2026-12 更新：**6 回合 / 6 胜 + 2 合 1** 重基线（旧 8 回合 / 3 合 1 基线：1.000 / 1.000 / 0.525 / 0.600 / 0.625 / 0.525 / 0.575 / 0.525）。
> 2 合 1 让玩家更早成 2★/3★、金滚动更快，敌阵整体上调：R2 起 5 只（R2 前左 2★ 呼噜）、R3 三只 2★、R4 鲸鱼 2★、R5 三只 2★、R6 四只 2★；
> R1 仍只用旧 6 只（possum + hamster），R2~R3 只用旧 6 + 首批 6 只，R4~R6 混入二/三批（24 只池内棋子都在 6 回合敌阵出现）。
> `stage_1` 覆盖 `starting_hearts: 5`（全局默认 6 心；6 胜下 6 心可输 5 场偏松，5 心 = 最多输 4 场）。

### 3★ 达成率（M2.2 硬指标：≥30%，2026-12 实测）

探针：`scripts/star_rate_probe.gd`（每局完整打到通关 / 心耗尽；事件与买棋策略同 `balance_probe_runner`，
只是不按关卡回合数截断，并额外扫描场上 + 备战席的星级；参数与输出见 `scripts/README.md`）。

口径：`star3_rate` = 一局中**出现过至少一只 3★ 棋子**（合出来后同时在场上或备战席）的局占比；
`avg_star3` / `avg_star2` = 单局峰值同时持有的 3★ / 2★ 棋子数（2★ 不含已合上去的 3★）。
同 seed 可复现；`tests/unit/test_star_rate_probe.gd` 锁 40 局基线 0.900 与 ≥30% 验收线。

基线（stage_1 · 24 池 · 2 合 1 · 6 回合 / 6 胜 / 5 心；每行 seed 1~40 + 41~80 共 80 局）；
`park_ranger` 三行为 2026-12-21 阶段 2/3 改 `battle_start_shield`（back_support → back_all 各 +1）后复测，其余行仍为 2026-12 初值：

| 事件策略 | 带队人 | 3★ 出现率 | 人均 3★ | 人均 2★ | 通关率 |
| --- | --- | --- | --- | --- | --- |
| skip | 无 | 0.887 | 1.688 | 7.912 | 0.775 |
| skip | bath_lifeguard | 0.900 | 1.613 | 7.850 | 0.787 |
| skip | park_ranger | 0.875 | 1.762 | 7.625 | 0.787 |
| skip | warm_pad_keeper | 0.562 | 0.662 | 5.888 | 0.713 |
| accept | 无 | 0.838 | 1.587 | 7.800 | 0.688 |
| accept | bath_lifeguard | 0.863 | 1.562 | 7.987 | 0.775 |
| accept | park_ranger | 0.787 | 1.700 | 7.938 | 0.613 |
| accept | warm_pad_keeper | 0.338 | 0.388 | 4.575 | 0.537 |
| random | 无 | 0.912 | 1.650 | 7.862 | 0.713 |
| random | bath_lifeguard | 0.887 | 1.575 | 7.875 | 0.762 |
| random | park_ranger | 0.887 | 1.725 | 8.025 | 0.738 |
| random | warm_pad_keeper | 0.487 | 0.575 | 4.912 | 0.637 |

- 4 档合计（320 局）：skip 3★ 出现率 **0.797**（255/320，人均 3★ 1.428 / 2★ 7.263）；
  accept 0.713（1.322 / 7.056）；random 0.797（1.391 / 7.138）。
- 只看关卡 6 回合窗口内（首次 3★ 回合 ≤6）：skip 320 局 = 0.519（166/320），同样在 30% 以上。
- 首次出现 3★ 的回合分布（skip 320 局）：R2 8 / R3 33 / R4 39 / R5 37 / R6 49 / R7 52 / R8 23 / R9 10 / R10 4 / 未出现 65；
  2★ 最早 R1（183/320 局），其余 R2（121）/ R3（16），每局都出 2★。
- 3★ 出现率对「带队人」敏感：`warm_pad_keeper` 每回合保底塞零食/小饰品，探针会把这些买下占备战席，
  所以 3★ 率明显低于其它三档（skip 0.562 / accept 0.338），仍全部 ≥30%。
- 为什么比旧的「约 5%」高很多：2 合 1（4 张 = 3★）+ 货架单格同名封顶 2 张让凑对极快；且探针打到胜/败为止
  （败场多的局会打 7~10 回合，发金继续累积）。**当前数值已满足 M2.2 ≥30%，未调任何经济/权重数字**；
  `balance_probe` 的 skip/accept/random 基线 CSV 与 goldens 均不变。
- 重抽杠杆（未启用）：`--reroll-policy=spend`（买完把余金全花在刷新上）40 局 3★ 出现率 0.875、
  人均重抽 14.8 次 / 14.8 金；即不重抽也已达标，重抽只会把 3★ 推得更高。

| 回合 | 胜率 | 战力比 | 验收带（胜率） |
| --- | --- | --- | --- |
| 1 | 1.000 | 2.879 | 0.95 ~ 1.00（教学局，必须赢） |
| 2 | 0.575 | 1.169 | 0.45 ~ 0.70 |
| 3 | 0.600 | 1.004 | 0.40 ~ 0.62（2 合 1 后的第一道坎） |
| 4 | 0.525 | 1.074 | 0.38 ~ 0.62 |
| 5 | 0.375 | 0.946 | 0.35 ~ 0.60 |
| 6 | 0.600 | 0.965 | 0.40 ~ 0.62 |

> 12 件饰品补齐（M2.5 新增 `park_bench` / `morning_fan` 两件进普通货架池）会改变货架饰品抽取下标与局内购买，
> 已按 skip / accept / random 三策略重跑并更新入库 fixtures（验收带未动，R2~R6 全在带内）。
> seed 41~80 复跑：1.000 / 0.625 / 0.575 / 0.375 / 0.500 / 0.525（R4 的 0.375 略低于带子且改动前后一致，
> 按 80 局均值 0.450 在带内；每档 40 局样本噪声约 ±0.08）。
> 带队人 40 局 ×2（seed 1~40 / 41~80）：
> bath_lifeguard 1.000 / 0.500 / 0.575 / 0.550 / 0.500 / 0.675 与 1.000 / 0.525 / 0.750 / 0.625 / 0.450 / 0.600；
> park_ranger 1.000 / 0.600 / 0.625 / 0.525 / 0.575 / 0.725 与 1.000 / 0.650 / 0.675 / 0.575 / 0.375 / 0.475；
> warm_pad_keeper 1.000 / 0.550 / 0.400 / 0.525 / 0.600 / 0.650 与 1.000 / 0.600 / 0.400 / 0.625 / 0.500 / 0.450。
> 80 局均值的中后期都 ≤ 0.65（bath R5 0.475 / R6 0.638；park R5 0.475 / R6 0.600；warm R5 0.550 / R6 0.550）。

### 事件策略复测（`--event-policy`，2026-12）

`scripts/balance_probe.gd -- --event-policy=skip|accept|random`（默认 `skip`，输出与上面的基线逐字节一致；
参数说明见 `scripts/README.md`）。`accept` / `random` 的 40 局汇总基线入库
`tests/fixtures/balance/stage_1_seed1_40_{accept,random}_summary.csv`，`test_balance_probe_policy.gd` 与
`tests/tools/test_balance_fixtures.py` 校验其逐字节一致 + 带内断言。

复测（seed 1~40 + 41~80 合并 80 局；每档 40 局样本噪声约 ±0.08；R1 三策略各带队人都是 1.000）：

| 策略 | 带队人 | R2 | R3 | R4 | R5 | R6 |
| --- | --- | --- | --- | --- | --- | --- |
| skip | 无 | 0.588 | 0.600 | 0.450 | 0.450 | 0.575 |
| skip | bath_lifeguard | 0.512 | 0.662 | 0.588 | 0.475 | 0.637 |
| skip | park_ranger | 0.625 | 0.650 | 0.550 | 0.475 | 0.613 |
| skip | warm_pad_keeper | 0.575 | 0.400 | 0.575 | 0.550 | 0.550 |
| accept | 无 | 0.625 | 0.625 | 0.438 | 0.388 | 0.512 |
| accept | bath_lifeguard | 0.500 | 0.700 | 0.487 | 0.450 | 0.637 |
| accept | park_ranger | 0.613 | 0.663 | 0.463 | 0.375 | 0.525 |
| accept | warm_pad_keeper | 0.550 | 0.438 | 0.412 | 0.463 | 0.388 |
| random | 无 | 0.562 | 0.562 | 0.412 | 0.412 | 0.525 |
| random | bath_lifeguard | 0.512 | 0.675 | 0.512 | 0.463 | 0.662 |
| random | park_ranger | 0.613 | 0.675 | 0.538 | 0.400 | 0.525 |
| random | warm_pad_keeper | 0.562 | 0.425 | 0.450 | 0.475 | 0.537 |

- 真调过的一处：`old_box` 只躲不扑（`_enter_hide(1, false)`，对齐道具文案）。改之前旧纸箱躲藏结束会免费扑击一次
  敌方后排，`accept` 下 R2/R3 被抬到 0.70~0.78（park R3 0.775）；去掉后 accept / random 与 skip 基本贴平。
- 试过但没采用：给 `box_delivery` / `nap_bell` / `catnip_tea` / `treat_sale` 加 `accept_cost`（1→2/3）——R3 降幅在
  采样噪声内，反而把 warm 的 R5/R6 压到带下沿以下；事件机制数值与文案（`test_story_data.gd` 锁的字段）未动，
  `stage_1` 敌阵 / 心数也未动。
- 结论：`accept` / `random` 与 `skip` 的差值基本在采样噪声内；无带队人 40 局（seed 1~40）两策略各回合都在验收带内。
  带带队人时 R3 的 0.66~0.70 主要是 `skip` 基线本身已贴在带边（bath 0.662 / park 0.650 80 局均值），不是事件白给的抬升；
  warm 的 `accept` 后期偏低（R6 0.388，比 skip 低 0.16）来自 accept 每回合固定花 1 金 + 自动买下只防不攻的旧纸箱，
  挤占了「保底货架」的买棋预算，`random`（约一半事件跳过）回到 0.537。seed 81~160 换一组 80 局复跑同样贴平 skip。

### 带队人 `park_ranger` 阶段 2/3 改护盾后复测（2026-12-21）

背景：24 池没有 `act_interval > 1` 的技能，`back_support_ready` 的 `_charged` 空转 → `park_ranger` 阶段 2/3 换成
`battle_start_shield`（阶段 2 `scope=back_support` +1 前排不上；阶段 3 `scope=back_all` +1）。阶段 1 不变；无带队人基线逐字节未变。

`balance_probe --leader=park_ranger --stage=stage_1 --limit=40`（seed 1~40 + 41~80 合并 80 局，改动前 → 改动后）：

| 策略 | R2 | R3 | R4 | R5 | R6 |
| --- | --- | --- | --- | --- | --- |
| skip 前 | 0.625 | 0.650 | 0.500 | 0.438 | 0.588 |
| skip 后 | 0.625 | 0.650 | 0.513 | 0.500 | 0.600 |
| accept 前 | 0.600 | 0.663 | 0.425 | 0.375 | 0.513 |
| accept 后 | 0.600 | 0.663 | 0.425 | 0.425 | 0.500 |
| random 前 | 0.600 | 0.688 | 0.500 | 0.400 | 0.513 |
| random 后 | 0.600 | 0.688 | 0.500 | 0.475 | 0.525 |

- 改动后中后期（R5 / R6）三策略全部 ≤ 0.65；R3 的 0.65（skip）/ 0.66（accept）/ 0.69（random）是**改动前就有的贴边/越带**
  （采样噪声，见上一节说明），本次没有变差。
- 试过但超带（skip 80 局均值）：阶段 2 `back_all` + 阶段 3 `all`（我方五格）→ R6 0.725；阶段 2 `back_all` + 阶段 3 `back_all amount=2` → R6 0.650（seed 1~40 单独 0.750）。
- 复跑：`Godot --headless --path . -s scripts/balance_probe.gd -- --leader=park_ranger --limit=40 --seed-start=<1|41> --stage=stage_1 --event-policy=<skip|accept|random>`。

### 第二关 `stage_2` 基线（2026-12-28，含专属规则「夕照阵雨」）

`stage_2` = 夕照河堤·第二站（6 回合 / 5 心 / 4 事件；敌阵与权重更硬：权重 90/9/1 → 56/31/13）。
**专属关卡规则** `modifier: evening_shower`（`sim/stage_modifiers.gd`）：第 2 / 6 回合开战时双方全场挂「湿」1 拍 + 双方后排 3 格登记水洼（复用 `apply_status` / `register_puddle` 现有原语，确定性、不消耗随机流；已存在湿不刷新）。
基线单独入库 `tests/fixtures/balance/stage_2_seed1_40_{,_summary,accept_summary,random_summary}.csv`（不动 stage_1 基线），
由 `tests/unit/test_stage_2_balance.gd` 锁逐字节 + 验收带（无带队人 R2~R6）。

| 策略 | R1 | R2 | R3 | R4 | R5 | R6 |
| --- | --- | --- | --- | --- | --- | --- |
| skip | 1.000 | 0.550 | 0.500 | 0.400 | 0.550 | 0.575 |
| accept | 0.975 | 0.600 | 0.550 | 0.425 | 0.375 | 0.400 |
| random | 0.975 | 0.575 | 0.500 | 0.425 | 0.525 | 0.450 |

验收带与 stage_1 同（无带队人中后期 0.35~0.65）；三策略 R2~R6 全在带内（accept R6 0.400 贴着下沿 0.40，与加规则前的旧基线相同）。
触发回合选 2 / 6：试过 3 / 5 会把 R3 抬到 0.650 出带（+0.125），2 / 6 对带冲击最小（湿 1 拍 + 双方对称水洼，平衡净效果接近噪声）。
复跑命令：`Godot --headless --path . -s scripts/balance_probe.gd -- --stage=stage_2 --limit=40 --seed-start=1 --event-policy=<skip|accept|random>`。

### 困难关 `stage_1_hard` 基线（2026-12-21）

`stage_1_hard` = 午睡公园·加练场（可选困难关，`hard: true`、`unlock_after: stage_1`；6 回合 / 5 心 / 3 事件
box_delivery / nap_bell / shower；敌阵 R1 3 只、R2~R6 五只且 2★ 更多（星数 5→7→8→8→8→9），权重 92/7/1 → 58/30/12）。
基线单独入库 `tests/fixtures/balance/stage_1_hard_seed1_40_{,_summary,accept_summary,random_summary}.csv`（不动 stage_1 / stage_2 基线），
由 `tests/unit/test_stage_1_hard_balance.gd` 锁逐字节 + 验收带。

| 策略 | R1 | R2 | R3 | R4 | R5 | R6 |
| --- | --- | --- | --- | --- | --- | --- |
| skip | 1.000 | 0.500 | 0.375 | 0.450 | 0.500 | 0.350 |
| accept | 0.975 | 0.650 | 0.425 | 0.450 | 0.325 | 0.425 |
| random | 0.975 | 0.575 | 0.475 | 0.550 | 0.400 | 0.375 |

验收带（无带队人，困难关温和版）：R1 0.90~1.00 / R2 0.45~0.70 / R3 0.35~0.62 / **R4~R6 中后期 0.30~0.55**（比 stage_1 的 0.35~0.65 更紧）。
seed 41~80 复跑（skip）同样在带：R1 1.000，中后期 .30~.50。
试过更硬的版本（R4 2★ 河狸 / R5 2★ 獾）→ skip 与 accept 的 R4 都掉到 0.275（跌出 0.30 下限），已回调到现表。
复跑命令：`Godot --headless --path . -s scripts/balance_probe.gd -- --stage=stage_1_hard --limit=40 --seed-start=1 --event-policy=<skip|accept|random>`。

判读规则：

1. 任一回合掉出验收带 → 要么改回去，要么先跟策划确认「这一回合就是要更难/更易」，再**主动**改这张表和验收带，别偷偷把带子挪宽。
2. 想看零漂移：表里的值和代码里的兜底常量同值时，探针结果必须**逐字节相同**（同一 seed、同一策略）。拿改动前后两次的 `probe.csv` 直接 `diff`，一个字都不该差。
3. 后期回合胜率不是单调下降是正常的：每回合的存活玩家不同（前面输的已经换 seed 重开 / 心数耗尽），样本会变；败场多的 seed 会打到超过第 6 回合，敌阵与权重复用最终档。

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
