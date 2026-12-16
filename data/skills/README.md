# 技能数据

技能触发、目标、效果放于此目录（JSON）。模拟层按 `trigger` 挂钩，表现层只消费事件名。不为单只角色在规则层打补丁。

`trigger`：`after_basic_attack` / `on_lethal` / `on_battle_start_or_ally_hurt` / `on_front_ally_hit` / `as_action` / `on_battle_start` / `on_hit_taken` / `passive`（纯被动标记：每拍照常普攻，效果由 `Combatant` / `PhilosophyRuntime` 直接读 effects）。

可选字段：

- `vfx`：表现层播哪套特效。目前可选 `slash_arc`（弧线斩击）/ `impact_burst`（命中星爆）/ `heal_rise`（上浮柔光）/ `shield_ping`（护盾半环）。**可省略**：省略或写了未登记的值，表现层回退到按事件类型的默认特效，不影响技能出手。表现层实现在 `view/vfx_library.gd`，数据里只放 id。
- `act_interval`：每隔 N 次行动机会才打出（树懒年糕两拍才打一下）。
- `start_effects`：开战时的场上物或准备效果（毛线球出场）。
- `revive_effects`：装死爬起时的效果（狸猫饱嗝）。

未写进数据、而由草案补齐的定性数值（策划未给精确数字时）：治疗 / 护盾 1、推迟 1 拍、雨衣减伤与溅湿 2 拍、泡澡减伤 2、舔醒反击伤害为攻击 +1、送信短暂效果暂用 1 点护盾（饰品系统后置）。兔兔拖鞋「装死半拍」按 1 拍实现。三星改模用技能 JSON 的 by_star 字段合并效果（整排/两次/护盾/减伤一拍/犹豫/分给两只/回弹等），不为单只角色写死 sim 分支。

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
