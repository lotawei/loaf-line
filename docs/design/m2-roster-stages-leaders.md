# M2 设计：24 只池子 · 关卡数据化 · 带队人阶段

> 状态：设计稿（2026-12-16）。基线 `main` @ `5e37ff1`，分支 `docs/m2-plan`。**只写设计，不改代码/数据。**
> 依据：`docs/design/commercial-plan.md`（M2 内容扩充）、`docs/design/philosophy-skills.md`（§4 第一批 6 只 / §5 第二、三批 / §6 步骤 6~7）、`sim/run_loop.gd`、`sim/stage_catalog.gd`、`sim/leader_catalog.gd`、`data/*`。
> 读法：每节都是「结论 → 表 → 工作单（带验收）」。A/B/C 可并行，但 **B 是地基**：A 的池子文件、C 的 `at_round` 校验都挂在 B 的 schema 和校验器上。

---

## 0. 三张决策卡

| 议题 | 建议 | 一句话理由 | 依赖 |
| --- | --- | --- | --- |
| A 池子 | **24 只 = 12 common / 8 uncommon / 4 rare**（1/2/3 金，50/33/17 ≈ 权重 54/31/15）；**不改任何现有棋子的稀有度**；第三批 12 选 6（2 common + 4 uncommon）；24 只封顶 | 现在 12 池是 8/2/2，单只 uncommon 每格出现率是 common 的 2.3 倍（15.5% vs 6.75%），商店看起来「金卡太多」；12/8/4 把单只出现率拉平到 4.5/3.9/3.8（极差 1.2 倍） | 池子落 `data/roster/` 文件（B4） |
| B 关卡 | 关卡做成**一等数据对象** `data/stages/runs/stage_1.json`（含 rounds / 每回合敌阵与权重 / economy overrides / events / rewards）；**删掉 run_loop 里 3 处硬编码兑底**；加 GDScript schema 校验器 + `scripts/stage_tool.py` + `balance_probe --stage=` 基线 | 现在改一关要动 4 个 json + 3 段代码兜底，缺数据静默降级；关长度还挂在全局 `wins_to_clear` 上 | 无 |
| C 带队人 | **局内 3 阶段**（`at_round` 1 / 3 / 6，写进 leader json 的 `stages[]`，由 sim 在回合边界应用）；**局外解锁只给内容（新带队人/饰品），不给局内数值** | 阶段是「同一被动随回合展开」，数据驱动、可单测、不依赖存档；局外解锁要等 M1 存档落地，混在一起会变成「刷出来的强度」 | 存档（M1-1）；阶段校验依赖 B 的回合数 |

---

# A. 24 只池子

## A.1 现状体检（读完代码/数据的结果）

| 项 | 事实 | 出处 |
| --- | --- | --- |
| 池子在哪 | `RunLoop._LEAN_UNIT_IDS`，硬编码 12 个 id（旧 6 + 处世哲学首批 6）；`debug("add_bench")` 同白名单 | `sim/run_loop.gd:39-52` |
| `data/units` 总数 | 30 个 json = 旧 MVP 24 + 哲学首批 6 | `data/units/*.json` |
| 池内稀有度 | **8 common / 2 uncommon / 2 rare**（`owl_tilt`、`whale_float` 是唯二 rare） | `data/units/*.json` |
| 商店权重 | 6 档爬升，R6+ 为 **54 / 31 / 15**；超档取最后一档 | `data/stages/shop_weights.json`、`run_loop.gd:957-964` |
| 单只出现率（R6+，每格） | common 54/8 = **6.75**；uncommon 31/2 = **15.5**；rare 15/2 = **7.5** → 极差 **2.30 倍** | 推导：权重档 ÷ 池内同稀有度只数 |
| 同名封顶 | 池内同名每店最多 2 张（`SHOP_MAX_COPIES=2`）→ 2 只 uncommon 很快都被买走/刷满，进一步放大「金卡多」的观感 | `run_loop.gd:20, 883-896` |
| 池子变化成本 | 扩池要改 `_LEAN_UNIT_IDS` 常量 + 过 lint + 全量测试；池子不在 `data/` | `AGENTS.md` 规则 2：能进 data 的不写代码 |
| 已有数据但没进池 | 18 只旧 MVP 数据（含技能 json，无立绘、未实装进池）；其中 **10 只被 8 个组合测试关引用**（`alpaca_scarf, bunny_slipper, cat_box, duck_boots, frog_raincoat, hedgehog_yarn, lizard_sun, redpanda_bamboo, sheep_cloud, sloth_mochi`） | `data/stages/combo_*.json` |

## A.2 目标比例：12 common / 8 uncommon / 4 rare

| 稀有度 | 只数 | 占比 | 第 6 回合起的权重 | 单只每格出现率（24 池） | 售价 |
| --- | --- | --- | --- | --- | --- |
| common | **12** | 50.0% | 54 | 54/12 = **4.50** | 1 金 |
| uncommon | **8** | 33.3% | 31 | 31/8 = **3.875** | 2 金 |
| rare | **4** | 16.7% | 15 | 15/4 = **3.75** | 3 金 |

理由（按重要性）：

1. **比例贴权重**：50/33/17 对 54/31/15，最大偏差 4 个百分点；单只出现率极差从 2.30 倍降到 **1.20 倍**。稀有度只决定「多少钱、多强」，不再偷偷决定「多常被看见」。
2. **3/2/1 价格梯度有东西可买**：12 只 1 金够凑 2★；4 只 3 金对应 4 个「值得围绕它构筑」的位置（猫头鹰、鲸鱼、浣熊、海豚），不会像现在只有 2 只、非 ban 即 pick。
3. **凑 4 档需要选择**：每条哲学羁绊 6 只（见 A.5），4 档要 4 只不同棋子；旧习性最少 3 只（装死 2/3 档正好 3 只）。若做 8/8/8，常见池变 8 只会让 2 档太容易，也超出「24 只上限」下的认知预算。
4. **备选 13/7/4 不采纳**：单只出现率更贴（4.15/4.43/3.75）但 13 拆不进 6→18→24 的三个里程碑（12 / 18 都是整数，24 时 13/7/4 需要从 18 的 10/4/4 一次性 +3/+3/0，第三批 6 只里要 3 只 uncommon、3 只 common，会把「第三批 4 只 uncommon」的现成表打散）。

## A.3 24 只总表

批次：`旧6` = 瘦循环正式 6 只；`B1` = 哲学首批 6 只（已进池）；`B2` = 哲学第二批 6 只（技能 1/3/4/6/8/12）；`B3` = 第三批 12 选 6（本文选定，2 common + 4 uncommon）。「技能」列为游戏内技能名。

| # | 棋子（id） | 名称 | 批次 | 稀有度 / 价 | 定位 | 旧习性 | 哲学羁绊 | 技能 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `snore_cotton` | 呼噜棉棉 | 旧6 | common / 1 | 前排坦控 | 午睡、毛茸茸 | — | 哈欠 |
| 2 | `possum_flop` | 负鼠翻车 | 旧6 | common / 1 | 前排放倒 | 装死 | — | 装死 |
| 3 | `hamster_cheek` | 仓鼠腮帮 | 旧6 | common / 1 | 后排分食 | 贪吃 | — | 分零食 |
| 4 | `corgi_wiggle` | 柯基摇摇 | 旧6 | common / 1 | 后排护阵 | 毛茸茸、爱凑热闹 | — | 摇尾巴 |
| 5 | `otter_towel` | 水獭毛巾 | 旧6 | common / 1 | 前排湿身 | 湿漉漉 | — | 毛巾擦 |
| 6 | `sparrow_chorus` | 麻雀合唱 | 旧6 | common / 1 | 后排打断 | 爱凑热闹 | — | 合唱 |
| 7 | `capybara_drift` | 水豚随波 | B1 | uncommon / 2 | 后排辅助 | 午睡 | 天命人 | 和光同尘 |
| 8 | `whale_float` | 鲸鱼浮浮 | B1 | **rare / 3** | 前排坦辅 | 湿漉漉 | 躺平学 | 无为而治 |
| 9 | `shiba_sigh` | 柴犬叹气 | B1 | common / 1 | 后排控制 | 贪吃 | 躺平学 | 习得性无助 |
| 10 | `owl_tilt` | 猫头鹰歪头 | B1 | **rare / 3** | 后排输出 | 午睡 | 老油条 | 大智若愚 |
| 11 | `fox_envy` | 狐狸眼红 | B1 | uncommon / 2 | 后排针对 | 爱凑热闹 | 老油条 | 德不配位 |
| 12 | `snakehead_guard` | 乌鳢护崽 | B1 | common / 1 | 前排辅坦 | 湿漉漉 | 天命人 | 知行合一 |
| 13 | `beaver_grind` | 河狸卷王 | B2 | uncommon / 2 | 前排输出 | 湿漉漉 | 老油条 | 过犹不及 |
| 14 | `raccoon_balance` | 浣熊端水 | B2 | **rare / 3** | 后排辅助 | 贪吃 | 老油条 | 端水大师 |
| 15 | `weasel_karma` | 黄鼠狼讨债 | B2 | uncommon / 2 | 中排输出 | 爱凑热闹 | 天命人 | 天道好轮回 |
| 16 | `pig_fortune` | 福气猪 | B2 | common / 1 | 前排坦 | 贪吃 | 天命人 | 福祸相依 |
| 17 | `dolphin_grace` | 海豚渡水 | B2 | **rare / 3** | 中排辅助 | 湿漉漉 | 躺平学 | 上善若水（悟道版） |
| 18 | `mole_blur` | 鼹鼠迷糊 | B2 | common / 1 | 后排闪避 | 午睡 | 躺平学 | 难得糊涂（周期版） |
| 19 | `squirrel_hoard` | 松鼠攒攒 | B3 | uncommon / 2 | 中排成长 | 毛茸茸 | 老油条 | 厚积薄发 |
| 20 | `pony_misstep` | 小马失蹄 | B3 | uncommon / 2 | 中排复仇 | 爱凑热闹 | 天命人 | 塞翁失马 |
| 21 | `ostrich_cover` | 鸵鸟埋头 | B3 | uncommon / 2 | 后排自保 | 装死 | 躺平学 | 掩耳盗铃 |
| 22 | `badger_grit` | 獾獾硬撑 | B3 | uncommon / 2 | 前排低血爆发 | 毛茸茸 | 天命人 | 破罐破摔 |
| 23 | `snake_extra` | 画蛇添足 | B3 | common / 1 | 前排输出 | 爱凑热闹 | 老油条 | 画蛇添足 |
| 24 | `snail_wait` | 蜗牛慢慢 | B3 | common / 1 | 后排反打 | 装死 | 躺平学 | 以静制动 |

**合计**：common 12（#1-6, 9, 12, 16, 18, 23, 24）；uncommon 8（7, 11, 13, 15, 19, 20, 21, 22）；rare 4（8, 10, 14, 17）。
**旧习性列**：B3 六只的旧习性是本文新分配（哲学文档 §5.2 只列了羁绊），分配依据见 A.5 的缺口。

## A.4 稀有度变动：**0 个现有棋子改动**

- 旧 6 全是 common；B1 是 2c / 2u / 2r（原表）；B2 是 2c / 2u / 2r（原表）→ 18 只时 10c / 4u / 4r。
- B3 只需补 **2 common + 4 uncommon** 就凑成 12/8/4：第三批恰好只有 4 只 uncommon（`squirrel_hoard, pony_misstep, ostrich_cover, badger_grit`）→ 全取；common 从 4 只里取 2（`snake_extra, snail_wait`），其余 2 只 common（`mouse_steal, goat_content`）留在备用池。
- **不动任何现有稀有度**的好处：`test_skill_info_copy.gd`（按稀有度断言）、`test_lean_run_loop.gd`（`LEAN_IDS`）只跟着「加人」改，不跟着「换价」改；已出过图的 12 只卡片价格不变。

> **可选项（若龙伟在意 18 池那一段的稀有度观感）**：18 池 10/4/4 时单只出现率是 5.4 / 7.75 / 3.75（uncommon 偏高）。把 `dolphin_grace` rare→uncommon、`badger_grit` uncommon→rare，18 池变 10/5/3（单只 5.4 / 6.2 / 5.0，≈ 54/31/15），24 池仍是 12/8/4。代价：海豚降价到 2 金、獾涨价到 3 金，哲学文档 §5.1 与 B2 数据表要同步改一行。**默认不做**，列在这里给龙伟拍板。

## A.5 羁绊 / 习性覆盖（24 池）

| 标签 | 类型 / 档位 | 12 池 | 18 池 | **24 池** | 24 池携带棋子 | 24 池是否可凑满档 |
| --- | --- | --- | --- | --- | --- | --- |
| `nap` 午睡 | 旧 / 2+4 | 3 | 4 | **4** | 呼噜、水豚、猫头鹰、鼹鼠 | ✅ 2、4 |
| `fluffy` 毛茸茸 | 旧 / 2+4 | 2 | 2 | **4** | 呼噜、柯基、松鼠、獾 | ✅ 2、4 |
| `glutton` 贪吃 | 旧 / 2+3 | 2 | 4 | **4** | 仓鼠、柴犬、浣熊、福气猪 | ✅ 2、3 |
| `lively` 爱凑热闹 | 旧 / 2+4 | 3 | 4 | **6** | 柯基、麻雀、狐狸、黄鼠狼、小马、画蛇 | ✅ 2、4 |
| `soggy` 湿漉漉 | 旧 / 2+3 | 3 | 5 | **5** | 水獭、鲸鱼、乌鳢、河狸、海豚 | ✅ 2、3 |
| `playdead` 装死 | 旧 / 2+3 | 1 | 1 | **3** | 负鼠、鸵鸟、蜗牛 | ✅ 2、3 |
| `laoyoutiao` 老油条 | 哲 / 2+4 | 2 | 4 | **6** | 猫头鹰、狐狸、河狸、浣熊、松鼠、画蛇 | ✅ 2、4 |
| `tianmingren` 天命人 | 哲 / 2+4 | 2 | 4 | **6** | 水豚、乌鳢、黄鼠狼、福气猪、小马、獾 | ✅ 2、4 |
| `tangpingxue` 躺平学 | 哲 / 2+3 | 2 | 4 | **6** | 鲸鱼、柴犬、海豚、鼹鼠、鸵鸟、蜗牛 | ✅ 2、3 |

**已知缺口（现有 12 池就存在）**：

| 里程碑 | 缺口 | 影响 | 建议 |
| --- | --- | --- | --- |
| 12 池 | 装死只有负鼠 1 只；毛茸茸 2 只 | 装死 2 档不可达 | 接受（12 池是过渡态，1 个月内过到 18） |
| 18 池 | 装死仍 1 只；毛茸茸仍 2 只（4 档不可达） | 装死线在 18 池前是「死标签」 | 二选一：**(a) 接受**，靠 B3 的鸵鸟 + 蜗牛一次补到 3 只、松鼠 + 獾补毛茸茸到 4；**(b) 提前修**：把 `mole_blur` 旧习性 `nap`→`playdead`（+1 装死、-1 午睡），B3 的 `snake_extra` 旧习性 `lively`→`nap`（午睡回到 4）。推荐 (a)，(b) 只作为龙伟要求 18 池即可摸装死时的备选；走 (b) 时 A.3 表里 18、20、23 三行的习性列要按括号改 |

**数据规则（新增测试固化，`tests/unit/test_roster_pool.gd`）**：

1. 每只池内棋子**恰好 1 条哲学羁绊 + 1~2 条旧习性**（旧 6 只无哲学羁绊，属豁免清单，写死在测试里）。
2. 同一只不得带 2 条哲学羁绊。
3. 对 `data/habits/*.json` 每条羁绊的每个档位 `count`，池内携带该羁绊的**不同 unit_id 数 ≥ count**（「可凑满档」就是这条断言，A.5 表最后一列由此而来）。
4. 池文件 24 个 id 唯一、全部存在于 `data/units`、稀有度分布 = 12/8/4、价格 = `rarity_price`。

## A.6 认知负担控制

| 手段 | 做法 | 落点 |
| --- | --- | --- |
| 分期上线 | **12 → 18 → 24**，每次只加 6 只，且同一 PR 内配齐：棋子数据 + 技能 + 立绘 + 图鉴条目 + 敌阵出现 + 池文件切到 `pool_18` / `pool_24`。禁止「数据先塞进池、图后补」 | `data/roster/pool_12.json` → `pool_18.json` → `pool_24.json`（B4） |
| 上限 24 | 24 是**硬上限**：再加就要加第二页图鉴 / 第二档商店 UI / 敌阵难度重新分层。想加新棋 → 走「替换池」1 换 1（同稀有度），总数不变 | 本文 A.7 |
| 图鉴 | 24 只 + 9 条羁绊 + 12 件饰品一张表；未解锁/未见过显示剪影（存档字段依赖 M1-1）。条目文案复用现有 `view/skill_info_copy.gd` 的 `LEAN_SKILL` / `_effect_phrase` / `HABIT_TIER2` | `view/skill_info_panel.gd`、M4 图鉴 |
| 顶条只显示阵容相关 | **现状已经是**：`SynergyModel.analyze()` 的 `entries` 只收 `count > 0` 的羁绊（`view/synergy_model.gd:39-41`）；24 池下保持该规则，顶条 chip 建议上限 4 个，其余折叠进详情面板；「0 只」的 9 条只出现在详情/图鉴 | `view/synergy_model.gd`、`view/synergy_bar.gd` |
| 商店 5 格 | 不改。24 池后每档选择从 8/2/2 → 12/8/4，同档抽到重复的概率下降，但同名封顶 2 张（`SHOP_MAX_COPIES`）保证不会满屏同一只 | `run_loop.gd:20` |
| 卡片信息量 | 每张卡：2 枚习性徽章（现有 `HabitBadge` 上限 2）+ 技能名一句话；不新增第三枚徽章、不改羁绊名、不加第 4 条哲学羁绊 | `view/habit_badge.gd` |
| 教学节奏 | R1~R3 敌阵继续只用旧 6 只；R4 起每回合 ≤2 只「本关新面孔」（`enemy_plans.json` 现在就是这个节奏，迁进 stage_1 时原样保留，作为校验规则之一） | stage_1.json `rounds` |

## A.7 备用池与旧 18 只处置

**第三批没进池的 6 只**（留在 `data/roster/reserve.json`）：

| id | 名称 | 原定稀有度 | 羁绊 | 机制 | 处置 |
| --- | --- | --- | --- | --- | --- |
| `mouse_steal` | 老鼠偷油 | common | 老油条 | 顺手牵羊：抽敌方 1 血转护盾 | 替换 `snake_extra` 的第一顺位（同为 common，技能管线近似） |
| `goat_content` | 山羊知足 | common | 躺平学 | 知足常乐：满血受伤 −1 | 替换 `snail_wait` 的第一顺位（同为 common） |
| `hippo_sink` | 河马沉舟 | rare | 天命人 | 破釜沉舟：自损 2 血换本拍 +2 伤 | 备用：可换 4 只 rare 任意一只，但替换后需重跑探针 |
| `peacock_show` | 孔雀开屏 | rare | 老油条 | 抛砖引玉：对面前排 2 格 `miss_prone 1` | 备用；与 `owl_tilt` 的「不可选」体系有重叠，优先级低 |
| `octopus_slack` | 章鱼八爪 | rare | 躺平学 | 八面玲珑：最近 2 名友军 +1 护盾 | 备用；与 `raccoon_balance` 位置重叠 |
| `crane_stand` | 鹤立鸡群 | rare | 天命人 | 出头的椽子先烂：攻击最高时攻 +1 承伤 +1 | 备用（与过犹不及镜像，适合 `stage_1_hard` 的奖励棋） |

**旧 18 只无图数据**（`data/units` 里存在、不在池）：**不删、不进池、显式列进 `reserve.json`**。原因：

1. 组合测试关直接引用其中 10 只（见 A.1 末行），删数据会让 `test_combo_stages.gd` 红；
2. 它们已有技能 json，替换时只缺立绘 + `SkillInfoCopy` 文案，成本低于新写一只；
3. 「数据在但没进池」必须在文件里写清楚，不能靠「不在 `_LEAN_UNIT_IDS` 里」这种隐性状态（现在就是隐性状态，改池时没人知道哪些是备用）。

`data/roster/reserve.json` 结构：

```json
{
  "id": "reserve",
  "note": "备用池：数据保留、不进商店、不进敌阵；任何一只进池必须 1 换 1 同稀有度，并同步图鉴与敌阵。",
  "units": ["mouse_steal", "goat_content", "hippo_sink", "peacock_show", "octopus_slack", "crane_stand",
            "alpaca_scarf", "bunny_slipper", "cat_box", "duck_boots", "frog_raincoat", "hedgehog_yarn",
            "koala_pillow", "lizard_sun", "meerkat_sentry", "panda_dumpling", "penguin_slide",
            "pigeon_bread", "redpanda_bamboo", "seal_bathtub", "sheep_cloud", "sloth_mochi",
            "sugar_glider_mail", "tanuki_teahouse"]
}
```

校验（同进 `test_roster_pool.gd`）：`pool ∪ reserve == data/units 全集`、`pool ∩ reserve == ∅`；组合测试关引用的 unit_id 必须在 `pool ∪ reserve` 内。

## A.8 A 的工作单

| 步 | 事项 | 验收 |
| --- | --- | --- |
| A1 | 新增 `data/roster/pool_12.json`（内容 = 当前 `_LEAN_UNIT_IDS` 12 只，顺序一致）+ `pool_18.json` / `pool_24.json` 只在对应批次落地时提交，不要提前提交引用不存在棋子的文件 | `stage_tool.py validate` 通过；`pool_12` 内容与 `_LEAN_UNIT_IDS` 逐项相等（测试断言） |
| A2 | `test_roster_pool.gd`：24 只分布 12/8/4、每条羁绊每档 `count` 有足够不同 unit_id、1 哲学 + 1~2 旧习性、pool ∪ reserve 全覆盖、价格 = `rarity_price` | 24 池表落地后全绿；12 池阶段用 `pool_12` 跑同一测试（分布断言按池文件的目标比例字段 `mix: [8,2,2]` 读，不写死） |
| A3 | `data/units/README.md` 加「24 只正式池 / 备用池」两张表；`data/roster/README.md` 写明 pool 与 reserve 规则 | 文档与 json 一致 |
| A4 | B2 落地：6 只数据 + 6 技能 + 立绘 + `pool_18.json`（10/4/4）+ 敌阵 R5~R8 各加 1 只 + 图鉴条目 | `balance_probe --stage=stage_1` 各回合 0.40~0.60；A2 测试通过 |
| A5 | B3 落地：6 只（A.3 #19-24）+ `pool_24.json`（12/8/4）+ 敌阵每回合 ≤2 新面孔 + `SkillInfoCopy` 6 条 + 立绘 | 同上；所有 24 只至少出现在 1 个敌阵回合 |
| A6 | `reserve.json` + 校验测试 | `pool ∪ reserve` 断言绿 |

---

# B. 关卡数据化：快速调节 + 批量复制，不漂移

## B.1 漂移点清单（已核对，行号为当前 `main`）

| # | 漂移点 | 位置 | 现状 | 为什么危险 |
| --- | --- | --- | --- | --- |
| 1 | 商店权重复制两份 | `data/stages/shop_weights.json` + `run_loop.gd:29-36 _FALLBACK_SHOP_WEIGHTS` | 两边同值；读表失败 `push_warning` 后静默用兜底 | 改了 json 没改常量（或反过来）不会红，只有探针曲线变了才发现 |
| 2 | 敌阵兜底 | `run_loop.gd:1166-1200`（`_enemy_plan_for_round` / `_max_enemy_plan_round` / `_fallback_enemy_plan`） | 缺文件/格式错 → 用 `_LEAN_UNIT_IDS` 按回合数摆一条最简阵，静默降级 | 数据写错一个逗号，游戏照跑但难度完全变了，测试不红 |
| 3 | 回合越界 clamp | `_enemy_plan_for_round` 夹到最大回合；`_shop_weight_band` 夹到最后一档 | 越界不报错 | 关加了两回合，忘记加敌阵 → 直接复用第 8 回合 |
| 4 | 关长度挂在全局经济 | `run_loop.gd:682、773` 用 `RunEconomy.wins_to_clear()`（来自 `data/balance/economy.json` 的 8）；`view/hud_bar.gd:195`、`view/run_demo_copy.gd:103,117`、`scripts/capture_v1_shell.gd:110` 也直接读全局 | 「一关几回合」是全局常量，不是关卡属性 | 做第二关（比如 2 回合教学关 / 10 回合困难关）必须改全局，把第一关也改了 |
| 5 | 池子硬编码 | `run_loop.gd:39-52 _LEAN_UNIT_IDS` | 池子不在 data；扩池要改代码过 lint/CI | 与 A 的 24 只目标脱节；`test_lean_run_loop.gd` 要手抄一份 `LEAN_IDS` |
| 6 | 事件不可按关配置 | `data/events/*.json` 的 `enabled` 全局生效；`run_loop.gd:824-832 _roll_shop_event` 每回合 roll 一条 | 关里无法选事件池 | 试用版/教学关想禁某条事件只能改事件文件，影响所有关 |
| 7 | 经济无覆盖入口 | 只有 `data/balance/economy.json` 一份 | 第二关想「开局 4 心、每回合 8 金」只能克隆全局表 | 多关数值互相污染 |
| 8 | 探针无 `--stage` | `scripts/balance_probe.gd:33-46` 只认 `--limit/--rounds/--seed-start/--out` | 一次只能跑默认关 | 无法给每一关单独存基线、单独验 0.40~0.60 |
| 9 | 测试直接读两个旧文件 | `tests/unit/test_stage_tables.gd:6-7` 硬编码 `enemy_plans.json` / `shop_weights.json` 路径；`test_pool_wire.gd:43,135,148` 与 `scripts/capture_pool_wire.gd:117` 调 `apply_stage_tables(plans, weights)` | 换数据格式要动 4 处调用 | 迁移时要一起改，改漏就红 |

## B.2 stage 一等数据对象：schema

**目录**（不复用 `data/stages/` 根目录，避免被组合测试关加载器当成第 9 个组合关——`StageCatalog.load_all()` 读 `data/stages/*.json` 里带 `id` 的文件，`test_combo_stages.gd:31` 断言恰好 8 个；它用 `list_dir_begin` 不递归，子目录天然被跳过）：

```
data/stages/
  combo_*.json            # 不动：8 个组合测试关
  runs/
    index.json            # 顺序索引 { "stages": ["stage_1"] }
    stage_1.json          # 正式关 1：8 回合
    stage_1_hard.json     # 工具 clone 出来的第二关（B7）
data/roster/
  pool_12.json / pool_18.json / pool_24.json
  reserve.json
```

**`data/stages/runs/stage_1.json`（由现有 `enemy_plans.json` + `shop_weights.json` 逐值迁移，零行为变化）**：

```json
{
  "schema_version": 1,
  "id": "stage_1",
  "name": "午睡公园·第一站",
  "order": 1,
  "unit_pool": "pool_24",
  "economy": {
    "overrides": { "starting_hearts": 6 }
  },
  "events": {
    "enabled": ["box_delivery", "nap_bell", "catnip_tea", "shower", "treat_sale"],
    "per_round": 1
  },
  "rounds": [
    {
      "round": 1,
      "enemy": [
        { "slot": 0, "unit_id": "possum_flop", "star": 1 },
        { "slot": 3, "unit_id": "hamster_cheek", "star": 1 }
      ],
      "shop_weights": [88, 10, 2]
    },
    {
      "round": 8,
      "enemy": [
        { "slot": 0, "unit_id": "snakehead_guard", "star": 2 },
        { "slot": 1, "unit_id": "snore_cotton", "star": 2 },
        { "slot": 2, "unit_id": "owl_tilt", "star": 2 },
        { "slot": 3, "unit_id": "sparrow_chorus", "star": 2 },
        { "slot": 4, "unit_id": "otter_towel", "star": 2 }
      ],
      "shop_weights": [54, 31, 15]
    }
  ],
  "clear": { "type": "win_all_rounds" },
  "rewards": { "gold_on_clear": 0 }
}
```

> 上面只是结构示例，`rounds` 实际 8 条全量（R1~R8 逐值照抄现有 `enemy_plans.json`，R1→档 1、R2→档 2 … R6/R7/R8→档 6，即 R7/R8 都显式写 `[54,31,15]`，**不再有「超出取最后一档」的 clamp**）。

**字段表**：

| 字段 | 必填 | 说明 / 校验 |
| --- | --- | --- |
| `schema_version` | 是 | 整数，当前 1；不认识的版本直接报错 |
| `id` | 是 | 与文件名一致；`runs/` 内唯一 |
| `name` | 是 | 非空字符串（UI 显示） |
| `order` | 是 | 正整数，`index.json` 顺序与之一致 |
| `unit_pool` | 是 | 必须存在 `data/roster/<id>.json`；商店抽池从这个文件读，代替 `_LEAN_UNIT_IDS` |
| `economy.overrides` | 否 | 白名单键：`starting_gold, gold_per_round, gold_per_win, starting_hearts, reroll_cost, interest_per_stack, interest_cap, sell_refund_floor`。**禁止** `wins_to_clear`（= `rounds.length`）、`shop_slot_count` / `bench_slot_count`（UI 布局契约，改了要改界面）、`rarity_price`（全局价格表） |
| `events.enabled` | 否 | 事件 id 列表，必须存在于 `data/events` 且 `enabled: true`；缺省 = 全部已启用事件 |
| `events.per_round` | 否 | 0 或 1（当前行为 = 1：每回合最多一条） |
| `rounds[]` | 是 | 1~12 条，`round` 连续 1..N；**关长度 = `rounds.length`** |
| `rounds[].enemy[]` | 是 | 至少 1 条；`slot` 0..4 且同回合不重复；`unit_id` 必须存在于 `data/units`；`star` 1..3 |
| `rounds[].shop_weights` | 是 | 长度 3 的整数数组（common/uncommon/rare），全 ≥ 0、和 > 0 |
| `clear` | 是 | v1 只允许 `{"type": "win_all_rounds"}` |
| `rewards` | 否 | 只放这一关独有的奖励：`gold_on_clear`（0 = 现状）。**不放** `gold_per_win`（仍在 `economy.json`，不复制） |

**跨文件引用校验**（都在同一个校验器里）：`leader.stages[].at_round ≤ max(rounds.length over stages)`（见 C）；`combo_*.json` 引用的 unit 必须在 `data/units`；pool 引用见 A。

## B.3 「不漂移」四道防线

| 防线 | 机制 | 落点 | 失败时表现 |
| --- | --- | --- | --- |
| **1. 单一来源** | 删除 `_FALLBACK_SHOP_WEIGHTS`（`run_loop.gd:29-36`）、`_fallback_enemy_plan`（`:1184-1200`）及其两处调用、`_LEAN_UNIT_IDS`（`:39-52`）；迁移后删除 `data/stages/enemy_plans.json` 与 `shop_weights.json`；`wins_to_clear` 从 `economy.json` 删掉（关长度只由 `rounds.length` 决定） | `sim/run_loop.gd`、`sim/roster_catalog.gd`（新）、`data/balance/economy.json` | 数据缺失/格式错 → 启动即 `push_error` + debug 下 `assert` 失败；不再有「悄悄用内置值」的路径。（`RunEconomy`/`Balance` 的全局默认常量保留，它们不是关卡数据，是系数层兜底） |
| **2. schema + 引用完整性** | 唯一校验器 `sim/stage_schema.gd`（`class_name StageSchema`，返回 `Array[String]` 错误列表，不抛异常）；`StageCatalog.load_run_stage()` 调它；GUT `test_stage_data_valid.gd` 对仓里**每个** stage/leader/pool 跑一遍断言 0 错；再写 6 条负例（改坏的副本必须报错）：缺 `rounds`、`unit_id` 不存在、`slot` 重复、`star=4`、`shop_weights` 长度 2、`at_round` 超关长 | `sim/stage_schema.gd`（新）、`sim/stage_catalog.gd`、`tests/unit/test_stage_data_valid.gd` | 开发时启动报错可读（带文件+字段路径）；CI 里 `test_stage_data_valid` 红 |
| **3. 确定性基准** | `balance_probe --stage=<id> --leader=<id?>`；每关一份基线 CSV 入库 `tests/fixtures/balance/stage_1_seed1_40.csv`（40 局明细 + 汇总）；GUT `test_balance_baseline.gd`（或 CI 步骤）跑 seeds 1..40 与基线**逐字节比对**；任何「重构零行为变化」的 PR 必须 hash 一致，故意改数值的 PR 必须附 before/after 两份 CSV ＋ 各回合胜率仍在 0.40~0.60 | `scripts/balance_probe.gd`、`tests/fixtures/balance/` | 曲线漂了 → 测试红，PR 里看得见 diff |
| **4. CI 全跑** | `.github/workflows/ci.yml`：现有 lint job 不动；test job（已有 Godot + Python 3.12）在 GUT 之后加一步 `"$GODOT" --headless --path . -s scripts/validate_stage_data.gd`（薄壳，调 `StageSchema`，退出码非 0 即红）＋ `python3 -m unittest discover -s tests/tools`（stage_tool 自测） | `.github/workflows/ci.yml`、`scripts/validate_stage_data.gd`（新）、`tests/tools/test_stage_tool.py`（新） | 数据/工具改动不能带红合入 |

> 校验器只写一份（GDScript），`stage_tool.py validate` 通过 `subprocess` 调 `scripts/validate_stage_data.gd`（`GODOT_BIN` 环境变量，默认 `godot`）；Python 侧只做纯 JSON 结构校验（`clone`/`set` 写盘前的最小检查）——**不允许两套语义不同的规则**，这正是 B.1 第 1 条的同类病。

## B.4 `scripts/stage_tool.py`（批量复制 / 秒调）

纯标准库（`argparse`, `json`, `copy`, `subprocess`, `pathlib`），默认路径相对仓库根（`Path(__file__).resolve().parent.parent`），可 `--root` 覆盖。

| 命令 | 示例 | 行为 / 输出 |
| --- | --- | --- |
| `validate` | `python3 scripts/stage_tool.py validate` / `validate stage_1_hard` | 调 GDScript 校验器；失败打印 `stage_1.json: rounds[3].enemy[1].unit_id=foo 不存在` 并 exit 1 |
| `clone` | `python3 scripts/stage_tool.py clone stage_1 stage_1_hard --name "午睡公园·困难"` | 复制全部 rounds；新 `id`/`name`/`order = max+1`，并写进 `runs/index.json`；写完立刻 `validate`，不通过则回滚不落盘 |
| `set` | `python3 scripts/stage_tool.py set stage_1_hard --round 4 --path 'enemy[0].star' --value 2`<br>`set stage_1_hard --path 'economy.overrides.starting_hearts' --value 4`<br>`set stage_1_hard --round 6 --path 'shop_weights' --value '[54,31,15]'` | `--round` 是 **1 起始**（对应 `round` 字段），`--path` 相对该回合对象；不带 `--round` 时相对 stage 根；`[i]` 为 0 起始数组下标；`--value` 按 JSON 解析（`2` → int、`'[54,31,15]'` → list、`true` → bool）；改完 validate，失败回滚 |
| `stats` | `python3 scripts/stage_tool.py stats stage_1` / `stats stage_1 --compare stage_1_hard` | 每回合一行：敌人数、星级和、1★ 攻/血合计（查 `data/units` 真实值）、权重档；`--compare` 输出左右两列差值。给策划「这关抖没抖」一眼看得见的数字 |
| `diff` | `python3 scripts/stage_tool.py diff stage_1 stage_1_hard` | 结构化 diff（只列变更路径，如 `rounds[3].enemy[0].star: 1 → 2`） |

`tests/tools/test_stage_tool.py`（unittest，纯 Python，不依赖 Godot）：`clone` 产物 `id/order` 正确且写进 index；`set --round 4 --path enemy[0].star` round-trip；`set` 非法值（`star=9`）不落盘；`stats` 对 `stage_1` 输出行数 = 8。

## B.5 `sim/run_loop.gd`（现 1201 行）先拆什么

已确认：**没有** `sim/stage_tables.gd`；现有 `sim/stage_catalog.gd`（142 行）管组合关 + 两个旧 json 的读取，`sim/leader_catalog.gd`（43 行）只读 leader。最大函数：`_roll_shop` 100 行（`:835-934`）、`_merge_once` 88 行（`:1029-1116`）、`buy_shop_slot` 41 行、`debug` 38 行、`start_run` 37 行、`_place_starred` 35 行、`return_to_shop` 31 行。

| 顺序 | 新文件 | 搬走什么（现状行号） | 约减行 | 说明 |
| --- | --- | --- | --- | --- |
| **拆 1（必做，B 的前置）** | `sim/stage_tables.gd`（`class_name StageTables`，纯数据无 RNG） | `load_stage_tables`（122-132）、`apply_stage_tables`（134-138）、`_shop_weight_band`（957-964）、`_enemy_plan_for_round`（1166-1176）、`_max_enemy_plan_round`（1178-1183）、`_fallback_enemy_plan`（1184-1200，拆 1 时保留、B3 删） | ~80（含注释） | API：`set_tables(enemy_plans, shop_weights)` / `band_for_round(r)` / `enemy_plan_for_round(r)` / `round_cap()`；`RunLoop` 保留同名薄委托，`test_stage_tables.gd`、`test_pool_wire.gd:43,135,148`、`capture_pool_wire.gd:117` 的 `apply_stage_tables(...)` 一行不用改 |
| **拆 2（必做）** | `sim/roster_catalog.gd`（`class_name RosterCatalog`，读 `data/roster/*.json`） | `_LEAN_UNIT_IDS`（39-52） | ~17 | API：`pool_ids(pool_id)`、`reserve_ids()`；`RunLoop.lean_unit_ids()` 委托；`_debug_add_bench`（751）与 `_roll_shop`（887,893）改读 `_roster.pool_ids()` |
| 拆 3（超红线时再做） | `sim/shop_roller.gd` | `_roll_shop`（835-934，100 行）+ `_roll_rarity`（966-978）+ `_unit_ids_by_rarity`（980-989）+ `_ensure_shop_has_item_offer`（935-956） | ~135 | RNG 由 `RunLoop` 传入（`roll(rng, band, ...)`），**调用顺序与消耗次数不变**；用防线 3 的基线 CSV 证明 |
| 不动 | — | `_merge_once`（88 行，升星合体，测试密集）、`buy_shop_slot` | — | 拆它不仅不减复杂度，还是最易回归的部分 |

拆完 1+2 预计 1201 → **约 1100 行**；再加 stage 覆盖层（读 stage、快照 `wins_to_clear`）约 20 行 → 1120；拆 3 后 **≤ 990 行**。每一步都跑全量测试 + 基线 CSV hash。

## B.6 B 的工作单（每步一个 PR）

| 步 | 做什么 | 验收（必须真实跑过） |
| --- | --- | --- |
| **B0** | 基线：跑 `balance_probe --limit=40 --rounds=8` 存 `probe_before.csv`；记下全量测试数 | 有 before 文件；测试/lint 全绿 |
| **B1** | 抽 `sim/stage_tables.gd`；新增 `data/stages/runs/stage_1.json` + `index.json`；`StageCatalog` 加 `load_run_stage(id)` / `load_stage_index()`；`RunLoop` 改读 stage_1（敌阵逐回合、权重逐回合、`round_cap = rounds.length`）；`wins_to_clear` 调用点（`run_loop.gd:682,773`）改 `_round_cap()`；snapshot 加 `wins_to_clear`，`view/hud_bar.gd:195`、`view/run_demo_copy.gd:103,117` 改读 snapshot | **零行为变化**：`probe_after.csv` 与 before 逐字节一致；全量测试绿；`test_stage_tables.gd` 改读 `stage_1.json` 后绿 |
| **B2** | `sim/stage_schema.gd` + `tests/unit/test_stage_data_valid.gd`（全量数据 0 错 + 6 条负例）+ `scripts/validate_stage_data.gd` 薄壳 | 负例每条都报出可读错误；真数据 0 错 |
| **B3** | 删 `_FALLBACK_SHOP_WEIGHTS`、`_fallback_enemy_plan`、`_fallback_enemy_plan` 调用；`load_stage_tables` 失败 → `push_error` + debug `assert`；删 `data/stages/enemy_plans.json`、`shop_weights.json`；删 `economy.json` 的 `wins_to_clear` 并改 `tests/unit/test_balance_tables.gd:83`；改 `data/balance/README.md` 权重段落、`data/stages/README.md` | 删文件后全量测试仍绿（证明没有隐性依赖旧文件）；故意把 stage_1 的 unit_id 改错 → 启动报错、`test_stage_data_valid` 红（演示完改回） |
| **B4** | `sim/roster_catalog.gd` + `data/roster/pool_12.json` + `reserve.json`；删 `_LEAN_UNIT_IDS`；`lean_unit_ids()` 委托 | 基线 CSV 逐字节一致；`test_lean_run_loop.gd` 的 `LEAN_IDS` 改为读 `RunLoop.lean_unit_ids()` |
| **B5** | `scripts/stage_tool.py`（validate/clone/set/stats/diff）+ `tests/tools/test_stage_tool.py` + CI 加 `validate_stage_data.gd` 与 unittest 步骤 | 在 CI 配置里两个步骤都跑；本地 `clone stage_1 stage_1_test && validate stage_1_test` 通过后删除临时关 |
| **B6** | `balance_probe.gd` 加 `--stage=`（默认 `stage_1`）、`--leader=`（C 用）；基线 CSV 入库 `tests/fixtures/balance/stage_1_seed1_40.csv` + 比对测试 | `--stage=stage_1 --limit=40 --seed-start=1` 与入库基线一致；改动 stage 一个数字 → 比对红 |
| **B7** | 用工具产出第二关：`stage_tool.py clone stage_1 stage_1_hard --name "午睡公园·困难"`，改 `starting_hearts: 4`、R4 起敌阵 +1 星，`stats --compare` 留档；**先只作为数据 + 探针**，UI 选关等 M3 | `validate` 通过；`balance_probe --stage=stage_1_hard` 各回合 0.40~0.60；`stage_1` 基线不受影响 |

---

# C. 带队人全局系统规划（含「阶段」）

## C.1 现状

| 项 | 事实 | 出处 |
| --- | --- | --- |
| 数据 | 3 个 json，只有 `id / name / starter_unit_id / starter_name / passive / passive_id` | `data/leaders/*.json` |
| 选择 | 开局选一位；`apply_leader()`：写 `_leader_passive_id`、给 1★ 起始棋进备战席（不扣金）、`shop_guaranteed_item` 立刻补一件饰品 | `sim/run_loop.gd:177-190` |
| 被动解释 | 3 个 `passive_id` 分散在 2 处 `if/elif`：`shop_guaranteed_item` 在 `run_loop.gd:188,930`；`opening_puddle_back_middle` / `back_support_ready` 在 `run_memory.gd:665-687`（由 `run_memory.gd:206` 开战时调用） | `sim/run_memory.gd` |
| 成长 / 阶段 / 解锁 | **都没有**；`leader_passive_id` 存 snapshot（`sim/run_snapshot.gd:43,118-121`） | — |
| 测试 | `tests/unit/test_leaders_v1.gd`：3 位、starter id、3 个被动的行为断言（含「巡查员不许发 bandage_first_skill」这类细节） | 8 条测试 |

## C.2 定位与预算（先定规矩，再写效果）

1. **带队人是「开局玩法差异」，不是数值强度**：三位分别改「水/湿漉漉的起手位置」「后排技能首拍节奏」「商店的饰品供给」——都是**形状**，没有一个是 `+atk%`。新加阶段也守这条：只能加「已有机制的参数」（哪几格有水、哪些技能预充能、保证几件什么种类的东西），不能加「全队攻击 +N」。
2. **每人一个「一句话」**：救生员 = 湿漉漉开局、巡查员 = 首拍先手、店长 = 货架保底。玩家看卡片 3 秒能复述。
3. **无人是必修**：不绑定任何专属棋子或羁绊；`exclusive_item_id` 字段保留但 v1 全为空，将来若填必须是「行为型、非数值堆叠」的饰品（如多 1 格水洼）。
4. **免费玩家拿到的那 1 位必须是完整体验**（试玩版只开 1 位，见 commercial-plan §1）：三阶段全开，不能是「砍到只剩阶段 1」的半成品。

## C.3 数据 schema（`data/leaders/<id>.json`）

```json
{
  "schema_version": 1,
  "id": "bath_lifeguard",
  "name": "浴场救生员",
  "blurb": "湿漉漉开局即转",
  "starter_unit_id": "otter_towel",
  "starter_name": "水獭毛巾",
  "passive": "战场开场我方后中就有一滩水，湿漉漉线路开局即转。",
  "passive_id": "opening_puddle_back_middle",
  "affinity": { "habits": ["soggy"], "note": "上图鉴提示：推荐搭配湿漉漉，不影响抽卡概率" },
  "exclusive_item_id": "",
  "unlock": { "type": "default" },
  "stages": [
    {
      "index": 1,
      "at_round": 1,
      "name": "开张大吉",
      "text": "开场我方后中有一滩水。",
      "effects": [
        { "type": "opening_puddle_back_middle", "params": { "slots": ["back_middle"] } }
      ]
    },
    {
      "index": 2,
      "at_round": 3,
      "name": "正好开张",
      "text": "水洼漫开：后中、后左各一滩水。",
      "effects": [
        { "type": "opening_puddle_back_middle", "params": { "slots": ["back_middle", "back_left"] } }
      ]
    },
    {
      "index": 3,
      "at_round": 6,
      "name": "满池热汤",
      "text": "我方后排三格各一滩水，开场我方每只 +1 护盾。",
      "effects": [
        { "type": "opening_puddle_back_middle", "params": { "slots": ["back_left", "back_middle", "back_right"] } },
        { "type": "battle_start_shield", "params": { "side": "player", "amount": 1 } }
      ]
    }
  ]
}
```

| 字段 | 必填 | 说明 / 校验 |
| --- | --- | --- |
| `id` / `name` / `blurb` | 是 | `id` 与文件名一致；`blurb` 一句话（卡片用） |
| `starter_unit_id` / `starter_name` | 是 | 必须在 `data/units` 且（建议）在池内；`starter_name` 必须等于该单位 `name`（校验） |
| `passive` / `passive_id` | 是 | 兼容旧字段：`passive_id` 必须等于 `stages[0].effects[0].type`，`passive` 等于 `stages[0].text`（校验断言，避免两份文案漂移）；下一个里程碑可直接删 |
| `affinity.habits` | 否 | 只能是 `data/habits` 的 id；**v1 只做展示与图鉴推荐，不进任何抽卡/敌阵计算** |
| `affinity.shop_bias` | 否（v1 不写） | 预留：若将来要「倾向」真的影响抽卡，用显式权重表并进 `balance_probe --leader=`，不许暗改 |
| `exclusive_item_id` | 否 | 空串 = 无；非空必须存在于 `data/items` 且只能由该带队人的对局掉落（v1 全空） |
| `unlock` | 是 | `{"type":"default"}` 或 `{"type":"clear_count","count":N,"scope":"any_stage"}`；v1 三位全是 `default` |
| `stages[]` | 是 | 1~3 条，`index` 连续 1..N，`at_round` 严格递增且 ≥1；`at_round ≤ 该带队人可出战的每一关的 rounds.length`（跨文件校验：对所有 stage 都要满足，否则报错「阶段 3 在第 5 回合后永不触发」） |
| `stages[].effects[].type` | 是 | 必须是 `LeaderRuntime` 认识的 effect 名；`params` 由 effect 自己校验（未知 type 报错） |

## C.4 「阶段」：推荐局内 3 阶段（`at_round` 1 / 3 / 6）

| 阶段 | `at_round` | 什么时候应用 | 玩家感知 | 对应 8 回合关的段落 |
| --- | --- | --- | --- | --- |
| 1 · 开局 | 1 | `apply_leader()`（选人时）+ 开战 `apply_leader_battle_passives()` | 全程生效的底子 | 前期 R1~R2 |
| 2 · 觉醒 | 3 | 进入第 3 回合商店前（`return_to_shop()` 里 round_index 自增之后、`_roll_shop()` **之前**） | 一条横幅「带队人觉醒：…」+ 新效果 | 中期 R3~R5 |
| 3 · 强化 | 6 | 进入第 6 回合商店前（同上） | 横幅「带队人强化：…」 | 后期 R6~R8 |

**实现口径（数据驱动，不写死 `if leader_id ==`）**：

- 新文件 `sim/leader_runtime.gd`（`class_name LeaderRuntime`，~80 行）：`active_stages(def, round) -> Array`、`effects_for_round(def, round) -> Array`、`apply_shop_effects(run, def, round)`（`_roll_shop` 前调用）、`apply_battle_effects(battle, def, round)`（替代 `run_memory.gd:665` 里的 `if/elif` 链）。
- `RunLoop` 新增 `_leader_stage_index: int`（0 = 未选人），`_advance_leader_stage()` 在 `return_to_shop()` 末尾（已 `_round_index += 1` 之后）与 `apply_leader()` 里调用；`apply_leader_battle_passives()` 从「读 `_leader_passive_id`」改为「读 `_leader_stage_index` 对应的已激活 stages」。
- **存档/断点**：`run_snapshot.gd` 必须存 `leader_stage_index`（现有只存 `leader_passive_id`）并恢复；否则「继续上一局」回到第 5 回合，阶段会回退。
- **顺序约束（易错，写进测试）**：阶段 2 是「进入第 3 回合」生效 → 必须在 `_roll_shop()` 之前推进，否则店长阶段 2 的「本回合 2 件」要等下一回合。测试：`return_to_shop()` 从 R2 到 R3 后第一口商店就已应用阶段 2；R2 → R3 之前（R1→R2）不变。

**为什么不按回合比例（如 30%/70%）**：比例在 8 回合关里就是 3/6，写死 3/6 可预测、可画进卡片；换 10 回合关时只要满足 `at_round ≤ rounds.length` 就仍然成立（6/10 = 60% ≈ 后期），比「比例四舍五入后不知道落在第几回合」更好测试。若将来有关只有 4 回合，校验器会直接报错，逼着作者显式改 `at_round`，而不是悄悄不触发。

## C.5 局内阶段 vs 局外解锁阶段（取舍）

| 维度 | 局内阶段（推荐，M2） | 局外解锁（M3，依赖存档） |
| --- | --- | --- |
| 作用域 | 单局内，回合边界推进 | 跨局永久 |
| 存什么 | `leader_stage_index`（进 run snapshot，断点续玩要） | `unlocked_leaders[]`、`clear_counts{}`（进 `platform/save_store`） |
| 给什么 | 同一带队的被动展开（参数变体） | **只给内容**：新带队人、新饰品、皮肤；**不给局内数值/阶段** |
| 风险 | 低：确定性、可单测、无存档依赖 | 中：如果「解锁 = 更强的阶段」，会变成 grind-for-power，违反买断制「无氪金数值」的定位 |
| 体验 | 每局都有「第 3 / 6 回合有变化」的节奏 | 长线留存 |
| 建议 | **M2 做完**（3 位 × 3 阶段） | M3 做；v1 三位全 `default` 解锁，先把「通关次数解锁」的字段与校验写进 schema，不启用 |

结论：**两者不合并**。「阶段」是局内节奏（每个人都能体验到），「解锁」是内容池大小（不改变任何数值）。商业计划 §1 的试玩版（只开 1 位）与 §2 的「通关次数解锁新带队人」冲突时，以 §1 为准，M3 再拍板。

## C.6 三位现有带队人的阶段示例表

所有 stage 1 = 现状（零行为变化）；标「参数化」的只需给现有函数加参数，标「新 effect（小）」的复用现有管线，**不新增战斗系统**。

### 浴场救生员 `bath_lifeguard`（起始：水獭毛巾）

| 阶段 | at_round | 效果 | effect / params | 实现分类 | 平衡风险 |
| --- | --- | --- | --- | --- | --- |
| 1 开局 | 1 | 开场我方后中一滩水（现状） | `opening_puddle_back_middle {slots:["back_middle"]}` | 现有 `Battle._habits.register_puddle(PLAYER, BACK_MIDDLE)`（`run_memory.gd:671`），**参数化** slots | 无（现状） |
| 2 觉醒 | 3 | 后中 + 后左各一滩水 | 同 type，`slots:["back_middle","back_left"]` | **参数化**（循环调 `register_puddle`），无新钩子 | 低：多一格湿源，湿漉漉 2 档更早 |
| 3 强化 | 6 | 后排三格各一滩水 + 开场我方每只 +1 护盾 | 再加 `battle_start_shield {side:"player", amount:1}` | **新 effect（小）**：开战时对玩家存活单位 `_add_shield(1)`（护盾管线现成）；无新战斗钩子 | 中：+1 盾全队 ≈ 早 1 拍容错，需 probe |

### 公园巡查员 `park_ranger`（起始：柯基摇摇）

| 阶段 | at_round | 效果 | effect / params | 实现分类 | 平衡风险 |
| --- | --- | --- | --- | --- | --- |
| 1 开局 | 1 | 后排辅助技能（摇尾巴 / 望风 / 合唱）第一拍已充能（现状） | `back_support_ready {scope:"back_support", skills:["tail_guard","lookout","chorus_distract"]}` | 现有 `_set_charged(true)`（`run_memory.gd:683`），**参数化** scope + skills | 无（现状） |
| 2 觉醒 | 3 | 后排**所有**技能第一拍已充能 | `back_support_ready {scope:"back_all", skills:"all"}` | **参数化**（去掉技能白名单，仅后排 3 格） | 中：后排攻击位也提前放技能 |
| 3 强化 | 6 | **全场 5 格**开场已充能 | `back_support_ready {scope:"all", skills:"all"}` | **参数化**（遍历 5 格） | **高**：全队首拍技能爆发。预案：若 probe 胜率 > 0.60，退到「后排全 + 前排最左 1 格」 |

> **2026-12-21 落地修正（自主循环 `park-ranger`）**：上表阶段 2/3 的「预充能」规划在 24 池里是**空效果**——`_charged` 只被 `act_interval > 1` 的技能消费，而池内 24 只都 `act_interval = 1`（只有池外 `heavy_yawn` 是 2）。实际落地改为（`data/leaders/park_ranger.json`，`at_round` 仍 1 / 3 / 5）：
>
> | 阶段 | at_round | 名称 | 效果 |
> | --- | --- | --- | --- |
> | 1 | 1 | 省去热身 | 原 `back_support_ready`（`scope=back_support` + 三技能白名单）**不变** |
> | 2 | 3 | 巡护辅助 | `battle_start_shield {side:"player", amount:1, scope:"back_support"}` → 后排辅助棋子（摇尾巴 / 望风 / 合唱）各 +1 护盾 |
> | 3 | 5 | 整排巡护 | `battle_start_shield {side:"player", amount:1, scope:"back_all"}` → 后排三格各 +1 护盾 |
>
> `battle_start_shield` 新增通用 `scope / skills / extra_slots` 过滤（`LeaderRuntime._matching_units`，缺省 `scope=all` 与旧行为逐字节一致）。**试过但超带**：阶段 2 `back_all` + 阶段 3 `all`（我方五格）→ 80 局均值 R6 0.725（>0.65）；阶段 2 `back_all` + 阶段 3 `back_all ×2` → R6 0.650 贴上限（seed1-40 单独 0.750）；最终取 `back_support → back_all` 各 +1：R5 0.500 / R6 0.600，R3 0.650 与改动前一致（见 `data/balance/README.md`）。

### 暖垫店长 `warm_pad_keeper`（起始：呼噜棉棉）

| 阶段 | at_round | 效果 | effect / params | 实现分类 | 平衡风险 |
| --- | --- | --- | --- | --- | --- |
| 1 开局 | 1 | 每回合商店至少 1 件零食或小饰品（现状） | `shop_guaranteed_item {count:1, kinds:"any"}` | 现有 `_ensure_shop_has_item_offer()`（`run_loop.gd:935-956`），**参数化** count | 无（现状） |
| 2 觉醒 | 3 | 每回合至少 2 件（不同 id） | `count:2` | **参数化**：循环补齐、去重；仍是 `_roll_shop` 末尾调用 | 低～中：饰品供给翻倍，影响构筑速度 |
| 3 强化 | 6 | 至少 1 件零食 + 1 件饰品（`kind` 见 `data/items/*.json`） | `{count:2, kinds:["snack","trinket"]}` | **小改**：用现有 `ItemCatalog.is_snack / is_trinket`（`sim/item_catalog.gd:44,48`）筛 `shopable_ids()`；无新系统 | 中：稳定拿到对应 kind，需 probe（饰品偏构筑、零食偏回复） |

> 第三条（`battle_start_shield`）是唯一的新 effect；若不想加，救生员阶段 3 可退成「后排三格水洼」单效果（纯参数）。其余 8 阶段全是现有函数的参数化。

## C.7 关键风险

| 风险 | 具体表现 | 缓解 |
| --- | --- | --- |
| 付费 / 定位 | 「解锁的带队人更强」→ 变成付费/肝度买强度，与买断制「无氪金数值」冲突 | 三位强度预算相同（都是形状差异）；`unlock` 只决定「能不能选」，不决定「有几个阶段」；试玩版那 1 位也是三阶段完整 |
| 平衡 | 阶段 2/3（尤其巡查员全场预充能）把 R6 后胜率推出 0.40~0.60 | `balance_probe --leader=<id>` 每人一份 CSV；每条阶段 3 效果先备一个「弱参数」回退档（巡查员：后排全 + 前排 1 格）；带 leader 的曲线进 `tests/fixtures/balance/` |
| 测试面 | `test_leaders_v1.gd` 8 条断言依赖 `passive_id` 与 `apply_leader_battle_passives`；`run_snapshot` 结构变化 → 存档兼容测试 | 保留 `passive_id` 兼容字段（校验 `== stages[0].effects[0].type`）；阶段 1 行为与现状逐项等价；新增测试：回合边界（R2→R3 生效、R1→R2 不变）、阶段 3 要 R7 才触发、snapshot 存/取 `leader_stage_index`、旧存档（无该字段）读入默认 0 且不崩 |
| 可读性 | 玩家不知道第 3/6 回合发生了什么 | 进入阶段时发一条 `leader_stage` 事件（`sim` 只发事件，`view` 出横幅）；带队人卡片列出 3 个阶段名与 at_round |
| 数据漂移 | 改 stage 长度（比如 8→6 回合）后阶段 3 永不触发 | `StageSchema` 跨文件校验 `at_round ≤ max(rounds.length)`，CI 红 |
| 工程 | `run_loop.gd` 已 1201 行，再塞阶段推进要爆 | 逻辑全放新 `sim/leader_runtime.gd`，`run_loop` 只加 1 个字段 + 2 行调用；在 B5 拆完 StageTables/RosterCatalog 之后再做 C2 |

## C.8 C 的工作单

| 步 | 做什么 | 验收 |
| --- | --- | --- |
| C0 | 先跑 `probe --limit=40` 存「无 leader」基线；另存 `--leader=bath_lifeguard / park_ranger / warm_pad_keeper` 三份（B6 的 `--leader=` 到位后） | 4 份 CSV 入库前先留档 |
| C1 | 3 个 leader json 加 `schema_version / blurb / affinity / exclusive_item_id / unlock / stages[]`（只写 stage 1，`params` 与现状一一对应）；`passive_id` 保留；`test_leaders_v1.gd` 加 schema 断言（`passive_id == stages[0].effects[0].type`、`at_round` 递增、跨 stage 可触发） | **零行为变化**：4 份 probe CSV 逐字节一致 |
| C2 | 新 `sim/leader_runtime.gd`；`RunLoop._leader_stage_index` + `_advance_leader_stage()`（在 `_roll_shop` 前）；`apply_leader_battle_passives` 改走 LeaderRuntime；`run_snapshot` 读写 `leader_stage_index`；旧存档回退 0 | 新增 `tests/unit/test_leader_stages.gd`：R1→R2 不生效、R2→R3 生效、R5→R6 生效；snapshot round-trip；`test_leaders_v1.gd` 仍绿 |
| C3 | 参数化 3 个现有 effect（slots / scope+skills / count+kinds），stage 1 的 params 走参数化路径 | stage 1 行为不变（probe 一致），参数化允许的值有单测 |
| C4 | 落 stage 2（3 位） | `--leader=` 三份 probe 各回合 0.40~0.60，R3 起曲线与 C0 差异记录在 PR |
| C5 | 落 stage 3（3 位，含 `battle_start_shield`） | 同上；`tests/fixtures/balance/` 更新为带阶段的最终基线 |
| C6 | `view/leader_screen.gd` 卡片显示 3 阶段名 + at_round（只读 json）；进入阶段横幅走 `leader_stage` 事件 | 截图进 PR；`view` 不出现任何数值计算 |
| C7（M3） | 局外解锁：`platform/save_store` 加 `unlocked_leaders / clear_counts`；`unlock` 字段开始生效；标题页锁态展示 | 需 M1-1 存档先落地；单独排期，不塞进 M2 |

---

# D. 未决问题（要龙伟拍板）

1. **18 池的稀有度过渡**：默认 10/4/4（不改现有稀有度，接受 18 池阶段 uncommon 单只出现率偏高），还是采纳 A.4 可选项（`dolphin_grace`→uncommon、`badger_grit`→rare）换 10/5/3？
2. **装死 2 档在 18 池前不可达**：接受 (a) 等 B3 一次补齐，还是走 A.5 的 (b) 提前把 `mole_blur` 旧习性改 `playdead`、`snake_extra` 补 `nap`？
3. **第二关 `stage_1_hard` 的归属**：M2 只作为数据 + 探针（B7），还是 M2 就上标题页选关 UI？
4. **巡查员阶段 3「全场预充能」**：按 probe 结果定，若越 0.60 是否接受「后排全 + 前排 1 格」的弱化版？
5. **局外解锁**：确认「解锁只给内容、不给局内阶段」这条红线；以及 v1 三位是否全 `default` 解锁（试玩版只开 1 位是独立开关，不写进 leader json）。
6. **`exclusive_item_id`**：M2 是否完全不用（本文建议空），还是把「专属饰品」排进 M2-2.5 的 12 件饰品里？

---

# E. 附：受影响文件 / 测试清单（B 迁移时照此 grep）

| 类型 | 文件 | 动作 |
| --- | --- | --- |
| 数据（删） | `data/stages/enemy_plans.json`、`data/stages/shop_weights.json` | B3 删；内容并入 `data/stages/runs/stage_1.json` |
| 数据（新） | `data/stages/runs/stage_1.json`、`runs/index.json`、`data/roster/pool_12.json`、`data/roster/reserve.json` | B1 / B4 |
| 数据（改） | `data/balance/economy.json`（B3 删 `wins_to_clear`）、`data/leaders/*.json`（C1） | 见对应步 |
| 代码（新） | `sim/stage_tables.gd`、`sim/roster_catalog.gd`、`sim/stage_schema.gd`、`sim/leader_runtime.gd`、`scripts/validate_stage_data.gd`、`scripts/stage_tool.py` | B1/B2/B4/C2 |
| 代码（改） | `sim/run_loop.gd`（读 stage、`_round_cap`、roster、leader 阶段）、`sim/stage_catalog.gd`（`load_run_stage` / `load_stage_index`）、`sim/run_snapshot.gd`（`wins_to_clear`、`leader_stage_index`）、`sim/run_memory.gd`（`apply_leader_battle_passives` 改走 LeaderRuntime）、`scripts/balance_probe.gd`（`--stage=` / `--leader=`） | 按步 |
| 视图（改） | `view/hud_bar.gd:195`、`view/run_demo_copy.gd:103,117`（改读 snapshot 的 `wins_to_clear`）；`view/leader_screen.gd`（阶段文案，C6） | 不让 view 继续读全局 `RunEconomy.wins_to_clear()` |
| 测试（改） | `tests/unit/test_stage_tables.gd`（读 `stage_1.json`）、`tests/unit/test_balance_tables.gd:83`（删 `wins_to_clear == WINS_TO_CLEAR`）、`tests/unit/test_lean_run_loop.gd`（`LEAN_IDS` 改读 `lean_unit_ids()`）、`tests/unit/test_leaders_v1.gd`（加 schema 断言）、`tests/unit/test_pool_wire.gd:43,135,148`、`scripts/capture_pool_wire.gd:117`（`apply_stage_tables` 兼容保留，或改新 API） | 同 PR 改，不带红 |
| 测试（新） | `tests/unit/test_stage_data_valid.gd`、`tests/unit/test_roster_pool.gd`、`tests/unit/test_leader_stages.gd`、`tests/unit/test_balance_baseline.gd`、`tests/tools/test_stage_tool.py` | — |
| 文档（改） | `data/stages/README.md`、`data/balance/README.md`（权重段落）、`data/units/README.md`（24/备用池表）、`data/leaders/README.md`（阶段表）、`docs/ARCHITECTURE.md`（新文件与钩子） | 与代码同 PR |
| CI（改） | `.github/workflows/ci.yml`：test job 加 `validate_stage_data.gd` 与 `unittest discover -s tests/tools` | B5 |
