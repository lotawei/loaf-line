# 带队人

每趟冒险开局选一位。带队人不上阵，只带被动和一只起始宠物（1 星进备战席，不额外扣金）。

| id | 名 | 起始宠物 | 被动 |
| --- | --- | --- | --- |
| warm_pad_keeper | 暖垫店长 | 呼噜棉棉 | 每回合商店至少一件零食或小饰品 |
| park_ranger | 公园巡查员 | 柯基摇摇 | 我方后排摇尾巴 / 望风 / 合唱第一拍准备好 |
| bath_lifeguard | 浴场救生员 | 水獭毛巾 | 开场水洼在我方后中（棋盘无前排中格） |

## 局内 3 阶段（`stages[]`）

规则在模拟层（`sim/leader_runtime.gd`）；界面只展示与转发选择。
阶段由 sim 在回合边界按 `at_round` 激活：进入第 `at_round` 回合的商店前生效
（`at_round` 1 / 3 / 5：6 回合关里 = 开局 R1~R2 / 中期 R3~R4 / 后期 R5~R6，`at_round` 必须严格递增且 ≤ 关长）；阶段 1 在选人时立即生效。
每个阶段的效果是一份完整快照，后激活阶段覆盖前阶段同类型效果。
`passive_id` / `passive` 与 `stages[0]` 保持一致（兼容旧字段，校验断言防文案漂移）。

| 带队人 | 阶段 | at_round | 名称 | 效果 |
| --- | --- | --- | --- | --- |
| bath_lifeguard | 1 | 1 | 开张大吉 | 开场我方后中一滩水 |
| bath_lifeguard | 2 | 3 | 正好开张 | 开场我方后中、后左各一滩水 |
| bath_lifeguard | 3 | 5 | 满池热汤 | 我方后排三格各一滩水，开场我方每只 +1 护盾 |
| park_ranger | 1 | 1 | 省去热身 | 我方后排摇尾巴 / 望风 / 合唱第一拍已充能（阶段 1 现状不变；24 池暂无 `act_interval>1` 技能消费方） |
| park_ranger | 2 | 3 | 巡护辅助 | 开场我方后排辅助棋子（摇尾巴 / 望风 / 合唱）各 +1 护盾 |
| park_ranger | 3 | 5 | 整排巡护 | 开场我方后排三格各 +1 护盾 |
| warm_pad_keeper | 1 | 1 | 货架保底 | 每回合商店至少 1 件零食或小饰品（任意 kind） |
| warm_pad_keeper | 2 | 3 | 双份保底 | 每回合商店至少 1 件零食，再加 1 件随机的零食或小饰品（不同 id） |
| warm_pad_keeper | 3 | 5 | 零食配饰品 | 每回合商店至少 1 件零食 + 1 件饰品 |

`affinity` 当前只做图鉴展示提示，不影响抽卡 / 敌阵；`unlock` v1 三位全是 `default`；`exclusive_item_id` v1 全为空。

### 效果原语（`sim/leader_runtime.gd`）

- `battle_start_shield`：`params` 支持 `side`（`player` 缺省 / `enemy`）、`amount`、`scope`（`all` 缺省 = 该方五格；`back_all` = 后排三格；`back_support` = 后排三格 + 技能白名单）、`skills`（数组白名单；`scope=back_support` 缺省 `tail_guard / lookout / chorus_distract`）、`extra_slots`（额外豁免格名，如 `back_middle`）。统一走 `LeaderRuntime._matching_units`，不写 `if unit_id`。
- `back_support_ready`：同上 `scope / skills / extra_slots`，效果是 `_set_charged(true)`（只被 `act_interval > 1` 的技能消费；**当前 24 池没有这类技能**，`heavy_yawn` 不在池）。
- `park_ranger` 阶段 2/3 于 2026-12-21 从 `back_support_ready`（空转）换成 `battle_start_shield`（阶段 2 `scope=back_support`、阶段 3 `scope=back_all`，各 +1 护盾）；阶段 1 保留原 `back_support_ready` 不动（零行为变化契约）。
