# 商店事件（数据）

每回合最多一个。玩家花 1 金接受或 0 金跳过；出现时未默认生效。
数值与文案对齐玩法策划「商店里的小零食与事件」，禁止自行改数。

## 启用开关

每条事件带 `"enabled": true/false`；抽取只会从 `enabled: true` 的事件里选。
关卡 `data/stages/runs/<id>.json` 的 `events.enabled` 会在这些已启用事件里再收窄一层（缺省 = 全部已启用事件）。

- 当前 5 条全部启用：`box_delivery`（纸箱到货）、`nap_bell`（集体午睡铃）、`catnip_tea`（猫薄荷茶）、`shower`（阵雨）、`treat_sale`（小鱼干打折）；`stage_1` 的 `events.enabled` 也列全 5 条，每回合随机抽 1 条（`per_round: 1`）。
- 各事件机制落点：`catnip_tea` → 午睡单位开场 drowsy 1 拍 + 行动后哈欠必触发（`sim/run_memory.gd` + `sim/habit_runtime.gd`）；`shower` → 全场开局 wet 2 拍、毛茸茸多掉一团毛（`sim/run_memory.gd`）；`treat_sale` → 贪吃单位本回合购买减 1 金（`sim/run_loop.gd` 的 `_glutton_shop_discount`）。
- `battle_notice`（可选）：开战时横幅显示的一句话效果说明，配合实际生效的事件填写。
- `flavor_accept` / `flavor_skip`（可选，纯文案、不改机制）：接受/跳过后的一句旁白；表现层在 toast 与日志里显示
  （查表在 `view/story_copy.gd`，接入点在 `view/run_demo.gd` 的 `_on_accept_event` / `_on_skip_event`）。
