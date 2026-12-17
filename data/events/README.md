# 商店事件（数据）

每回合最多一个。玩家花 1 金接受或 0 金跳过；出现时未默认生效。
数值与文案对齐玩法策划「商店里的小零食与事件」，禁止自行改数。

## 启用开关

每条事件带 `"enabled": true/false`；抽取只会从 `enabled: true` 的事件里选。

- 当前启用：`box_delivery`（纸箱到货）、`nap_bell`（集体午睡铃）。
- 已下线（数据保留，以后扩池再开）：`shower`（阵雨）、`catnip_tea`（猫薄荷茶）、`treat_sale`（小鱼干打折）。
- `battle_notice`（可选）：开战时横幅显示的一句话效果说明，配合实际生效的事件填写。
- `flavor_accept` / `flavor_skip`（可选，纯文案、不改机制）：接受/跳过后的一句旁白；表现层在 toast 与日志里显示
  （查表在 `view/story_copy.gd`，接入点在 `view/run_demo.gd` 的 `_on_accept_event` / `_on_skip_event`）。
