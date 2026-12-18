# 叙事数据（`data/story`）

最小叙事层：只放「赛后吐槽 / 胜败结局 / 感悟卡 / 开场」四类纯文本，不碰模拟层、不改数值与流程闸门。
文案全部从这里读，`view/story_copy.gd` 只负责查表与确定性选择；缺数据时整块隐藏，不阻塞按钮。

## 文件

| 文件 | 内容 | 接入点 |
| --- | --- | --- |
| `roster_lines.json` | 24 只池内棋子各 1 句赛后吐槽/小感悟（第一人称，<=28 字） | 结算屏 SETTLE：本场代表棋子一句 |
| `endings.json` | 胜 `run_clear` / 败 `run_over` × 三位带队人：`main` 主句 + `sub` 副句；`lesson`「这一站学会了什么」；`bond_bonus` 3~4 条羁绊彩蛋 | 整趟结束屏 RUN_CLEAR / RUN_OVER |
| `habit_cards.json` | 9 条习性各 1 张感悟卡：标题（<=8 字）+ 处世感悟（<=24 字）+ 图标色（沿用 `data/ui/habit_badges.json` 现有色板） | 整趟结束屏，每局 1 张 |
| `intro.json` | 三位带队人开场各 2 句 | 标题→选带队人→新开一局后弹 `view/story_overlay.gd`（StoryOverlay）；断点续玩不弹 |

## 确定性规则（不依赖随机）

- **本场代表棋子**：`last_battle_report.combatants` 里 `damage_dealt` 最高者（平手取 `uid` 小、再取 `slot` 小）；
  全员 0 伤害或无战报时退回场上第一个棋子（`slot` 0→4）；都没有则不出。
- **感悟卡**：按本局最终习性快照（本场参战名单去重 `unit_id` → 习性计数 → 最高档位）选已触发习性里
  `active_tier` 最高、其次 `count` 最多、再按 `habit_id` 字典序最小的一条；无达标习性不出。
- **羁绊彩蛋**：按 `endings.json` 的 `bond_bonus` 顺序，取第一条 `快照 tier >= min_tier` 的；没有就不出。
- **结局**：`run.snapshot()["leader_id"]` + 本趟胜败（RUN_CLEAR / RUN_OVER）查表；无带队人或无表项整块隐藏。

## 事件风味

`data/events/*.json` 每件多两句旁白（不改机制字段）：

- `flavor_accept`：接受后的一句旁白（toast + 日志）
- `flavor_skip`：跳过之后的一句旁白（toast + 日志）

`enabled` 与 `data/stages/runs/stage_1.json` 的启用列表保持原样（当前只开 `box_delivery`、`nap_bell`）。

## 校验

`tests/unit/test_story_data.gd`（数据覆盖/长度/唯一性/事件机制字段未变）与
`tests/unit/test_story_settle.gd`（结算屏展示、结局与感悟卡确定性、无数据不崩）。
