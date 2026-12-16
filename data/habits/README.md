# 习性系伤数据

六条旧习性 + 三条处世哲学羁绊（`laoyoutiao` / `tianmingren` / `tangpingxue`，见
`docs/design/philosophy-skills.md`）的阈值与行为表（JSON）。模拟层按 `habit` 统计**不重复 `unit_id`**，激活对应 `tiers`。

字段：`id` / `name` / `habit`（与棋子 `habits` 标签一致）/ `tiers[]`（`count` 阈值 + `effects[]`）。

| habit | 中文 | 低阈值 | 高阈值 |
| --- | --- | --- | --- |
| nap | 午睡俱乐部 | 2 | 4 |
| glutton | 贪吃鬼 | 2 | 3 |
| fluffy | 毛茸茸 | 2 | 4 |
| soggy | 湿漉漉 | 2 | 3 |
| lively | 爱凑热闹 | 2 | 4 |
| playdead | 装死专家 | 2 | 3 |
| laoyoutiao | 老油条 | 2 | 4 |
| tianmingren | 天命人 | 2 | 4 |
| tangpingxue | 躺平学 | 2 | 3 |

双标签棋子两边都计数。阈值效果改行为与演出，不加攻击百分比。

三条处世哲学羁绊（运行期与旧习性共存，同一只棋建议只带 1 条旧习性 + 1 条哲学羁绊）：

| 羁绊 | 档 | 效果 | effect type | 数值 |
| --- | --- | --- | --- | --- |
| laoyoutiao 老油条 | 2 | 每只老油条单位每场前 2 次受伤各 −1（护盾吸收前，可减到 0） | `thick_skin_first_hits` | `charges: 2, damage_reduce: 1` |
| laoyoutiao 老油条 | 4 | 老油条单位受击后，攻击者下次行动犹豫 1 拍；同一攻击者 2 拍冷却 | `pass_buck_on_hit` | `hesitate_beats: 1, cooldown_beats: 2` |
| tianmingren 天命人 | 2 | 每只天命人单位每场首次致命伤害不死（留 1 血，不进装死、不跳过行动） | `death_cheat_once` | `survive_hp: 1` |
| tianmingren 天命人 | 4 | 触发命硬时：该单位伸懒腰（下次攻击 +1），相邻天命人各 +1 护盾；全队每场 1 次 | `blessing_after_cheat` | `shield: 1, stretch: true, once_per_battle: true` |
| tangpingxue 躺平学 | 2 | 带躺平学的单位每次跳过行动（drowsy/hesitate/play_dead/slipper/无为而治；不含 hide/bath）自身 +1 护盾，每单位每场最多 3 次 | `lay_flat_shield` | `shield: 1, max_triggers: 3` |
| tangpingxue 躺平学 | 3 | 跳过行动时额外对敌方前排 2 格各 1 点真伤（无视护盾/减伤），每单位每场最多 2 次 | `lay_flat_front_damage` | `damage: 1, max_triggers: 2` |

档位语义是累计：3 档同时包含 2 档效果。
