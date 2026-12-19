# 随机策略扩展点与老虎机机制设计

状态：设计稿（本分支已落地管线与内置 modifier；老虎机 UI / 令牌持有状态仅设计，不接入当前流程）。

## 1. 目标与原则

- 为未来「随机券 / 老虎机」类机制预留统一入口：**摇一次 → 结果映射为 RollModifier 或直接奖励 → 下一次货架抽取生效**。
- 现有流程零扰动：默认 `modifiers = []` 时，`ShopRoller` 的 rng 调用顺序、次数和产出与重构前逐字节一致。
- 新机制一律走**独立命名 rng 流**（`ShopRoller.derive_seed/derive_rng`），不消费主 rng，也不移动旧 shop/battle rng 序列。
- 所有规则留在 `sim/`，数据在 `data/`，表现层只消费结果，不写规则。

## 2. 已落地抽象

### 2.1 ShopRoller（`sim/shop_roller.gd`）

`ShopRoller.roll(ctx: Dictionary) -> Array` 接管原 `RunLoop._roll_shop` 的货架抽取核心：

- 冻结格 / 跨回合冻结货品保留，其余清空重抽；
- `ctx.band`（逐回合 `shop_weights`）→ `roll_rarity` → 稀有度桶内均匀抽；
- 同货架同名上限 `SHOP_MAX_COPIES = 2`，桶满则退化到全池再退化到原桶；
- 强制饰品（`forced_items`，纸箱到货等）、必刷零食（`force_snack`，小情绪小鱼干）；
- 15% 随机零食/饰品；带队人阶段商店效果 hook（`leader_hook`）；
- `RollModifier` 管线：`before_roll` → 逐槽 `override_slot` → 15% 饰品 → `leader_hook` → `after_roll`；
- `ctx.reports` 收集忽略/降级/失败说明（`RunLoop.debug("last_roll_reports")` 可读）。

`RunLoop._roll_shop()` 只负责构造 ctx（本回合状态 + 钩子）并调用 `ShopRoller`。`RunMemory.place_forced_item_offer`
保留旧入口并委托给 `ShopRoller.place_forced_item_offer`。

### 2.2 RollModifier（`sim/roll_modifier.gd`）

基类 `RollModifier extends RefCounted`：

| 钩子 | 作用 |
| --- | --- |
| `id() -> String` / `note() -> String` | 标识与说明（工厂从 JSON 的 `id` / `note` 写入） |
| `validate(pool_ids, catalog) -> String` | 返回错误文案；空串合法；非法数据由 ShopRoller / 工厂忽略并报告 |
| `before_roll(ctx)` | 抽卡前改 `ctx.band` / `ctx.rate_up` 等；**不得消费主 rng** |
| `override_slot(ctx, slot_index) -> Dictionary` | 返回 offer 则请求占用该槽；返回 `{}` 不介入；最终由 ShopRoller 统一裁决 |
| `after_roll(ctx, offers)` | 后处理与报告（如未能放入原因） |
| `star_bonus() -> int` / `price_override(unit_id) -> int` | 预留钩子（0 / <0 表示不介入） |

内置实现（`sim/roll_modifiers/`，全通用参数化、无单位特例）：

- `ForceUnitModifier(unit_id, slot=-1, count=1)`：指定棋子券。默认优先末槽（多张从末槽往前占 `count` 个）；
  显式 `slot` 被冻结/占用时退到首个可追加空槽并报告；货架满 / 同名上限时跳过并报告；成功放入的 offer 带
  `roll_forced = true` 标记，15% 随机饰品与带队人保底不会覆盖它。
- `UnitRateUpModifier(unit_id, multiplier, units)`：同稀有度桶内加权（乘区可叠加，支持多只列表）。
  无命中时走原均匀 rng 路径；命中时用独立命名流加权，同时照常消费一次主 rng 抽签位，主 rng 状态不变。
- `RarityBiasModifier(rarity, multiplier, table)`：按乘区改写当回合 rarity band 权重。

数据：`data/roll_modifiers/README.md`（schema）+ `force_unit_ticket.json`（`snore_cotton`）+ `unit_rate_up_ticket.json`（`mole_blur` ×4）。
`RollModifierFactory.from_dict / load_dir` 负责读取与校验；示例默认不接入任何关卡流程。

### 2.3 命名 RNG 流

```gdscript
ShopRoller.derive_seed(master_seed: int, tag: String) -> int   # 32-bit FNV-1a，纯函数、跨平台确定
ShopRoller.derive_rng(master_seed: int, tag: String) -> RandomNumberGenerator
```

- `RunLoop.start_run(seed)` 记录 `_master_seed`，传给 `ShopRoller` 的 ctx；
- 加权抽取用 `tag = "shop_rate_up:r<round>:s<slot>"`；
- 本分支自包含实现（不依赖并行中的 core-foundations）；后续可并入 core `RngStreams`，tag 语义不变即可。

## 3. 老虎机机制概念

玩家通过**事件 / 饰品 / 带队人 / 商店**获得「随机券」或积攒「老虎机次数」：

1. **持有**：令牌/次数存于 run 状态（建议字段 `roll_tokens` / `slot_tokens`，随 snapshot 持久化，见 §4）。
2. **启动**：商店内出现「老虎机」入口（有次数时可用）；点击后摇一次，消耗 1 次/券。
3. **摇奖**：用独立命名流 `derive_rng(master_seed, "slot:<round>:<serial>")` 抽结果，不影响主 rng。
4. **映射**：结果要么产出 modifier 列表（下一次 `_roll_shop` 生效），要么直接发奖励（金/饰品/棋子）：
   - 指定棋子券 → `ForceUnitModifier(unit_id, slot?, count)`
   - 某只概率提升 → `UnitRateUpModifier(unit_id, multiplier, ...)`
   - 稀有度提升 → `RarityBiasModifier(rarity, multiplier)`
   - 指定槽位 → `ForceUnitModifier(..., slot=N)` 或未来新 modifier
   - 直接奖励 → 走既有事件/饰品/金币发放入口，不经过货架抽取
5. **生效**：下一次 `_roll_shop()`（回商店 / 手动刷新）前由 `RunLoop`/`RunMemory` 构造 modifiers 列表传入；
   货架生成后按 `reports` 决定是否保留/退款令牌（如货架被冻结占满导致未能放入）。

约束：老虎机结果**不破坏**冻结格、已占用格、同名上限；价格照常按稀有度与现有折扣计算，不因老虎机改价
（未来若有价格类效果，用 `price_override` 钩子统一接入 `shop_price_for_offer`）。

## 4. 接入现有流程（数据流）

```
事件/饰品/带队人/商店 → 获得次数/券（RunMemory 记状态）
        ↓
RunSnapshot：持久化 roll_tokens / 已抽待生效 modifiers（或仅存 token，roll 时现抽）
        ↓
RunLoop._roll_shop()
  ├─ 从持有状态取出本回合启用的 modifier 列表（默认空）
  ├─ ctx = { shop, carried_frozen, forced_items, force_snack, rng, catalog, item_catalog,
  │          make_item_offer, round_index, pool_ids, band, modifiers, master_seed, hooks }
  └─ ShopRoller.roll(ctx) → 新货架 + ctx.reports
        ↓
消耗/持久化：成功生效的券/次数扣减并写回 snapshot；未生效（reports 有失败）按约定退款或留到下次
```

- 入口位置：`RunLoop._roll_shop()` 构造 ctx 时注入 `_roll_modifiers`（当前 `debug("set_roll_modifiers")` 为测试入口，
  `start_run` 清空）；后续正式入口可由 `RunMemory.apply_shop_effects` / 新 `RollTokenRuntime` 生成列表。
- `RunMemory`：新增令牌/次数字段的读写与 snapshot 字段；不接受 view 直接改 modifiers（view 只发「摇一次」意图）。
- 价格：照常 `RunEconomy.price_for_rarity` + `shop_price_for_offer`；`price_override` 预留统一接入点。
- 兼容：快照缺字段按 0 / 空数组回退；旧存档无老虎机状态仍可继续。
- 可平衡：老虎机结果全部经由数据（modifier JSON 或结果表）配置，`scripts/balance_probe.gd` 可加策略开关复测。

## 5. UI 建议（仅设计，不强实现）

- **入口**：商店卡片边缘放「老虎机」耳标/小按钮，带剩余次数角标；有次数时呼吸动效，无次数置灰并提示来源。
- **摇奖动效**：三滚轮只做视觉滚动，最终结果以 sim 返回为准；可复用现有卡片翻面/光效，不新增规则。
- **结果弹窗**：展示券名、结果（如「呼噜棉棉必出」/「鼹鼠迷糊 ×4」）与「下次货架生效」说明；确认后关闭。
- **货架槽高亮角标**：生效后的强制格与概率提升单位在卡片上显示小角标（如「必出」「↑」），来源读 offer 的
  `roll_forced` / modifier 报告，不在 view 里推断规则。
- **失败反馈**：`ctx.reports` 有「未能放入」时提示「货架已满/同名上限，券已退回」，与 sim 状态一致。

## 6. 扩展表：未来随机类型如何复用同一管线

| 未来机制 | 复用方式 | 需要的改动 |
| --- | --- | --- |
| 连抽保底（N 次必出） | 新 `PityModifier` 或 `RollMemory` 计数 + `ForceUnitModifier` | 只在 `before_roll`/`override_slot` 读计数；不改 ShopRoller |
| 稀有度权重提升 | `RarityBiasModifier` | 纯数据参数；无需改代码 |
| 指定棋子概率提升 | `UnitRateUpModifier` | 纯数据；多只/叠加已支持 |
| 指定槽位必出 | `ForceUnitModifier(slot=N)` 或新 modifier 返回 `{"unit_id": ...}` | 尊重冻结/占用由 ShopRoller 裁决 |
| 装备/饰品保底 | 新 `ForceItemModifier.override_slot` 返回 `item_id` offer（ShopRoller 扩 offer 校验） | 目前 `override_slot` 只验 `unit_id`，需加 item 分支 |
| 事件池偏置 | 新 modifier 在 `before_roll` 改 `ctx` 内事件权重（需给 `_roll_shop_event` 扩 ctx） | 只扩事件入口，不动货架 rng |
| 直接奖励（金币/饰品） | 老虎机结果走既有发放函数，不生成 modifier | 无 ShopRoller 改动 |
| 价格类效果 | 实现预留 `price_override(unit_id)` | 在 `shop_price_for_offer` 聚合即可 |

## 7. 约束与验收

- **零扰动**：默认空 modifiers 与重构前 `balance_probe` 输出逐字节一致；新增机制用独立流，不移动旧 rng。
- **测试清单**：
  - `tests/unit/test_shop_roller.gd`：20 seeds × 6 回合 parity fixture、三类 modifier 行为/非法数据、
    data 读取校验、命名流纯度、主 rng 状态不变、RunLoop 端到端注入与报告；
  - 全量 `./scripts/run_tests.sh`、`./scripts/lint.sh`、golden 6/6 静态不变；
  - `sim/run_loop.gd` 行数受控（本次降至 ≤1120，留出后续空间）。
- **不提交** `*.import` / `*.uid`；不改 `data/stages|balance|skills|units|vfx|anim|story`；`data/roll_modifiers` 只新增。

## 8. 启用步骤（未来落地时）

1. 在 `data/stages/runs/<stage>.json` 或事件/饰品数据中声明令牌来源与结果表；新增 `data/roll_modifiers/*.json` 条目。
2. `RunMemory` 增加 token 字段与 snapshot 读写（`RunSnapshot.capture/restore` 同步）。
3. 老虎机摇奖函数：独立流抽结果 → 构造 modifier 列表（或直接奖励），写入 RunLoop 持有状态。
4. `RunLoop._roll_shop()` 从持有状态取 modifiers（取代当前 `_roll_modifiers` 仅测试注入）；消费后清除并写回快照。
5. 表现层加入口/动效/弹窗/角标；只读 sim 状态与 reports。
6. 补测试（新 modifier + 端到端 + 快照 round-trip），跑全量测试 / lint / balance probe 对比旧基线。
