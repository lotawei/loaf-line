# 处世哲学技能线 · 拍子制落地设计

> 范围：龙伟提出的 12 个「中国传统哲学 / 职场黑色幽默」技能 + 3 个新羁绊（老油条 / 天命人 / 躺平学），翻译成《趴趴战线》真实拍子制战斗系统的可执行数值表，并给出 6 + 6 + 12 只新棋子的批次分配与 M2 扩池顺序。
> **状态（2026-12-16）**：首批 6 只 + 3 羁绊已实装进 12 只商店池；第二批 / 第三批尚未开工（24 只稀有度比例与分池见 `docs/design/m2-roster-stages-leaders.md`）。
> 基线：`main` @ `9554df7`（579/579 绿）。本文写于落地前，保留作设计依据；落地时按 `AGENTS.md`：先失败测试、再最小实现、测 + lint 全绿才开 PR；规则只进 `sim/`，文案/表现只进 `view/`，内容只进 `data/`。

---

## 0. 先对齐本作真实系统（以下每条都读过代码，不是假设）

| 维度 | 真实规则 | 代码出处 |
| --- | --- | --- |
| 时间 | 没有「秒 / 攻速」。一次 `tick` = 一只棋的 1 次行动机会 = **1 拍**。`_rebuild_queue` 按 `前左→前右→后左→后中→后右`，每格依次排玩家、敌人各一次 → **一轮 10 拍**，每只棋一轮动 1 次 | `sim/battle.gd:245-249`、`sim/board.gd:42-51` |
| 棋盘 | 5 格：前排 2、后排 3；`mid` 只是布阵偏好，不是第三排。**无战斗中位移/换位** | `sim/board.gd`、`docs/ARCHITECTURE.md` |
| 伤害管线 | `_apply_damage` → 技能 `reduce_incoming`（拖鞋/雨衣）→ `habits.before_damage`（湿毛减伤、减伤状态、护盾吸收、毛团挡伤、毛墙分摊）→ 前排 `redirect_hit` 吸伤 → `_deal_direct`。`_deal_direct` 直接扣血、**不吃护盾/减伤**（现成的事实「真伤害」） | `sim/battle.gd:399-536` |
| 输出 | 只有 `atk` 一个攻击属性；没有防御/法强/暴击/命中/闪避/法力。普攻伤害 = `atk + stretch(+1)`；技能伤害由 `_amount` 读 `atk` 或固定 `amount` | `sim/battle.gd:282-311`、`sim/skill_runtime.gd:817-822` |
| 状态 | `drowsy` / `hesitate`：轮到行动时消耗 1 拍并**跳过本次行动**；`play_dead` / `hidden` / `slipper` / `bath`：自己行动时 tick 或消耗一次行动；`towel_cover` 在 `_mark_acted` 直接清掉（按「到下次行动」计，不按 beats 递减）；`wet` / `raincoat` / `miss_prone` / `lured` / `nap_blanket` 为普通状态 | `sim/combatant.gd:124-170`、`sim/battle.gd:127-163` |
| 不可选 | `is_untargetable()` = 装死 / 阵亡 / 藏起 / 拖鞋；不可选只影响单体选目标，横排效果（哈欠 3 星、合唱 3 星）只判 `is_alive`，仍可命中 | `sim/combatant.gd:120-122`、`sim/battle.gd:587-623` |
| 技能触发 | 现有 `trigger`：`after_basic_attack` / `on_lethal` / `on_battle_start_or_ally_hurt` / `on_front_ally_hit` / `as_action` / `on_battle_start` / `on_hit_taken`（`on_hit_taken` 每次受击都触发，减伤在 `reduce_incoming`）。通用 `effect` 名单见 `sim/skill_runtime.gd:370-467` | `data/skills/README.md`、`sim/skill_runtime.gd` |
| 饰品 | **每只棋最多 1 件**（`MAX_ITEMS_PER_UNIT = 1`，单 `item_id` 槽）。没有「多装备」 | `sim/run_loop.gd:28` |
| 召唤物 / 阵营 | 没有可成目标的召唤物/野怪（毛线球、面包屑只是 `_tokens`，不是单位）；没有嘲讽技能，只有己方集火 `focus`（`mark_focus`）与敌方诱导 `lured`（`lure_enemies_with_habit`）；**不存在战斗内阵营切换** | `sim/habit_runtime.gd:639-641`、`sim/battle.gd:569-584` |
| 随机 | `Battle` 是**纯确定性**，没有 RNG 实例；只有 `RunLoop` 商店用 `_rng`。战斗内「概率」必须换成确定性写法，或新建 RNG 系统 | `sim/battle.gd:1-34` |
| 羁绊 | 6 条习性 `nap / glutton / fluffy / soggy / lively / playdead`，2/4 或 2/3 档，**按不重复 `unit_id` 计数**；效果按 `habit_id` 通用扫描 `has_effect/effect_param`；**阈值效果改行为与演出，不加攻击百分比** | `sim/habit_runtime.gd:40-107`、`data/habits/` |
| 经济/稀有度 | `common 1 金 / uncommon 2 金 / rare 3 金`；`data/units` 已有 24 只数据（8/8/8），商店 lean 池只开 6 只 common；星倍率 1 / 1.9 / 4.2；单场 90 拍上限，打满按剩余血量判 | `data/balance/*.json`、`sim/run_loop.gd:42-48`、`data/stages/` |

### 0.1 拍子制换算表（本文所有「秒」一律按此折成拍）

> 1 拍 = 1 次行动机会 ≈ 1.5 秒体感；持续拍数写进 `apply_status` / 状态字段，按**承载单位自己的行动** tick（与现有 `drowsy` / `play_dead` / `hidden` 一致），写了「目标行动」的按目标行动计。

| 原设说法 | 拍子制写法 | 备注 |
| --- | --- | --- |
| 2.5 秒 | **1 拍** | 目标下一次行动跳过 |
| 4 秒 | **2 拍** | 覆盖 2 次自己的行动机会 |
| 5 秒 | **2 拍** | 覆盖完整一轮的约 2 次行动 |
| 8 秒 | **3 拍** | 全场 30 拍记账窗口 |
| 第 9 秒 | **第 4 拍结算** | 3 拍窗口后的下一个全局 beat |
| 「每秒」 | **每拍**（承载单位每次行动 / 目标每次行动） | 逐拍结算的 dot 写「每目标行动」 |
| 攻速归零 | **跳过 1 拍行动**（`drowsy` 或 `hesitate` 1） | 没有攻速属性 |
| 20% / 80% 减伤 | **固定减伤 1 点**（落在 1~4 点伤害的环境里） | 无百分比减伤管线 |
| 法力 | **护盾 1**（本作唯一资源型缓冲） | 无法力系统 |
| 位移两格 | **取消**（无战斗中位移；用 +1 护盾/额外效果补偿） | 见技能 10 |
| 多装备 / 召唤物 / 野怪 / 叛变换边 | **分别按 1 饰品 / 不适用 / 新系统处理** | 见技能 5、9、8 |

---

## 1. 总览：设计原则

1. **萌系 + 处世哲学**：规则短、可读、有画面；黑色幽默只放在讽句和气泡里，规则层保持轻松不阴间（自残类必须「不致死、有保底」）。
2. **拍子制语言**：所有文案与数值用「拍 / 护盾 / 减伤 / 跳过行动 / 真伤（绕过护盾减伤）」表达；禁止出现「秒 / 攻速 / 法力 / 暴击 / 闪避率 / 位移 / 装备数」等本作不存在的词。图鉴讽句允许保留原味，但**规则正文必须写成拍子制版本**。
3. **随机有保底、可读**：`sim/` 没有战斗 RNG，因此 12 个技能全部给出**确定性版本**：唯一最高、交替、周期轮转（每 5 次取 2）、保底计数（连续 2 次未触发则第 3 次必触发）、固定散列 + 不连续同目标保护。若要做「真概率」，单独列出 RNG 系统代价。
4. **不引入新核心系统，除非必需且标出代价**：只有 3 个技能真正碰到本作没有的维度（暴击、换边、命中闪避），各自给「最小可行替代（不新增系统 / 只加小改）」与「完整版要改什么」两档。其余 9 个用现有 trigger/状态/伤害管线的小扩展完成。
5. **数据驱动、通用效果**：不改 `if unit_id == ...` 的分支。新效果落 `sim/skill_runtime.gd` / `sim/habit_runtime.gd` 的通用 effect 分支，新钩子落 `sim/battle.gd`，新羁绊落 `data/habits/*.json`，新棋子落 `data/units/*.json`。
6. **单棋预算**：每只新棋 = 1 技能 + 1 哲学羁绊 + 1 旧习性（data 允许双标签；现有 24 只中有 18 只双标签，故不破规则）。技能强度不叠加百分比攻击成长；羁绊沿用「改行为与演出、给固定 1 点级收益」的口径，不做攻击百分比。
7. **表现层同步**：新效果一律走事件（`skill` / `status_applied` / `heal` / `hit` / `cancel` / `skip`，新增 `status_immune`、`hp_shift`、`link` 等），`view/` 只消费事件，不预测规则；`SkillInfoCopy` 的 `_effect_phrase` 与 `HABIT_TIER2` 同步补文案，否则商店/图鉴会显示原始 effect type。

### 1.1 难度口径与统计（12 技能）

| 档位 | 定义 | 数量 | 技能 |
| --- | --- | --- | --- |
| **直接可做** | 只需在 `SkillRuntime._apply_effect` 加 1 个通用 effect 分支（或纯 JSON），复用现有 trigger / 字段，**不动 `Battle` 主流程** | **1** | 10 知行合一 |
| **需小改** | 要在 `Battle` / `Combatant` / `HabitRuntime` 增 1 个钩子、状态字段或 1 处目标/伤害判定（仍是确定性、无新玩法维度） | **8** | 1 过犹不及、2 和光同尘、3 端水大师、4 天道好轮回、5 德不配位、7 无为而治、9 大智若愚、11 习得性无助 |
| **需新系统** | 要引入本作没有的玩法维度；另给最小可行替代 | **3** | 6 福祸相依（暴击/概率）、8 上善若水（叛变换边）、12 难得糊涂（命中/闪避） |

---

## 2. 三个新羁绊（老油条 / 天命人 / 躺平学）

### 2.1 数据位置与规则

- **放哪**：与现有 6 条习性同目录、同格式，新增 `data/habits/laoyoutiao.json`、`data/habits/tianmingren.json`、`data/habits/tangpingxue.json`。`UnitCatalog._load_json_dir` 自动加载，`HabitRuntime.recompute` 自动按不重复 `unit_id` 计数，`has_effect/effect_param` 自动扫描，**不需要改计数逻辑**；只需给 3 个新 effect 写 `habit_runtime.gd` 通用解释 + 在 `Battle` 的现有钩子里接入（见 2.3）。
- **与现有习性关系**：**运行期不互斥**。`habits` 数组里标签共存、两边都计数；约定（建议加一条数据校验测试）：新棋 = 1 条旧习性 + 1 条哲学羁绊；同一只不允许带两条哲学羁绊（带了会两边都计数，破坏构筑取舍）。旧 6 条习性的阈值/效果不动。
- **计数**：按「不重复单位」——场上两只同名水豚只贡献 1 点天命人；星数不额外加点。每批新棋按 1/3 分摊羁绊，6 只一批时每条羁绊 2 只；三批后每条羁绊 8 只，2 档好凑、4 档需要认真换人。
- **档位**：老油条、天命人 2 / 4 档；躺平学 2 / 3 档（躺平触发频率高，高档门槛压低，跟 soggy/glutton/playdead 一致）。
- **测试与文档同步**：`tests/unit/test_habit_catalog.gd` 现在断言 `habit_ids().size() == 6` 且六条阈值精确相等 → 加 3 条后会红，需要改成 9 条并补三条阈值断言（预期内改动，列在 M2 步骤里）；`data/habits/README.md` 表同步加 3 行；`view/skill_info_copy.gd` 的 `HABIT_TIER2` 补 3 条中文（否则回退成原始 effect type）。

### 2.2 三条羁绊数值表

| 羁绊 | 档 | 名称 | 效果（拍子制） | 数值 | effect type | 接入钩子 |
| --- | --- | --- | --- | --- | --- | --- |
| **老油条** `laoyoutiao` | 2 | 脸皮厚 | 每只老油条单位每场前 2 次受到伤害时各 **−1 伤害**（在护盾吸收之前减，可减到 0） | `charges: 2, damage_reduce: 1` | `thick_skin_first_hits` | `HabitRuntime.before_damage`（现有） |
| 老油条 | 4 | 甩锅 | 老油条单位**受击后**，若攻击者仍存活，攻击者下一次行动**犹豫 1 拍**（跳过下一次行动）；同一攻击者 2 拍冷却，每拍只触发一次 | `hesitate_beats: 1, cooldown_beats: 2` | `pass_buck_on_hit` | `HabitRuntime.on_hit_resolved`（现有）+ 每单位 `last_beat` 冷却字段 |
| **天命人** `tianmingren` | 2 | 命硬 | 每只天命人单位每场第一次受到致命伤害时**不死**：保留 1 点生命，不进入装死、不跳过行动（消耗该单位一次免死） | `survive_hp: 1, once_per_unit: true` | `death_cheat_once` | `Battle._deal_direct` 在 `new_hp <= 0` 分支前调 `_habits.try_cheat_death(target)`（**需小改**，1 个钩子） |
| 天命人 | 4 | 大难不死必有后福 | 当任意天命人触发「命硬」时：该单位获得 1 次「伸懒腰」（复用 `_mark_stretch_ready()`，下次攻击 +1 伤害），其相邻天命人各 +1 护盾；每场全队仅触发 1 次 | `shield: 1, stretch: true, once_per_battle: true` | `blessing_after_cheat` | 同上免死钩子内连带处理 |
| **躺平学** `tangpingxue` | 2 | 越躺越硬 | 每只躺平学单位每次**跳过行动**（原因：`drowsy` / `hesitate` / `play_dead` / `slipper` / 无为而治 `wuwei_lay`；不含 `hide`）时，自身 +1 护盾；每单位每场最多 3 次 | `shield: 1, max_triggers: 3` | `lay_flat_shield` | `Battle._skip` 或 `Combatant.consume_status_for_action` 后调 `_habits.on_unit_skipped(actor, reason)`（**需小改**，1 个钩子） |
| 躺平学 | 3 | 躺赢 | 触发「跳过行动」时，额外对**敌方前排 2 格**各造成 1 点真伤（走 `_deal_direct`，无视护盾/减伤）；每单位每场最多 2 次 | `damage: 1, max_triggers: 2` | `lay_flat_front_damage` | 同 `on_unit_skipped` 钩子 |

> 档位语义按现有代码是**累计**：3 档同时包含 2 档效果（`has_effect/effect_param` 会扫 `count <= active_tier` 的所有档）。三档合计 2 真伤/单位/场，90 拍上限内可控。

### 2.3 数据样例（直接照抄结构）

```json
{
  "id": "laoyoutiao",
  "name": "老油条",
  "habit": "laoyoutiao",
  "tiers": [
    { "count": 2, "effects": [{ "type": "thick_skin_first_hits", "charges": 2, "damage_reduce": 1 }] },
    { "count": 4, "effects": [{ "type": "pass_buck_on_hit", "hesitate_beats": 1, "cooldown_beats": 2 }] }
  ]
}
```

```json
{
  "id": "tianmingren",
  "name": "天命人",
  "habit": "tianmingren",
  "tiers": [
    { "count": 2, "effects": [{ "type": "death_cheat_once", "survive_hp": 1 }] },
    { "count": 4, "effects": [{ "type": "blessing_after_cheat", "shield": 1, "stretch": true, "once_per_battle": true }] }
  ]
}
```

```json
{
  "id": "tangpingxue",
  "name": "躺平学",
  "habit": "tangpingxue",
  "tiers": [
    { "count": 2, "effects": [{ "type": "lay_flat_shield", "shield": 1, "max_triggers": 3 }] },
    { "count": 3, "effects": [{ "type": "lay_flat_front_damage", "damage": 1, "max_triggers": 2 }] }
  ]
}
```

### 2.4 与现有习性的联动 / 边界

- **老油条 2 档**与 `soggy` 3 档 `wet_fur_cushion`、泡澡/浴巾减伤在 `before_damage` 是**累加减**（顺序：技能减伤 → 老油条减伤 → 湿毛缓冲 → 泡澡类减伤 → 护盾吸收…），可叠到 0 伤害；必须保证 `remaining <= 0` 时仍走现有 `on_hit_resolved(attacker, target, 0, false)` 分支，且老油条次数只在实际 incoming > 0 且目标带标签时扣。
- **老油条 4 档** 的 `hesitate 1` 与 `drowsy` 同属「跳过行动」，`apply_status` 取 `max` 不叠加；对多段技能同一次受击只触发一次（按 `on_hit_resolved` 调用一次结算）；DoT/真伤不触发（`_deal_direct` 需带 `no_habit_triggers` 标记，见技能 4/5）。
- **天命人 2 档**与 `playdead` 习性 / 装死技能可叠成「双命」：免死优先消耗、装死保留（**这是设计内的强联动，必须是每场每单位一次，避免无限命**），平衡上 2 档只值 1 次免死、不额外回血。
- **躺平学 2 档**与午睡 2 档（行动后哈欠→对面 drowsy）不冲突；与 `bath`（跳 1 拍但不算 control）暂不纳入跳过集合，避免泡澡技能白嫖护盾；`play_dead` 触发第一次跳拍即 +1 护盾，复活后每次仍只按「跳过的那几拍」各计一次、受 `max_triggers: 3` 封顶。
- 三条新羁绊 **不新增 combo**；现有 8 个 combo 判定不受影响（`data/combos` 不改）。

---

## 3. 12 个技能逐条落地表

### 3.0 速查

| # | 技能 | 类型 | 难度 | 需要的新钩子/状态 |
| --- | --- | --- | --- | --- |
| 1 | 过犹不及 | 被动 | 需小改 | 伤害记账 + `on_damage_settled` + `over_work`/`over_hit` |
| 2 | 和光同尘 | 主动 | 需小改 | `as_action` effect `blend_in` + `blend` 状态（不可选） |
| 3 | 端水大师 | 光环 | 需小改 | 开场 `link_water` + `_links` 表 + 平摊伤害/治疗 |
| 4 | 天道好轮回 | 被动 | 需小改 | 全局 `on_beat_tick` + `karma_debt` + 真伤标记 |
| 5 | 德不配位 | 主动 | 需小改 | `curse_envy` + `envy_curse` 目标行动 tick |
| 6 | 福祸相依 | 被动 | **需新系统**（暴击）；最小替代需小改 | `fortune` 交替计数 + 受击前加盾/加伤 |
| 7 | 无为而治 | 主动 | 需小改 | `lay_flat` + `wuwei_lay` 跳过/减伤/邻友护盾 |
| 8 | 上善若水 | 被动 | **需新系统**（换边）；最小替代需小改 | 完整版换边系统；替代版 `enlighten` |
| 9 | 大智若愚 | 被动 | 需小改 | `apply_status` 免疫 + 目标选择分支 + 确定性散列 |
| 10 | 知行合一 | 主动 | **直接可做** | `as_action` effect `sacrifice_shield`（+1 个表现事件） |
| 11 | 习得性无助 | 光环 | 需小改 | `note_attack_resolved`（带 beat）+ `fail_streak` |
| 12 | 难得糊涂 | 被动 | **需新系统**（命中/闪避）；最小替代需小改 | 完整版命中判定；替代版 5 取 2 周期轮转 |

---

### 1）过犹不及

| 项 | 内容 |
| --- | --- |
| 讽句 | 「全组最拼的那个，先被优化——枪打出头鸟，卷王先被 HR 约谈。」 |
| 类型 | 被动 |
| 原设 | 输出或承伤全场最高 → 攻防 −30%，持续到不再第一 |
| 拍子制机制 | 全场累计面板记账：`Battle._ledger[side][slot] = {dealt, taken}`；`_deal_direct` 每次实际结算后落账（`dealt += 实际造成伤害`，`taken += 本次原始 incoming`，护盾/减伤挡掉的部分仍计入承伤，读起来就是「你被打了多少」），并广播新钩子 `on_damage_settled`。每次落账后重算：存活单位 ≥2 时，若某单位 `dealt` 为全场**唯一最大** → 挂状态 `over_work`；若 `taken` 为全场**唯一最大** → 挂 `over_hit`；两者可同时。此后其余伤害立即生效：`over_work` 使造成伤害 ×0.7（`max(1, floor(dmg*0.7))`）；`over_hit` 使原始 incoming ×1.3（`ceil(dmg*1.3)`，在 `reduce_incoming` 之前）。每次 `on_damage_settled` 重判，不再第一即 `clear_status`。战斗前 1 拍不判定（避免开局就吃 debuff）；单位阵亡退出比较。 |
| 数值 | 输出第一：造成伤害 ×0.7；承伤第一：受到伤害 ×1.3；并列第一不触发；唯一最高且存活 ≥2 |
| 状态与拍数 | `over_work` / `over_hit`：无固定拍数，按事件复核，直到不再第一；不写 `atk` 基础值 |
| 触发 / 钩子 | 新增 `Battle._on_damage_settled` 回调（`_deal_direct` 末尾调用）；`Combatant` 新增 2 个计数与 2 个状态 |
| UI | 气泡「枪打出头鸟…」；头顶汗滴 + 「卷」小图标；跳字缩小 20% 变灰；面板小旗标 |
| 边界 / 防循环 | 唯一最高才触发（双高都免）；存活 <2 不判；修正值只乘在当前伤害上、不回写 `atk/max_hp`，且修正后的伤害**不再**用于判定（记账用未修正/原始值）；自残抽取（技能 10）与 DoT 真伤不记入 `dealt/taken`（标记 `no_ledger`）；护盾吸收按 incoming 记承伤；死亡清账 |
| 难度与依赖 | 需小改。依赖：新钩子 `on_damage_settled` + `Combatant` 记账字段；无防御属性，故「防 −30%」译成承伤 +30% |

### 2）和光同尘

| 项 | 内容 |
| --- | --- |
| 讽句 | 「别问我意见，我跟大家一样就行——你和，我也和。」 |
| 类型 | 主动 |
| 原设 | 全属性变为全场存活平均值取整，5 秒，期间不可被选为目标 |
| 拍子制机制 | `as_action` 新 effect `blend_in`。结算：取全场存活（敌我双方，含自己）的当前 `atk` 之和 ÷ 存活数，`floor` 取整、下限 1；保存自己的原 `atk`，运行时 `atk` 改为平均值（不改 `data/units` 与星级，战后随 `Combatant` 销毁）；同时进入状态 `blend` **2 拍**。`blend` 期间：`is_untargetable()` 为真 → 单体普攻、`_select_attack_target`、`focus`、`lured`、单体技能选择都跳过它；**横排/全体效果仍可命中**（明确写进技能正文：不可被选 ≠ 无敌）；自己仍照常行动。2 拍（自己的行动 tick）结束后恢复原 `atk`。 |
| 数值 | `atk = max(1, floor(Σatk存活 / 存活数))`，持续 2 拍；`blend` 期间不可被单体选中；仅 1 只存活时不改 atk，改为自己 +1 护盾（不空过这拍） |
| 状态与拍数 | `blend` 2 拍（半透明剪影）；保存 `_blend_orig_atk` |
| 触发 / 钩子 | `as_action`（现成）；`_apply_effect` 新分支；`Combatant.is_untargetable()` 加 `blend`；`_resolve_actor_turn` 里对 `blend` 的 tick（或复用自定义状态计数）；`_damage_reduce` 顺序无关 |
| UI | 气泡「都行，平均挺好」；半透明淡入 + 涟漪；跳字 `攻→N`；图标：荷花/平均符号 |
| 边界 / 防循环 | 不平均 `max_hp`（原设「全属性」的最小替代）：动态改 `max_hp` 会溢出当前 hp、破坏 90 拍超时按 `hp_total` 判胜与星级/存档数据；若坚持全属性平均需新增 `_temp_max_hp`、按比例重算 hp、同步结算与 3 星数据（代价明确，暂不做）。平均只读当前运行时 `atk`（含 stretch 未消费的 +1 先平均、命中时再 +1）；与 `over_work` 叠加顺序：先平均，再 ×0.7；`blend` 到期恢复原值而不是恢复「平均值」 |
| 难度与依赖 | 需小改（1 个 effect + 1 个 status 字段 + 1 个不可选分支） |

### 3）端水大师

| 项 | 内容 |
| --- | --- |
| 讽句 | 「一碗水端平：你的伤我替你疼一半，你的药我也替你喝一半。」 |
| 类型 | 光环（开场触发，整场存在） |
| 原设 | 开场链接我方血量最高 / 最低，平摊受伤与治疗 |
| 拍子制机制 | `on_battle_start` 新 effect `link_water`：取己方存活单位中 `hp` 最高与最低的两只；必须是**两只不同单位**（全员同血、或己方存活仅 1 只 → 不链接）；并列按 `turn_order` 靠前优先。写入 `Battle._links`（双向 slot 伙伴），发 `link` 事件。之后：① **伤害**：`_apply_damage` 在 `before_damage` 之后、`_deal_direct` 之前把最终伤害 50/50 平摊：主目标 `ceil(dmg/2)`、伙伴 `floor(dmg/2)`；两半都走 `_deal_direct`（各自吃护盾/减伤/受击状态），带 `link_split=true` 防止二次平摊；② **治疗**：所有 `heal()` 调用收敛到 `Battle._heal_unit(target, amount, source)` 单一入口后再 50/50 平摊（主目标 `ceil`、伙伴 `floor`），带 `no_relink` 防递归；③ 任一方阵亡 / 进入装死 / 隐藏 → 链接立即永久解除（发 `link_broken` 事件，不再重连）。 |
| 数值 | 伤害与治疗均 50/50 平摊（奇数主目标拿 ceil / 余数）；每场仅 1 对链接 |
| 状态与拍数 | `water_link`（隐性无拍数，保存在 `Battle._links`） |
| 触发 / 钩子 | `on_battle_start`（现成）；`_apply_damage` 平摊分支；**治疗入口收敛**：`SkillRuntime._heal_unit`、`HabitRuntime._steal_snack/_share_treat_on_faint/_heal_*`、`ComboRuntime._check_treat_party`、`Battle._do_heal_lowest_ally` 等所有 `heal()` 调用点（落地前 `grep -rn "\.heal(" sim/` 清点）；需同步改单测期望 |
| UI | 开场气泡「一碗水端平」；两棋之间一条细水滴连线；受伤/治疗跳字显示两段 `-1/-1`、`+1/+1`；图标：小天平 |
| 边界 / 防循环 | 深度守卫：一次伤害/治疗只平摊一层，平摊出的半额不再触发链接；链接方装死/隐藏期间视为断开（不参与平摊）；不链接自己；平摊后单边可致死（两边独立结算）；`blend` 不可选不影响平摊（平摊不是选目标）；平摊伤害不改变 `过犹不及` 记账口径（按各自实际 incoming 记）；治疗量为 0 不分 |
| 难度与依赖 | 需小改（新增链接表 + 伤害入口 1 处分支；**主要工作量在治疗调用点收敛**，会触及现有测试，必须先写失败测试锁定行为） |

### 4）天道好轮回

| 项 | 内容 |
| --- | --- |
| 讽句 | 「出来混，总要还的：8 秒前的账，第 9 秒连本带利。」 |
| 类型 | 被动 |
| 原设 | 记录前 8 秒受伤，第 9 秒 120% 真伤随机砸敌方输出最高 |
| 拍子制机制 | 战斗第 1 拍起登记 `karma_debt = 0`：前 **3 拍**（全场 beat 1~3）内，本单位每次在 `_deal_direct` 承伤就把本次**原始 incoming** 累进 `karma_debt`（含被护盾/减伤挡掉的部分，读感最强）；第 **4 拍**（`on_beat_tick`）结算一次：在敌方存活单位中取 `atk` 最高者（并列取 `turn_order` 靠前；「随机」改为确定性选最高，不引入 RNG），造成 `floor(karma_debt × 1.2)` 点真伤（下限 1），**平衡帽**：单次不超过目标 `max_hp` 的 50%（`ceil(max_hp*0.5)`，至少 1），走 `_deal_direct(..., true_damage=true)`，无视护盾/减伤，不参与端水大师平摊、不触发受击/反伤、不记入过犹不及。每场仅一次，结算后清零。双方都有此技能时按 `PLAYER`→`ENEMY`、槽位 0→4 的固定顺序依次结算（先结算者若击杀目标，对方账本作废）。 |
| 数值 | 窗口 3 拍；第 4 拍结算；倍率 120%；目标 = 敌方存活 atk 最高；上限 = 目标最大生命 50%（向上取整，至少 1）；下限 1 |
| 状态与拍数 | `karma_debt`（整数，无 status 拍数）；`on_beat_tick` 全局 beat 广播 |
| 触发 / 钩子 | 新增 `Battle.step()` 在 `_beat += 1` 后调用 `_skills.on_beat_tick(_beat)`（新钩子，小改）；`Combatant` 新增 `karma_debt / karma_fired`；`_deal_direct` 新增 `true_damage / no_ledger` 参数 |
| UI | 窗口内每次受伤在小算盘图标旁弹 `+2 债`；第 4 拍红字「还债 −N」+ 轮盘/闪电特效；图标：小算盘/轮回环 |
| 边界 / 防循环 | 窗口内无承伤（debt=0）→ 不结算、不空砸 1 点；无敌方存活 / 本单位窗口内阵亡 → 不结算；真伤不带任何记账与触发（防止与端水/过犹/受击连锁）；只判一次；90 拍上限下最多一次；目标并列与结算顺序固定保证同 seed 同事件序列 |
| 难度与依赖 | 需小改（1 个全局 beat 钩子 + 记账字段 + 真伤标记） |

### 5）德不配位

| 项 | 内容 |
| --- | --- |
| 讽句 | 「你带的东西最多？那你一定德不配位——我帮你掉点血。」 |
| 类型 | 主动 |
| 原设 | 诅咒装备最多的敌人，每件装备每秒掉 4% 最大生命，15% 攻击时自晕 1 秒 |
| 拍子制机制 | 本作每只最多 1 件饰品（`MAX_ITEMS_PER_UNIT=1`），选目标改为：敌方存活中 `item_id() != ""` 者，并列取 `atk` 最高 → 槽位靠前；**无人带饰品**时降级选敌方 `atk` 最高（不空放）。`as_action` 新 effect `curse_envy` 给目标挂 `envy_curse`，持续 **3 个目标行动**：目标每次行动开始先掉血 `max(1, floor(max_hp × 0.06))`（带饰品目标；1 件按 1 件计，6% ≈ 原 4%/秒 按拍折算；无饰品的降级目标用 4%），走 `_deal_direct`（真伤，不吃护盾/减伤、不触发受击）；第 2 次行动开始时额外施加 `hesitate 1`（该次行动直接跳过，作为原「15% 自晕 1 秒」的确定性保底版：每场每次诅咒必晕 1 拍）；第 3 次行动掉血后清除诅咒。目标装死期间暂停计数；目标阵亡立即清除；施放者阵亡不解除。 |
| 数值 | 带饰品目标：每目标行动掉 `max(1, floor(6% max_hp))`；第 2 次行动跳过 1 拍；共 3 次目标行动。降级目标：4% max_hp、同样第 2 次跳过 |
| 状态与拍数 | `envy_curse`（3 个目标行动，存 `beats=3` 但由目标行动 tick）；`hesitate 1` |
| 触发 / 钩子 | `as_action`（现成）+ `_apply_effect` 新分支；`Battle._resolve_actor_turn` 在行动开始处（`consume_status_for_action` 之前）处理 `envy_curse` tick（新状态字段，小改）；施加 `hesitate 1` 后本次行动被跳过 |
| UI | 气泡「德不配位，必有灾殃」；紫色跳字扣血；红眼/破饰品小图标；`impact_burst` 默认特效即可 |
| 边界 / 防循环 | 同目标只一层（重施刷新计数不叠层）；DoT 走 `_deal_direct(no_ledger=true)`；目标 play_dead 暂停计时（不浪费次数也不致死）；不要对 `blend` 不可选但未死的目标重定向（已选中仍生效，诅咒不依赖继续选目标）；无敌人存活时空过（与现有 `as_action` 行为一致）；饰品判定只需 `item_id() != ""`，不依赖多饰品字段 |
| 难度与依赖 | 需小改（1 个 effect + 1 个 status tick 分支 + 目标选择读 `item_id`） |

### 6）福祸相依

| 项 | 内容 |
| --- | --- |
| 讽句 | 「挨了重击别慌：要么白赚一管盾，要么当场多挨一半。」 |
| 类型 | 被动 |
| 原设 | 受暴击 50% 回双倍暴击伤害血，否则额外受 50% |
| 拍子制机制（完整版·需新系统） | 本作**没有暴击属性、没有命中/概率、Battle 无 RNG**。完整版需要：新增暴击维度（`data/units` / `data/balance/tuning.json` 的 `crit_chance / crit_mult → 1.5`）、`Battle._roll(stream, tag)` 确定性种子 RNG（`seed = run_seed ^ beat ^ attacker_uid`，保证同 seed 同回放）、暴击判定接在 `_perform_basic_attack` 与 `_deal_skill_damage`、暴击跳字/特效、敌阵数据、`balance_probe` 重测；且 50% 概率必须加保底（连续 2 次未触发则第 3 次必触发），否则违反「随机有保底」原则。**最小可行替代（推荐先上，只小改）**：把「暴击」换成可读的「重击」= 单次原始 incoming ≥ `ceil(max_hp × 0.4)` 且 ≥2；受击方维护交替计数 `fortune_parity`：第 1 次重击 = **福**，受击前先给自己加 `2 × 原始伤害` 的护盾（先挡本次，余量留存，等价「回 2 倍伤害」且不会出现「先被打死再回血」的边界）；第 2 次重击 = **祸**，本次原始伤害改为 `ceil(原始伤害 × 1.5)`；之后奇偶交替（每单位独立计数，可读、必中其一）。 |
| 数值 | 完整版：暴击率 50% + 保底（连 2 不中第 3 必中），回 2×暴击伤害 / 否则 +50%。最小替代：重击阈值 40% max_hp；福 = 受击前 +2×伤害护盾；祸 = 本次 +50%（向上取整）；交替 |
| 状态与拍数 | `fortune_parity` 计数（无拍数）；福的护盾走现有 `_shield`；图标：太极/福袋 |
| 触发 / 钩子 | 最小替代：`Battle._apply_damage` 入口先算 `原始 incoming` 判断重击 → 福加盾/祸改数（新 hook `modify_incoming` 1 处）；完整版另加 RNG + 暴击字段/文案/表现 |
| UI | 气泡「福兮祸所伏」；福：绿字 `福` + 护盾上浮；祸：红字 `祸` + 受击放大；图标太极 |
| 边界 / 防循环 | 重击按减伤前原始 incoming 判定（不看修正后）；祸的加伤不再触发重击判定；被护盾全挡也算受击（保留体验）；福的护盾在本次伤害前生效并参与本次吸收；每只独立计数；真伤是否算重击——算（真伤也是 incoming），但 DoT 走 `_deal_direct` 时需带 `is_dot` 不触发重击（避免德不配位/轮回白嫖） |
| 难度与依赖 | 需新系统（完整暴击）；最小替代需小改（重击定义 + 2 个伤害 hook 点） |

### 7）无为而治

| 项 | 内容 |
| --- | --- |
| 讽句 | 「领导不管事，团队反而更努力——因为他睡着了。」 |
| 类型 | 主动 |
| 原设 | 躺平 4 秒、停手、80% 减伤，每秒给周围友军 +15 法力 |
| 拍子制机制 | `as_action` 新 effect `lay_flat`：施放后进入 `wuwei_lay` **2 拍**。每次轮到自己：`_skip(actor, "lay_flat")`（跳过行动）并同时：① 自身本拍减伤 +1（在 `_damage_reduce()` 新增来源；原 80% 减伤在 1~4 点伤害环境的最小替代）；② 给相邻存活友军（`HabitRuntime.adjacent_slots`，与现有技能相邻一致）各 +1 护盾（原「每秒 +15 法力」→ 无法力系统，最小替代为每拍 +1 护盾，2 拍共 +2/人）。第 2 次跳过后状态结束；施放拍本身占 1 次行动（`as_action`），故循环为「动 1 + 躺 2」= 3 拍一周期。状态优先级：`play_dead` 优先（进装死清除 `wuwei_lay`）；`wuwei_lay` 优先于 `drowsy/hesitate` 消耗（不双重跳过）。 |
| 数值 | 2 拍躺平；每次受伤 −1（最低 0）；每拍相邻友军各 +1 护盾（合计每人 +2） |
| 状态与拍数 | `wuwei_lay` 2 拍（独立状态，**不要复用 `towel_cover`**：后者在 `_mark_acted` 直接清，语义不同） |
| 触发 / 钩子 | `as_action` + `_apply_effect` 新分支；`Battle._resolve_actor_turn` 仿 `bath` 的跳过/结束结构加分支；`Combatant._damage_reduce()` 加 `wuwei_lay` 来源 |
| UI | 气泡「别找我，我在悟」；打鼾 Zzz / 茶杯图标；每拍向相邻友军弹 +1 盾 ping；`heal_rise` 特效 |
| 边界 / 防循环 | 相邻友军为空时只自保；躺平期间被跳过，自然不会重复发动；护盾不设叠加上限但每 3 拍才发一轮，90 拍上限内可控（`balance_probe` 若过强→邻友护盾改「每场每人最多 2 次」）；减伤不入 `before_damage` 之外的新管线；护盾发放不触发受击/反伤；与午睡 2 档（行动后哈欠）不冲突，因为自己的行动被跳过不触发 `after_action`？注意 `_resolve_actor_turn` 跳过时不会调 `_habits.after_action`，所以躺平期间不会额外打哈欠（符合直觉，写进单测） |
| 难度与依赖 | 需小改（1 个 effect + 行动循环 1 个分支 + 减伤新来源） |

### 8）上善若水

| 项 | 内容 |
| --- | --- |
| 讽句 | 「队友倒了一半，它突然悟了——先跳槽到对面，8 秒后带着年终奖回来。」 |
| 类型 | 被动 |
| 原设 | 友军阵亡过半，30% 悟道叛变敌方、回满血、8 秒后归队 |
| 拍子制机制（完整版·需新系统：换边） | 原设要**战斗中换阵营**，本作 `Battle._lines[side][slot]`、`_rebuild_queue`（固定 side+slot 队列）、`_check_finished`/`_alive_count`/`hp_total`、`_select_attack_target`/`_on_ally_hurt`、`HabitRuntime.recompute` 按 side 计数、表现层事件 side、测试基建都把 side 当常量。完整版要改：① 队列改按 `piece_uid` 或换边后立即 `_rebuild_queue` 并处理槽位冲突（5 格满）；② 阵亡/存活判定与胜利条件（换边瞬间可能让某方 0 存活，需延迟到换边结算后判）；③ 羁绊计数重算（叛变者不再给原方计数、开始给敌方计数）；④ 归队落点：空槽优先 → 原位 → 换位；⑤ 30% 概率要保底（每场首次满足条件必触发，或连续 2 次不触发第 3 次必触发）；⑥ 表现层换边动画/事件归属、测试适配。改动面跨 5~6 个 sim 文件 + 事件契约，**不是小改**。**最小可行替代（推荐先上，只小改）「悟道」**：不换边。触发条件：己方存活数 ≤ 上阵数的一半（`floor(上阵/2)`，且上阵数 ≥2）且自己仍存活 → 每场一次：立刻回满血，进入 `enlighten` 2 拍（不可被单体选中，仿和光同尘），2 拍结束时对敌方前排 2 格各造成 1 点真伤（「普度众生」）并自回 1 血。原 30% 概率 → 确定性「每场满足即触发一次」（保底原则）。 |
| 数值 | 完整版：30%（保底）叛变，回满血，3 拍后归队。最小替代：上阵 ≥2 且存活 ≤ floor(上阵/2) 时触发一次；回满血；`enlighten` 2 拍不可选；结束敌方前排各 1 真伤 + 自回 1 |
| 状态与拍数 | 完整版 `turncoat`（换边状态，3 拍）；最小替代 `enlighten` 2 拍 |
| 触发 / 钩子 | 最小替代：`Battle._on_ally_hurt` / `_deal_direct` 阵亡结算后扫描己方存活（或 `habit_runtime.on_faint`）触发（新 hook `on_ally_faint_after`）；复用 `is_untargetable` 加 `enlighten`；`on_beat_tick` 或自身行动 tick 结束计时 |
| UI | 最小替代气泡「我悟了」；莲花/金光 + 佛光；完整版「水往低处流，我往对面走」+ 换边箭头 / 阵营色交换 |
| 边界 / 防循环 | 装死/隐藏单位不算可触发（阵亡结算统一扫描存活且未装死者）；`enlighten` 期间横排/全体效果仍可命中；不与 `blend` 共用字段；每场一次（防止反复回满拖满 90 拍）；触发回满血不重置过犹不及账本；`enlighten` 结束时若敌方已全灭则不结算真伤（战斗已结束）；最小替代也不改变 `HabitRuntime` 计数（不换边） |
| 难度与依赖 | 需新系统（完整版换边）；最小替代需小改（1 个触发扫描 + 1 个状态 + 1 次结算） |

### 9）大智若愚

| 项 | 内容 |
| --- | --- |
| 讽句 | 「看着什么都懂，打起来全凭缘分——而且你骂不动它。」 |
| 类型 | 被动 |
| 原设 | 免控免嘲，但攻击永远随机选最近任意单位（含召唤物 / 野怪） |
| 拍子制机制 | 本作没有召唤物/野怪，没有嘲讽技能（只有己方集火 `focus` 与敌方诱导 `lured`），也没有距离/最近概念。翻译：① **免控**：`Combatant.apply_status` 增加免疫检查——带 `fool_immunity` 的单位对 `drowsy / hesitate / lured / miss_prone` 不生效：不写入 `_statuses`、不发 `status_applied`，改发 `status_immune` 事件（UI 显示「免疫」）；不免疫 `wet / raincoat / towel_cover / nap_blanket`（保住 soggy 联动）。② **免嘲**：`Battle._select_attack_target(attacker_side, attacker)` 若 `attacker` 带 `fool_immunity` → 跳过 `_focus_target` 与 `lured` 分支（且不消费 `lured`）。③ **随机目标（确定性 + 可读保底）**：目标池 = 敌方全部存活且可被选中的单位（前 2 后 3，含后排；无召唤物）；取 `idx = (beat × 7 + attacker.slot × 3 + cursor) % pool.size()`，每次 `cursor += 1`；若算出目标与上一次相同且 `pool.size() > 1` → 顺延取下一只（保证不连续两次打同一只）。只影响普攻选目标，不改技能目标。 |
| 数值 | 免疫 `drowsy / hesitate / lured / miss_prone`；目标池 = 敌方全部可选中存活单位（≤5）；确定性散列 + 不连续同目标 |
| 状态与拍数 | `fool_immunity`（被动标记，无拍数）；`cursor` 每单位 1 个整数 |
| 触发 / 钩子 | `Combatant.apply_status` 免疫分支；`Battle._select_attack_target` 跳过 focus/lure 分支；`Combatant` 加 `fool_immunity` 与 `cursor` 字段 |
| UI | 气泡「随缘一打」；头顶问号/斗笠图标；被控时跳「免疫」；目标线随机乱跳（吃事件 `target_slot`，表现层不预测） |
| 边界 / 防循环 | 只改普攻目标，不改 `as_action` 技能与合击（`habit_join` 仍打其原目标）；pool 为空 → 不发生攻击（正常 `cancel: no_target`）；pool=1 → 必打该只；`focus/lured` 对己方其他单位仍生效；被免疫状态不入表，避免 `consume_status_for_action` 误减；免疫不阻止 `miss_prone` 由 AOE 行效果施加？`apply_status` 统一拦，故行效果也免疫（一致）；`beat` 由 `Battle._beat` 提供，确定性可复现 |
| 难度与依赖 | 需小改（`apply_status` 1 个分支 + 目标选择 1 个分支 + 散列函数） |

### 10）知行合一

| 项 | 内容 |
| --- | --- |
| 讽句 | 「道理我都懂，所以先拿你的血证明一下我的决心。」 |
| 类型 | 主动 |
| 原设 | 牺牲最近友军 30% 当前生命，套等量护盾，并反方向位移两格 |
| 拍子制机制 | `as_action` 新 effect `sacrifice_shield`。目标 = 最近友军（复用 `_nearest_ally`，按 `adjacent_slots` 顺序，过滤 `play_dead / hidden / 自己`；无合适友军 → 改为自身 +1 护盾，不空过）。抽取：`take = clamp(floor(ally.hp × 0.30), 1, max(0, ally.hp - 1))`；`take <= 0`（友军只剩 1 血）→ 改为自身 +1 护盾；否则 `ally.hp -= take`（**直接写 hp，不走伤害管线**：不触发受击/护盾/反伤/记账/平摊），施放者 `_add_shield(take + 1)`（+1 为取消「反方向位移两格」的补偿；本作无战斗中位移/换位/格子重排系统）。无新状态，护盾走现有 `_shield`。 |
| 数值 | 抽最近友军 30% 当前生命（向下取整，至少 1，且友军至少留 1 血）；自身护盾 = 抽取量 + 1；无友军/友军残血 → 自身 +1 护盾 |
| 状态与拍数 | 无（普通护盾，持续到被打掉） |
| 触发 / 钩子 | `as_action` + `_apply_effect` 新分支即可；额外发 1 个表现事件 `hp_shift`（side/slot/amount）让血条同步；`_apply_effect` 的「damaged_enemy」判定不受影响 |
| UI | 气泡「知行合一，说干就干」；红线从友军连到施放者 + 盾 ping；跳字 `友军 −N / 护盾 +N+1` |
| 边界 / 防循环 | 不抽死（保底 1 血）；抽取非伤害 → 不触发任何受击/反伤/端水平摊/过犹记账/装死；无友军或友军残血时自身 +1 护盾；不能对自己/装死/隐藏友军施放；`_nearest_ally` 需补 `hidden` 过滤（现只过滤 `play_dead`）；被抽血友军若已带护盾不影响；护盾可叠加（自限：每拍要抽队友血）；表现层若漏处理 `hp_shift` 血条会不同步 → 必须随技能同 PR 发事件 |
| 难度与依赖 | **直接可做**（1 个 effect 分支 + 1 个表现事件；不改 Battle 主流程） |

### 11）习得性无助

| 项 | 内容 |
| --- | --- |
| 讽句 | 「连续三次没打赢，它开始怀疑狗生——下一拍直接躺。」 |
| 类型 | 光环（可做成技能，也可做成躺平学 2/3 档效果；本文按技能设计，建议技能与羁绊二选一，不重复叠） |
| 原设 | 光环：敌方连续 3 次攻击未击杀 → 自我怀疑 2.5 秒，攻速归零 |
| 拍子制机制 | 按「攻击方阵营」维护 `fail_streak[side]`，以 `beat` 去重（同一 beat 的多段伤害/合击只算 1 次行动）：一次攻击行动结算后，若该行动未造成任何阵亡 → `fail_streak += 1`；若造成任一单位阵亡 → 重置为 0。达到 **3** → 对「发起第 3 次行动的单位」施加 `hesitate 1`（「攻速归零」= 跳过下一拍行动，现有 `hesitate` 语义直接跳过并 −1），清零该方 streak；同一单位 2 拍内不重复触发（防连控）。触发方 = 光环拥有者的敌方阵营。被闪避/打空算「攻击未击杀」；纯治疗/加盾行动不计；双方各有一条光环时各自独立计数。 |
| 数值 | 连续 3 次攻击未击杀 → 攻击者 `hesitate 1`（跳过 1 拍）；击杀重置；同一单位 2 拍冷却 |
| 状态与拍数 | `hesitate` 1 拍；`fail_streak` 计数（每方 1 个） |
| 触发 / 钩子 | 现有 `HabitRuntime.on_hit_resolved` 不带 beat → 需在 `Battle._deal_direct` 击杀分支与 `_deal_skill_damage` 后调用新钩子 `note_attack_resolved(attacker, beat, killed)`（**需小改**，签名扩展）；也可仿 `note_target_hit` 模式维护 streak；`on_faint` 里重置对应方 streak |
| UI | 气泡「我不行了…」；头顶阴影/「?」；跳字「自我怀疑」；图标：灰云 |
| 边界 / 防循环 | beat 去重防一次多段伤害计 3 次；击杀判定看本次行动是否产生 `faint`；治疗/辅助行动不计数；合击（lively）与主人同 beat 只计 1 次；`hesitate` 与 `drowsy` 取 max 不叠加；攻击者已阵亡不施加；只对光环拥有者的敌方生效；每 3 次循环可重复，但 2 拍冷却 + 90 拍上限防锁死；免费打空（miss_prone）算一次未击杀，可被玩家利用 → 属于玩法设计（克制高攻敌人），写进图鉴 |
| 难度与依赖 | 需小改（1 个带 beat 的行动结算钩子 + streak 字段；如果做成躺平学羁绊 effect 则复用 2.3 节钩子） |

### 12）难得糊涂

| 项 | 内容 |
| --- | --- |
| 讽句 | 「40% 闪避，40% 打偏——主打一个随缘，谁也别怪谁。」 |
| 类型 | 被动 |
| 原设 | 40% 闪避，但自己攻击也 40% 打偏 |
| 拍子制机制（完整版·需新系统：命中/闪避） | 本作无命中/闪避属性、无 RNG；现有 `miss_prone` 是「下一次出手整拍跳过」而非概率。完整版需：确定性 RNG（`Battle._roll(stream, tag)`，seed 来自 run seed/beat/uid）、`Battle._attack_hits(attacker, target)` 命中判定层（单体普攻与单体技能前）、闪避事件（扩展 `cancel/miss` 为 `avoided`）、表现层 miss/闪避跳字、暴击/命中字段进 `data`、`balance_probe` 重测；40% 必须带保底（每 5 次内必出 2 次或连 2 不触发第 3 必触发）。**最小可行替代（推荐先上，只小改）**：不引入 RNG，用**周期 5 取 2** 确定性轮转（精确 40%）：单位维护 `dodge_counter` 与 `whiff_counter`，每 5 次可被选中的**单体**受击中的第 2、第 4 次必闪避（跳过该次伤害，走 `avoided` 事件，不消耗对方行动/攻击计数）；每 5 次**普攻**中的第 2、第 4 次必打偏（本拍无伤害，走 `miss` 事件）。`as_action` 技能不判打偏；横排/全体/真伤 DoT 不闪；`miss_prone` 优先整拍跳过且不消耗自身 `whiff_counter`；闪避不扣盾/不触发受击效果；被闪避的攻击计入习得性无助「未击杀」，且不触发 `after_basic_attack`（算未命中）。 |
| 数值 | 单体受击每 5 次闪 2 次（40% 确定性轮转）；自身普攻每 5 次偏 2 次（40%）；闪避不受伤不触发受击效果；打偏消耗行动 |
| 状态与拍数 | `blur_counter`（2 个整数计数，无拍数）；图标：蚊香眼 |
| 触发 / 钩子 | 最小替代：`Battle._perform_basic_attack` 打偏分支 + `_apply_damage` 闪避分支（2 处，需小改）；完整版另加 RNG/命中判定/表现 |
| UI | 气泡「差不多就行」；闪避跳字「闪过」；打偏跳字「打偏」；图标蚊香眼/斗鸡眼 |
| 边界 / 防循环 | 只对单体攻击判定（群攻/横排必中，避免与现有群攻语义打架）；`as_action` 不判打偏；`miss_prone` 优先级高于打偏/闪避；真伤 DoT 必中；闪避判定在护盾/减伤之前（闪了不掉盾）；周期计数每场持久；对敌方同样生效（敌我同规则），确定性可复现（同 seed 同序列） |
| 难度与依赖 | 需新系统（完整命中/闪避）；最小替代需小改（2 个分支 + 2 个计数） |

---

## 4. 第一批落地棋子名单（6 只）

挑选标准：① 萌系辨识度高、物种避开已用 23 种；② 技能翻译成本低（全部来自「直接可做 / 需小改」，不碰 6/8/12 三个新系统）；③ 三条新羁绊各 2 只、旧习性顺手补位；④ 稀有度补齐 2 常见 / 2 少见 / 2 稀有，价格对应 1 / 2 / 3 金（`data/balance/economy.json` 的 `rarity_price`）。名字沿用现有「物种 + 两字意象」格式。

| id | 中文名 | 物种 | 气质一句话 | 定位 | 稀有度 / 价格 | 1★ hp / atk | 技能 | 习性（旧 + 新羁绊） | 立绘形象关键词 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `capybara_drift` | 水豚随波 | 水豚 | 「都行、可以、随便，平均值挺好」的佛系社畜 | 后排辅助 / 自保 | uncommon / **2 金** | 6 / 2 | **和光同尘**（主动，`blend_in`） | `nap` + `tianmingren` | 半眯眼泡在浅水盆里、头顶小荷叶、焦糖圆身、盆边漂小毛巾、蒸汽与睡泡 |
| `whale_float` | 鲸鱼浮浮 | 鲸鱼 | 往软垫上一摊：「公司倒了也不影响我喷水」 | 前排坦克 / 辅助 | rare / **3 金** | 9 / 2 | **无为而治**（主动，`lay_flat`） | `soggy` + `tangpingxue` | 蓝灰圆鲸鱼肚皮朝天趴软垫、头顶小水柱变呼噜泡、短鳍抱小枕头、尾鳍搭毛巾 |
| `shiba_sigh` | 柴犬叹气 | 柴犬 | 被生活连续三次没打赢，就坐下叹一口气 | 后排控制 | common / **1 金** | 5 / 2 | **习得性无助**（光环，`learned_helplessness`） | `glutton` + `tangpingxue` | 豆柴黄白、垂耳塌肩坐姿、嘴边一团叹气白雾、尾巴卷成问号、面前一只空饭盆 |
| `owl_tilt` | 猫头鹰歪头 | 猫头鹰 | 看着像军师，出手全凭缘分，还骂不动 | 后排输出 | rare / **3 金** | 5 / 3 | **大智若愚**（被动，`fool_immunity` + 散列选目标） | `nap` + `laoyoutiao` | 奶油色猫头鹰、大圆眼、头歪 15°、翅尖夹小毛笔、脚边翻开的书、头顶问号 |
| `fox_envy` | 狐狸眼红 | 狐 | 「凭什么他戴蝴蝶结？」——盯着别人饰品的那只 | 后排针对 / 控制 | uncommon / **2 金** | 4 / 3 | **德不配位**（主动，`curse_envy`） | `lively` + `laoyoutiao` | 赤狐、蓬松大尾巴、斜眼盯别人饰品、爪里攥一枚小徽章、眯眼坏笑、红眼高光 |
| `snakehead_guard` | 乌鳢护崽 | 乌鳢 | 懂道理就立刻行动：先抽一口队友的血护住大家 | 前排辅助坦 | common / **1 金** | 5 / 2 | **知行合一**（主动，`sacrifice_shield`） | `soggy` + `tianmingren` | 墨绿带斑纹的圆滚乌鳢、身边跟两粒小鱼苗、短鳍护住鱼苗、眼神坚定、腰间小盾牌 |

> 第一批 6 只的旧习性分布正好补齐旧羁绊：`nap` 2（水豚 + 猫头鹰）、`soggy` 2（鲸鱼 + 乌鳢）、`glutton` 1、`lively` 1，与现有 6 只混编时立刻能摸到午睡 2 / 湿漉漉 2。
> 3★ 改模（`by_star`）本批先只补文案（`SkillInfoCopy.LEAN_SKILL` 的 `star3` 非空是现有 `test_skill_info_copy.gd` 的硬断言），数值改模建议统一「+1 拍 / +1 护盾 / 多 1 个目标」，留到 M2 后半与其余 18 只一起调；六只新棋进 lean 池时需同步改 `test_lean_run_loop.gd` 的 `LEAN_IDS`、`test_skill_info_copy.gd` 的 `rarity_label == 常见` 断言（见第 6、7 节）。

---

## 5. 第二批（6 只）与第三批（12 只）分配

### 5.1 第二批（6 只）：承接剩下 6 个技能（含 3 个需新系统）

> 建议顺序：先用**最小可行替代**（重击交替 / 悟道 / 周期 5 取 2 闪避）把 6 只上线，把完整版（暴击、换边、真随机命中）作为独立 spike，不阻塞 M2。

| id | 中文名 | 物种 | 稀有度 / 价格 | 1★ hp / atk | 技能（原 12 技能） | 旧习性 + 新羁绊 | 定位 | 立绘关键词 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `beaver_grind` | 河狸卷王 | 河狸 | uncommon / 2 金 | 6 / 3 | **1 过犹不及**（被动，`over_work` / `over_hit`） | `soggy` + `laoyoutiao` | 前排输出 | 河狸扛小木桩、黑眼圈、头顶「卷」字汗滴、尾巴拍水 |
| `raccoon_balance` | 浣熊端水 | 浣熊 | rare / 3 金 | 6 / 2 | **3 端水大师**（光环，`link_water`） | `glutton` + `laoyoutiao` | 后排辅助 | 浣熊端一只平衡小水盆、尾巴翘成天平、眼罩花纹、围裙 |
| `weasel_karma` | 黄鼠狼讨债 | 黄鼠狼 | uncommon / 2 金 | 5 / 3 | **4 天道好轮回**（被动，`karma_debt`） | `lively` + `tianmingren` | 中排输出 | 黄鼠狼背小算盘、尾巴扫起纸灰、眯眼记账、身后轮回小轮盘 |
| `pig_fortune` | 福气猪 | 猪 | common / 1 金 | 6 / 2 | **6 福祸相依**（被动，`fortune` 交替 / 完整暴击版） | `glutton` + `tianmingren` | 前排坦 | 粉圆小猪抱福袋、头顶太极、身边福祸双色小云 |
| `dolphin_grace` | 海豚渡水 | 海豚 | rare / 3 金 | 8 / 3 | **8 上善若水**（被动，`enlighten` 替代 / `turncoat` 完整版） | `soggy` + `tangpingxue` | 中排辅助 | 蓝白海豚跃过小莲花、身周水环、闭眼悟道表情 |
| `mole_blur` | 鼹鼠迷糊 | 鼹鼠 | common / 1 金 | 4 / 2 | **12 难得糊涂**（被动，`blur_counter` 周期替代 / 命中闪避完整版） | `nap` + `tangpingxue` | 后排闪避 | 戴圆眼镜的鼹鼠、手里小铲子、脚下虚线重影、蚊香眼 |

### 5.2 第三批（12 只）：后续思路（全部用现有机制可做，不碰新系统）

| # | id | 中文名 | 物种 | 羁绊 | 哲学点 / 机制一句话 | 稀有度 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `squirrel_hoard` | 松鼠攒攒 | 松鼠 | 老油条 | **厚积薄发**：每 3 次行动攒 1 层，第 4 次攻击 +2 伤害（计数，复用 stretch 思路） | uncommon |
| 2 | `pony_misstep` | 小马失蹄 | 马 | 天命人 | **塞翁失马**：己方任意单位阵亡时，自己下次攻击 +1（`_mark_stretch_ready`） | uncommon |
| 3 | `snake_extra` | 画蛇添足 | 蛇 | 老油条 | **画蛇添足**：主动，多打 1 点伤害但自己下一拍犹豫 1 拍 | common |
| 4 | `ostrich_cover` | 鸵鸟埋头 | 鸵鸟 | 躺平学 | **掩耳盗铃**：主动，埋头 1 拍不可被选，下一拍攻击 +2 | uncommon |
| 5 | `mouse_steal` | 老鼠偷油 | 鼠 | 老油条 | **顺手牵羊**：主动，抽敌方最低血 1 点生命转为自身护盾（同知行合一管线，不致死） | common |
| 6 | `hippo_sink` | 河马沉舟 | 河马 | 天命人 | **破釜沉舟**：主动，自损 2 血（血 ≤2 不发动），本拍伤害 +2 | rare |
| 7 | `goat_content` | 山羊知足 | 山羊 | 躺平学 | **知足常乐**：被动，满血时受到伤害 −1 | common |
| 8 | `badger_grit` | 獾獾硬撑 | 獾 | 天命人 | **破罐破摔**：被动，生命 ≤ 1/3 时攻击 +1（复用 stretch） | uncommon |
| 9 | `peacock_show` | 孔雀开屏 | 孔雀 | 老油条 | **抛砖引玉 / 自恋**：主动，让对面前排 2 格 `miss_prone 1`（闪瞎） | rare |
| 10 | `octopus_slack` | 章鱼八爪 | 章鱼 | 躺平学 | **八面玲珑**：主动，给最近 2 名友军各 +1 护盾（复用 `_effect_heal_count` 选人模式） | rare |
| 11 | `crane_stand` | 鹤立鸡群 | 鹤 | 天命人 | **出头的椽子先烂**：被动，己方攻击最高时攻击 +1、承伤 +1（与过犹不及镜像） | rare |
| 12 | `snail_wait` | 蜗牛慢慢 | 蜗牛 | 躺平学 | **以静制动**：被动，每跳过 1 拍，下次攻击 +1（上限 2，复用 stretch） | common |

> 三批合计 6 + 6 + 12 = **24 只新棋**（每条羁绊 8 只、稀有度大致 8/8/8），与「M2 18 只未实装旧数据」在池子上限上会冲突：若 M2 只扩到 24 只可上场，建议第三批 12 只作为**替换池**（与现有 18 只未实装数据二选一，优先翻译成本低的）或把总池扩到 30/48；顺序上不必等第三批全做完才发货。

---

## 6. M2 扩池执行顺序（每步带验收标准）

> 命令环境：`./scripts/run_tests.sh`（GUT，全量 579 起）、`./scripts/lint.sh`（gdformat + gdlint）、`"$GODOT_BIN" --headless --path . -s scripts/balance_probe.gd -- --limit=40 --rounds=8 --out=...`。每个 PR 一件事：先失败测试 → 最小实现 → 目标测试 → 全量 + lint 绿 → 截图/录屏。合 `main` 须龙伟同意。

### 步骤 0 · 基线冻结（0.5 天）
- 从 `main` 切实现分支（不要用 `docs/philosophy-skills` 写代码）；记录 `./scripts/run_tests.sh` 结果 = 579/579 绿、`./scripts/lint.sh` 绿；跑一次基线 `balance_probe --limit=40 --rounds=8` 存 CSV 到 `/Users/work/loaf-line-artifacts/balance/probe_before.csv`。
- **验收**：基线测试 579 绿、lint 零告警、probe 有基线文件（各回合胜率记入 PR）。

### 步骤 1 · 测试契约先行（RED，1 天）
- 新增 `tests/unit/test_philosophy_skills.gd`（6 个首批技能逐个断言：触发时机、精确数值、状态拍数、边界）；新增 `tests/unit/test_philosophy_habits.gd`（3 条新羁绊 2/4 或 2/3 档、按不重复 `unit_id` 计数、4 档需要 4 只不同 id）。
- 同步更新预期会红的旧断言：`test_habit_catalog.gd`（6→9 条 + 三条阈值）、后续步骤再动 `test_lean_run_loop.gd`（`LEAN_IDS`）与 `test_skill_info_copy.gd`（`rarity_label == 常见`、`star3` 非空）——**先确认红的原因正确**（缺数据/缺 effect），不是语法错误。
- **验收**：新测试因缺 `data/units`、`data/skills`、`data/habits`/effect 而红；旧测试除上述计划内断言的失败外无其他红。

### 步骤 2 · 数据 + sim：首批 6 技能 + 3 羁绊（3~4 天）
- 数据：`data/units/{capybara_drift,whale_float,shiba_sigh,owl_tilt,fox_envy,snakehead_guard}.json`；`data/skills/{blend_in,lay_flat,learned_helplessness,fool_immunity,curse_envy,sacrifice_shield}.json`；`data/habits/{laoyoutiao,tianmingren,tangpingxue}.json`。
- sim：`SkillRuntime` 新 effect 分支（`blend_in` / `lay_flat` / `curse_envy` / `sacrifice_shield` 等）；`HabitRuntime` 新效果与 `on_unit_skipped / before_damage 老油条` 接入；`Battle` 新钩子：`on_beat_tick`（给 4 号预留）、`_skip` 调 `on_unit_skipped`、`_deal_direct` 对免死/真伤标记、`apply_status` 免疫、`_select_attack_target` 分支、`_resolve_actor_turn` 的 `wuwei_lay / blend / envy_curse / enlighten` tick。
- 文案：`view/skill_info_copy.gd` 补 6 技能 + 3 羁绊中文（`LEAN_SKILL` / `_effect_phrase` / `HABIT_TIER2`），避免商店显示原始 effect type。
- 测试：目标测试绿 → 全量 `./scripts/run_tests.sh` 579 + 新增全绿 → `./scripts/lint.sh` 绿；新增确定性 fuzz：同一 seed 摆满 6 只新棋（双方镜像）连打 100 局，事件序列 hash 两遍一致、无 >90 拍死循环、无 `push_error`。
- **验收**：每个首批技能有 1 条以上精确数值断言（如 和光同尘 atk=平均值且 `is_untargetable()` 2 拍、无为而治邻友 2 拍 +2 盾、知行合一 友军 −30% 但至少留 1、习得性无助 3 次未击杀→`hesitate 1`）；3 条新羁绊 tier2 各 1 条测试 + 同 id 两只只计 1 点测试；全量测试绿；lint 绿。

### 步骤 3 · 数值探针（0.5 天）
- 先不动商店池，跑 probe 复测：旧 6 只 lean 环的行为不应漂移（新数据不参与老池）→ 再临时把 6 只新棋加入 `_LEAN_UNIT_IDS` 跑一版对照。
- **验收**：旧池各回合胜率与基线偏差 ≤ 0.02；新池 40 局各回合胜率落在 **0.40~0.60**（商业计划 M2-2.6 带）；若某只新棋导致单回合胜率越界，只调它自己的数值并记录前后 CSV；把 `probe_before/after` 结果贴 PR。

### 步骤 4 · 美术：首批 6 只扁平矢量立绘（3~5 天）
- 走现有管线 `/Users/work/loaf-line-artifacts/flat-vector-full/`：`build_pen.py`（写入 6 只新角色到 `.pen`）→ `export_all.py`（512 合成 + 部件图，产出 `art/units_flat/units/<id>.png`、`art/units_flat/parts/<id>_*/`、`parts.json`）→ `build_meta.py` → `validate.py`（必须通过）。
- 同步：更新 `tests/unit/test_unit_art_flat.gd` 的 `IDS`、`parts.json units.size()==6`、`57 张拆件` 等硬编码总数（这些断言会因加图变红——预期内，改为动态数或新总数）；跑 `test_unit_sprites_export_safe.gd`、`test_flat_piece_integration.gd`。
- 截图/录屏：用现有 capture 脚本（`capture_run_demo_phases.gd` / `capture_skill_info.gd` / `capture_star_tiers.gd`）出商店卡、上阵、战斗、技能状态四张图，存 `/Users/work/loaf-line-artifacts/philosophy-batch1/`；录 15~30s 战斗录屏（`visual_battle_movie.gd`）确认 6 只五态不穿帮。
- **验收**：`validate.py` 通过；`test_unit_art_flat.gd` 等绿；6 只在新池里无占位图、无拉伸/裁切；截图与录屏进 PR。

### 步骤 5 · 商店 / 敌阵 / 平衡接线（2 天）
- `_LEAN_UNIT_IDS` 6 → 12（加入首批 6 只）；`data/stages/enemy_plans.json` 的 R4~R8 各加入至少 1 只新棋（建议 R4 水豚、R5 柴犬、R6 狐狸、R7 鲸鱼、R8 猫头鹰 + 乌鳢），并确认 R1~R3 不动以保住新手节奏。
- 更新测试：`test_lean_run_loop.gd` 的 `LEAN_IDS`、`test_skill_info_copy.gd`（`rarity_label == 常见` 改为按稀有度断言、`star3` 非空需首批 6 只都补文案）；如有 `shop` 固定 6 只的断言一并更新。
- 跑 `balance_probe --limit=40 --rounds=8`；跑全量测试 + lint；出一次商店/敌阵/战斗三屏截图。
- **验收**：probe 各回合胜率 0.40~0.60；3★ 出现率 ≥30% 是 M2-2.2 目标，但当前基线实测约 5%，需另行改升星（2 合 1）或本轮记录为未达标项，不静默宣称（**后续进展：2 合 1 已落地，2026-12 `star_rate_probe` 复测 320 局 79.7%，已达标，见 `data/balance/README.md`**）；全量测试绿；lint 绿；截图/录屏归档。

### 步骤 6 · 第二批 6 只 + 三个「新系统」最小替代（5~8 天）
- 先做 3 个 spike 的最小替代并各自写测试：① 福祸相依：`重击`定义 + 交替计数（`Fortune` 单测：第 1 次重击福=受击前 +2×伤害护盾，第 2 次祸=+50%）；② 上善若水：`enlighten` 触发扫描 + 2 拍不可选 + 结束前排真伤；③ 难得糊涂：周期 5 取 2 闪避/打偏计数。
- 完整版（真暴击 RNG、叛变换边、命中判定）单独列 spike 文档评估，**不阻塞 M2**；若要做，按第 3 节各条「完整版要改什么」列改动清单后另开 PR。
- 数据：6 只 `data/units` + 6 个 `data/skills`；`data/habits` 不增（继续用 3 条）；`SkillInfoCopy` 补 6 条；`_LEAN_UNIT_IDS` 12 → 18；`enemy_plans` R5~R8 加新棋；测试按步骤 2~5 同标准。
- **验收**：3 个最小替代各有确定性单测（同 seed 同结果、无 RNG 依赖）；全量测试绿 + lint 绿；probe 0.40~0.60；6 只美术 validate 通过 + 截图/录屏；近战/后排交互（端水大师平摊递归保护、过犹记账）各 1 条回归测试。

### 步骤 7 · 第三批 12 只 + 总回归（4~6 天）
- 12 只按 5.2 表落数据/技能/美术（全部复用现有 effect 原语，新增 effect ≤ 4 个）；`_LEAN_UNIT_IDS` 18 → 24（若按商业计划 24 只上限，则用这批替换未实装旧 18 只，总数不变；若池子扩到 30/48，按 5.2 备注执行）。
- 最终回归：全量 GUT（579 + 全部新增）全绿；`./scripts/lint.sh` 绿；`balance_probe --limit=40 --rounds=8` 与 `--seed-start` 换一组种子复跑；全套截图（商店/上阵/战场/结算/图鉴技能说明）+ 30s 战斗录屏；iOS 工程导出 smoke（不签名）；`data/units/README.md`、`data/habits/README.md`、`docs/ARCHITECTURE.md`（若新增钩子）同步。
- **验收**：无红灯、lint 绿、probe 各回合 0.40~0.60、3★ 达成率记录在案（未达 30% 则写明原因与后续方案）、所有新棋至少出现在 1 个敌阵计划、无占位图；文档与数据一致。

---

## 7. 风险清单

### 7.1 设计 / 体验风险

| 风险 | 具体表现 | 缓解 |
| --- | --- | --- |
| 随机性 | `Battle` 无 RNG、要求可复现；若新技能用 `randi` 会破坏同 seed 回放与 579 测试 | 全部给确定性版（唯一最高 / 交替 / 5 取 2 / 散列 + 保底）；若未来加 RNG，必须走 `Battle._roll(stream, tag)` + 保底，并写「同 seed 事件 hash 一致」测试 |
| 自残 / 牺牲（知行合一） | 直接写 hp 绕开伤害管线 → 血条不同步、可能被用来触发阵亡联动（贪吃分鱼干、上善若水、天命人免死）；反复抽 1 血队友可能让玩家失去输出 | 保底：抽取后至少留 1 血、`take<=0` 改给自己盾；发 `hp_shift` 事件同步表现；不触发受伤/反伤/记账；每拍抽 30% 自限频率 |
| 叛变换边（上善若水完整版） | 改动 `_lines`、队列、胜负判定、羁绊计数、事件 side、测试基建；一个边界没处理就会卡死或错方结算 | 首批不做；第二批先用不换边的「悟道」替代；完整版单独立项，列 6 处改动清单 + 专门集成测试后再开 |
| 拖长战斗 / 90 拍超时 | 躺平学护盾 + 无为而治 + 端水平摊 + 天命人免死可能把战斗拖到 90 拍按 `hp_total` 判；打满判负对玩家不友好 | 所有回复/免死都加每场次数上限（躺平 3 次、悟道 1 次、天命 1 次）；`balance_probe` 看平均拍数；必要时降护盾或改 2 拍为 1 拍 |
| 联动过强 | 端水大师 + 分身/分摊递归；福祸相依 + 护盾；躺平学 + 午睡哈欠（被睡→+盾）；老油条减伤 + 湿毛缓冲叠到 0 伤害 | 深度守卫只平摊一次；减伤在 `before_damage` 顺序固定且不低于 0；护盾/免死每场上限；用 combo/联动测试与 probe 盯住 |
| 可读性 | 新状态多、图标与文案不同步（`SkillInfoCopy` 显示原始 effect type；新状态无敌图） | 每个新 effect 同步加 `_effect_phrase`/`LEAN_SKILL`/`HABIT_TIER2` 文案；状态图标复用现有程序化图标；技能正文全部拍子制 |
| 「随机」被玩家当 bug | 大智若愚打后排、难得糊涂打偏自己人看着像失灵 | 气泡+跳字明确标「随缘/打偏/免疫」；图鉴讽句解释；目标线按事件播放不预测 |

### 7.2 对现有 579 测试的冲击面预测（按严重度）

| 测试文件 | 冲击 | 原因与处理 |
| --- | --- | --- |
| `tests/unit/test_habit_catalog.gd` | **必红** | 硬断言 `habit_ids().size() == 6` 且六条阈值精确；加 3 条新羁绊必红 → 改为 9 条并补 `laoyoutiao/tianmingren/tangpingxue` 阈值断言（步骤 1 更新） |
| `tests/unit/test_lean_run_loop.gd` | **必红（步骤 5 起）** | `LEAN_IDS` 常量与「精益环只用这六只」+ `test_lean_roster_uses_official_six_names`；`_LEAN_UNIT_IDS` 扩到 12/18/24 时红 → 改成读 `RunLoop.lean_unit_ids()` 并断言新名单，保留六只正式名不动；经济/合成测试（`STARTING_GOLD`、`GOLD_PER_ROUND`、退款、3 合 1）不受影响 |
| `tests/unit/test_skill_info_copy.gd` | **必红（步骤 5 起）** | `test_six_lean_units_have_full_fields` 遍历 `lean_unit_ids()` 断言 `rarity_label == "常见"`、`star3` 非空；新增 uncommon/rare 且未补 3★ 文案就红 → 按稀有度断言 + 给首批 6 只补 `LEAN_SKILL` 或 `by_star` 3 星文案；`_effect_phrase` 对未知 effect 返回原始 type，需同步补 6+ 条短语（否则测试/截图出现 `blend_in` 字样） |
| `tests/unit/test_unit_art_flat.gd` | **必红（步骤 4 起）** | `IDS` 6 只、`parts.json units.size()==6`、拆件总数 `57` 全为硬编码；加图后红 → 更新 IDS 与总数（或改为动态计数），并同步 `parts.json` |
| `tests/unit/test_habit_synergies.gd` | 预计不红 | 只用现有 6 习性与老棋子；但若改 `before_damage`/`on_hit_resolved` 调用了 `_habits` 方法签名，需回归重跑；新增 `老油条` 减伤在老棋子无标签时不生效 → 老行为不变 |
| `tests/unit/test_combo_stages.gd` | 预计不红 | 8 个组合阶段用旧棋与旧 combo；除非改 `_lines`/`on_faint` 签名，否则按原样绿 |
| `tests/unit/test_skill_info_copy.gd` 之外的表现层/截图测试（`test_shop_and_bench_deform.gd`、`test_bench_*`、`test_lineup_*`、`test_flat_*`、`test_v1_shell_visual.gd` 等） | **可能红** | 池子扩到 12+ 后，商店卡名/稀有度标签/卡片宽度/长名字（4 字名如「乌鳢护崽」）排版可能溢出截图断言；`test_lean_loop_battle.gd` 若假设商店/敌阵固定 6 只也会红 → 步骤 5 全量跑一遍，逐个修期望或加兼容断言 |
| `tests/unit/test_balance_tables.gd` | 预计不红 | 只读 `data/balance/*.json`；本轮不改经济/倍率；若为 3★≥30% 改 star_multiplier 或 2 合 1，则相关断言与经济测试需一起改并重跑 probe |
| 全量 579 | 预计新增测试后总数上升；旧测试红点集中在上述 3~5 个文件 | 每个步骤结束跑全量 + lint；红点必须解释清楚「预期内契约更新」或修复，不能带红合 PR |
| 文档/契约 | `data/habits/README.md`、`data/units/README.md`、`docs/ARCHITECTURE.md` 新增钩子说明 | 与代码同 PR 更新，避免注释漂移（本项目已有漂移教训） |

### 7.3 未决项（落实前要找龙伟拍板）
1. **3★ 达成率 30%（M2-2.2）**：当前基线实测 5%，扩池不自动解决，需另定「2 合 1」或星倍率调整，本文不擅自改经济/升星。（**已解决：2 合 1 落地后 `star_rate_probe` 实测 skip/accept/random × 4 档带队人 960 局全部 ≥30%，skip 320 局 79.7%**）
2. **第三批 12 只 vs 现有 18 只未实装数据**：池子上限 24 还是扩到 30/48，二选一还是替换，需定。
3. **完整版三系统**（暴击、换边、真随机命中）：本文推荐 M2 先上最小替代；完整版是否排进 M3/M4 需排期。
4. **羁绊命名/数量**：新 3 条羁绊与旧 6 条习性共用 `data/habits` 和同一套计数，若希望 UI 上分成「习性 / 处世」两组展示，需要 `view` 侧加分组字段（数据可加 `group` 字段，不改计数逻辑）。
