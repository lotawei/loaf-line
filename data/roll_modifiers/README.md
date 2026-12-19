# data/roll_modifiers

商店抽卡修改器的数据驱动配置。**默认不接入任何关卡 / 商店流程**（`RunLoop` 的默认 modifiers 为空，
行为与旧版逐字节等价）；只供测试、未来老虎机 / 指定棋子券 / 概率提升券等机制按需启用。

## Schema

每个 `*.json` 描述一个 `RollModifier`：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `id` | string | 是 | 唯一标识，报告与消费记录用（如 `force_unit_ticket`） |
| `type` | string | 是 | `force_unit` / `unit_rate_up` / `rarity_bias` |
| `params` | object | 是 | 见下（可选 `pool` 指定单位池，缺省用调用方传入的 `pool_ids`） |
| `note` | string | 否 | 人读说明 |

### params

- `force_unit`（指定棋子券）：`unit_id`（必填，须在单位池内）、`slot`（默认 `-1` = 优先末槽；
  `0..4` 指定槽，被冻结/占用时退到首个可追加空槽）、`count`（默认 `1`，本次最多放几张）。
  受 `ShopRoller.SHOP_MAX_COPIES` 同货架同名上限约束；货架满/被冻结占满时跳过并在 `reports` 报告。
- `unit_rate_up`（概率提升）：`unit_id` + `multiplier`，或 `units: {"unit_id": 倍率, ...}`（多只）。
  只在同稀有度桶内加权，多个 modifier 的倍率相乘叠加；加权抽使用独立命名 RNG 流，不移动主 rng 序列。
- `rarity_bias`（稀有度偏置）：`rarity` + `multiplier`，或 `rarities: {"common"/"uncommon"/"rare": 倍率, ...}`；
  按乘区改写当回合 rarity band 权重。

非法数据（未知 `type` / 未知 `unit_id` / `pool` 不存在 / `multiplier <= 0` / `count <= 0`）由
`RollModifierFactory` 与 `ShopRoller` 一并忽略并写入 `errors` / `reports`，不会崩溃。

## 加载

```gdscript
var pool_ids := RosterCatalog.pool_ids("pool_24")
var result := RollModifierFactory.load_dir("res://data/roll_modifiers", pool_ids, catalog)
# result = {"modifiers": [RollModifier...], "errors": [String...]}
```

示例见 `force_unit_ticket.json`、`unit_rate_up_ticket.json`。
