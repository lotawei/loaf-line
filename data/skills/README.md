# 技能数据

技能触发、目标、效果放于此目录（JSON）。模拟层按 `trigger` 挂钩，表现层只消费事件名。不为单只角色在规则层打补丁。

`trigger`：`after_basic_attack` / `on_lethal` / `on_battle_start_or_ally_hurt` / `on_front_ally_hit` / `as_action` / `on_battle_start` / `on_hit_taken` / `passive`（纯被动标记：每拍照常普攻，效果由 `Combatant` / `PhilosophyRuntime` 直接读 effects）。

可选字段：

- `vfx`：表现层播哪套特效。目前可选 `slash_arc`（弧线斩击）/ `impact_burst`（命中星爆）/ `heal_rise`（上浮柔光）/ `shield_ping`（护盾半环）。**可省略**：省略或写了未登记的值，表现层回退到按事件类型的默认特效，不影响技能出手。表现层实现在 `view/vfx_library.gd`，数据里只放 id。
- `act_interval`：每隔 N 次行动机会才打出（树懒年糕两拍才打一下）。
- `start_effects`：开战时的场上物或准备效果（毛线球出场）。
- `revive_effects`：装死爬起时的效果（狸猫饱嗝）。

未写进数据、而由草案补齐的定性数值（策划未给精确数字时）：治疗 / 护盾 1、推迟 1 拍、雨衣减伤与溅湿 2 拍、泡澡减伤 2、舔醒反击伤害为攻击 +1、送信短暂效果暂用 1 点护盾（饰品系统后置）。兔兔拖鞋「装死半拍」按 1 拍实现。

## 技能星阶 schema（by_star）

技能 JSON 顶层字段描述 **1★** 效果（也是 2★ 的机制：2★ 只升级表现，不改机制）。
需要机制升级的档位写 `by_star`，键为星级字符串 `"2"` / `"3"`，值为**字段覆盖字典**：

```json
{
  "id": "yawn",
  "trigger": "after_basic_attack",
  "effects": [{"type": "delay_action", "target": "enemy_front_same_column", "beats": 1}],
  "by_star": {
    "3": {
      "effects": [
        {"type": "delay_action", "target": "enemy_front_row", "beats": 1},
        {"type": "grant_self_shield", "amount": 1}
      ]
    }
  }
}
```

- 合并入口：`UnitCatalog.get_skill_for_star(skill_id, star)`。先复制顶层定义，再用
  `by_star[clamp(star,1,3)]` 里的**每个字段整字段覆盖**（`effects` 是整表替换，不是追加；
  也可覆盖 `trigger` / `vfx` / `act_interval` 等任何顶层字段），结果移除 `by_star`。
  该档没有条目（例如 2★ / 1★）时机制 = 顶层原样；未知星级按 1★ 处理。
  返回的技能字典额外带 `"star"`（1..3），`Combatant.setup` 用它记录 `Combatant.star`（不碰 RunLoop）。
- 运行时：`RunLoop._place_starred` 用 `get_skill_for_star(skill_id, star)` 拿该档技能并
  写入 `Combatant.skill`，同时把棋子星级记录在 `Combatant.star`（1..3），
  `sim` 只按通用 effect 原语解释，不写 `if unit_id ==` 分支。
- 1★：顶层效果。2★：不写 `by_star["2"]`，只走表现升级（`SkillBanner` 银徽章 +
  `VfxTier` / 配方 `tier_scale` / `SkillVfxTells` 仅 3★ 机制告诉）。3★：写
  `by_star["3"]` 机制升级，并同时吃表现升级（金徽章 + 更高 VFX 档）。
- 3★ 文案：`view/skill_info_copy.gd` 在 `by_star["3"].effects` 为空/缺失时仍会自动给
  `LEAN_SKILL[*].star3` 加「（3★ 升级待实装）」前缀作为兜底；目前池内 24 只
  （旧 6：`yawn` / `play_dead` / `share_treat` / `tail_guard` / `wet_towel` /
  `chorus_distract`，处世哲学 18 只：见下表）均已写 `by_star["3"]`，24/24 无待实装前缀。
  新增角色漏写 `by_star["3"]` 时前缀会自动出现，补数据即可摘掉。

### 处世哲学 18 只 3★ 机制（已实装）

| skill id | unit | 3★ 改模 | 新增通用字段（默认缺省 = 1★ 行为） |
| --- | --- | --- | --- |
| `blend_in` | capybara_drift | `beats: 3` + 平均后 +1 护盾 | `bonus_shield` |
| `lay_flat` | whale_float | 邻友每拍护盾 1→2，自己每拍额外 +1 | `self_shield` |
| `learned_helplessness` | shiba_sigh | `streak_needed: 2` | —（纯数据） |
| `fool_immunity` | owl_tilt | 照旧免疫 + 开场 `start_effects` 给 1 护盾 | 复用 `start_effects` + `grant_self_shield` |
| `curse_envy` | fox_envy | `beats: 4`，第 2、4 次行动各犹豫 1 拍 | `hesitate_ticks`（缺省回退 `hesitate_on_tick`） |
| `sacrifice_shield` | snakehead_guard | `pct: 0.35`、`bonus_shield: 2` | —（纯数据） |
| `over_work` | beaver_grind | `work_mult: 0.6`、`hit_mult: 1.4` | —（纯数据） |
| `link_water` | raccoon_balance | 开场双方各 +1 护盾；平摊两半都向上取整 | `open_shield`、`split_round_up` |
| `karma_debt` | weasel_karma | `multiplier: 1.5`、`cap_pct: 0.7` | —（纯数据） |
| `fortune` | pig_fortune | `heavy_pct: 0.3`、`bless_mult: 3` | —（纯数据） |
| `enlighten` | dolphin_grace | `front_damage: 2`、`self_heal: 2` | —（纯数据） |
| `blur_counter` | mole_blur | `dodge_hits` / `whiff_hits` = [1,3,5] | —（纯数据） |
| `hoard_charge` | squirrel_hoard | `actions: 2`、`bonus: 3` | —（纯数据） |
| `misstep_swing` | pony_misstep | `bonus: 2` | —（纯数据） |
| `head_in_sand` | ostrich_cover | 埋头时 +1 护盾、`bonus_damage: 3` | `bury_shield` |
| `last_man` | badger_grit | `hp_num/hp_den: 1/2`、`bonus: 2` | —（纯数据） |
| `extra_step` | snake_extra | `bonus_damage: 2` | —（纯数据） |
| `still_counter` | snail_wait | `cap: 3` | —（纯数据） |

## 行为细节备注（3★）

- `tail_guard` 基础版已经会替己方任意前排承伤（两个前排格都管）；3★ 的实质新增是
  `reflect_ratio: 0.25` 把吸来伤害的 25% 甩回攻击者，`front_allies: 2` 是与之对齐的
  声明字段（方便后续通用解释器读取「照顾几只前排」）。
- `wet_towel` 3★ 的 `grant_self_damage_reduce` 盖巾从施放后持续到水獭下一次行动开始
  （`Combatant._tick_towel_cover`），中间敌方出手都减伤 1。
- `fool_immunity`（owl_tilt）3★ 复用顶层 `start_effects` + `grant_self_shield` 开场给 1 护盾；
  随缘一打目标池本来就是敌方全场可选中单位（前 2 后 3），3★ 文案已同步为「照旧覆盖敌方全场」。
- `curse_envy`（fox_envy）3★ 用 `hesitate_ticks: [2,4]` 指定多次犹豫；缺省只有 `hesitate_on_tick`
  时维持旧逻辑（等同 `[hesitate_on_tick]`），最后一次 tick 也可同时掉血 + 犹豫 + 清除。
- `link_water`（raccoon_balance）3★ 的 `split_round_up: true` 让伤害与治疗平摊的两半都 ceil
  （奇数 5 → 3/3）；`open_shield: 1` 在建立链接后给链接双方各 +1 护盾（没连上不给）。
- `blend_in` 3★ 的 `bonus_shield: 1` 在平均值落地后加给自己（仅 1 只存活时仍走 `solo_shield`）。
- `lay_flat` 3★ 的 `self_shield: 1` 在每次躺平跳过拍与邻友护盾一起发放（2 拍共 +2）。
- `head_in_sand` 3★ 的 `bury_shield: 1` 在进入埋头时给自己 +1 护盾（护盾保留到被打掉）。

## 处世哲学首批 6 个技能（`docs/design/philosophy-skills.md` 第 3 节）

| skill id | 中文 | trigger | effect | 拍子制要点 |
| --- | --- | --- | --- | --- |
| blend_in | 和光同尘 | as_action | `blend_in` | atk = 全场存活平均（floor，下限 1），`blend` 2 拍不可被单体选中；仅 1 只存活改自身 +1 护盾 |
| lay_flat | 无为而治 | as_action | `lay_flat` | `wuwei_lay` 2 拍：每次轮到自己跳过行动，相邻友军各 +1 护盾；躺平期间受伤 −1 |
| learned_helplessness | 习得性无助 | passive | `learned_helplessness` | 敌方连续 3 次攻击未击杀 → 该攻击者 `hesitate 1`；击杀重置，同一单位 2 拍冷却 |
| fool_immunity | 大智若愚 | passive | `fool_immunity` | 免疫 `drowsy/hesitate/lured/miss_prone`（发 `status_immune`）；免集火/诱导；普攻用确定性散列选目标且不连续打同一只 |
| curse_envy | 德不配位 | as_action | `curse_envy` | 诅咒带饰品敌人 3 个目标行动：每次行动 `max(1, floor(max_hp*6%))` 真伤（无饰品降级 4%）；第 2 次行动 `hesitate 1`，第 3 次掉血后清除 |
| sacrifice_shield | 知行合一 | as_action | `sacrifice_shield` | 抽最近友军 30% 当前生命（至少 1、至少留 1 血），自身护盾 = 抽取量 +1；无友军/残血改自身 +1 护盾；发 `hp_shift` 同步血条 |

新增事件（表现层可逐步接，未知事件当前回退忽略）：`blend` / `blend_end` / `shield_gain` /
`hp_shift` / `status_immune` / `learned_helplessness`（外加既有 `status_applied` / `status_cleared` / `habit`）。
效果解释在 `sim/skill_runtime.gd`（分发）与 `sim/philosophy_runtime.gd`（处世哲学通用 helper）。

## 处世哲学第二批 6 个技能（`docs/design/philosophy-skills.md` §5.1；三个新系统先落最小可行替代）

| skill id | 中文 | trigger | effect | 拍子制要点 |
| --- | --- | --- | --- | --- |
| over_work | 过犹不及 | passive | `over_work` | 全场 `Battle._ledger[side][slot]={dealt,taken}`；存活 ≥2、第 2 拍起唯一最高：输出 ×0.7 / 承伤 ×1.3；并列不罚，死亡清账，DoT/真伤可标 `no_ledger` |
| link_water | 端水大师 | on_battle_start | `link_water` | 开场链接己方 hp 最高/最低两只不同单位；伤害与 `heal()` 统一入口 50/50 平摊（主 ceil、伙伴 floor，`link_split`/`no_relink` 防递归）；任一方阵亡/装死/隐藏永久断链 |
| karma_debt | 天道好轮回 | passive | `karma_debt` | 前 3 拍每次承伤按原始 incoming 记债；第 4 拍对敌方 atk 最高者造成 `floor(debt×1.2)` 真伤（下限 1，上限目标 max_hp 50%） |
| fortune | 福祸相依 | passive | `fortune` | 重击 = 原始 incoming ≥ `ceil(max_hp×0.4)` 且 ≥2；奇数次福：受击前 +2×伤害护盾；偶数次祸：本次 +50% ceil；DoT 不算重击 |
| enlighten | 上善若水 | passive | `enlighten` | 己方存活 ≤ `floor(上阵/2)`（上阵 ≥2）触发一次：回满血、`enlighten` 2 拍不可被单体选中；结束对敌方前排两格各 1 真伤并自回 1 血 |
| blur_counter | 难得糊涂 | passive | `blur_counter` | 每 5 次可被选中单体受击第 2、4 次闪避（`avoided`，不扣盾不触发受击）；每 5 次普攻第 2、4 次打偏（`miss`，消耗行动）；真伤/群攻/主动技能不判 |

新增事件：`link` / `link_broken` / `avoided` / `fortune` / `enlighten` / `karma_debt`（habit）；状态 `enlighten` 复用既有
`status_applied` / `status_cleared`。第二批 6 只尚未进 lean 池。

## 处世哲学第三批 6 个技能（`docs/design/m2-roster-stages-leaders.md` §A.3 #19-24，全部复用现有原语）

| skill id | 中文 | trigger | effect | 拍子制要点 |
| --- | --- | --- | --- | --- |
| hoard_charge | 厚积薄发 | passive | `hoard_charge` | 每 3 次行动攒 1 层，第 4 次攻击 +2 伤害并清零；跳过拍不计数 |
| misstep_swing | 塞翁失马 | passive | `misstep_swing` | 己方每次有单位阵亡，自己下次攻击 +1（可叠加，攻击后清空）；敌方阵亡不触发 |
| head_in_sand | 掩耳盗铃 | as_action | `head_in_sand` | 主动两拍循环：第 1 拍埋头 1 拍（不可被单体选中，横排/全体仍可命中），第 2 拍解除并攻击对面前排 +2 |
| last_man | 破罐破摔 | passive | `last_man` | 生命 ≤ 最大生命 1/3 时攻击 +1（整数判定 hp×3 ≤ max_hp） |
| extra_step | 画蛇添足 | as_action | `extra_step` | 对对面前排造成攻击 +1 的伤害，自己下一拍犹豫 1 拍（跳过行动）；无目标不空挂 |
| still_counter | 以静制动 | passive | `still_counter` | 每跳过 1 拍攒 1 层，下次攻击每层 +1（上限 2 层），攻击后清空 |

新增状态 `bury_head`（埋头）；新增事件沿用 `habit` / `status_applied` / `status_cleared`；`SkillInfoCopy` 与
`RunDemoBattleFeed` 已补中文。第三批 6 只已进 24 只商店池。
