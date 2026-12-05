# 习性系伤数据

六种习性阈值与行为表（JSON）。模拟层按 `habit` 统计场上棋子数，激活对应 `tiers`。

字段：`id` / `name` / `habit`（与棋子 `habits` 标签一致）/ `tiers[]`（`count` 阈值 + `effects[]`）。

| habit | 中文 | 低阈值 | 高阈值 |
| --- | --- | --- | --- |
| nap | 午睡俱乐部 | 2 | 4 |
| glutton | 贪吃鬼 | 2 | 3 |
| fluffy | 毛茸茸 | 2 | 4 |
| soggy | 湿漉漉 | 2 | 3 |
| lively | 爱凑热闹 | 2 | 4 |
| playdead | 装死专家 | 2 | 3 |

双标签棋子两边都计数。阈值效果改行为与演出，不加攻击百分比。
