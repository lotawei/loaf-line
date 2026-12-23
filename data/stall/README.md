# data/stall — 摊位「阿橘的杂货摊」数据表

- `coins.json`：`schema_version: 1`；`per_win`（每胜局外金币，默认 1）、`clear_bonus`（通关额外，默认 3）。
  主线结算产出 = `per_win * 实际胜场 + (cleared ? clear_bonus : 0)`，纯函数 `core/stall_coins.gd:StallCoins.run_reward`（读表经 `GameAssets.json`，坏表/负值回落默认）。
- 局外金币只写 `meta.coins`（`GameSave.add_coins / spend_coins / finish_run` 入账，`RunSaveBridge` 传真实胜场）；**每日挑战首版不产金币**（只升不降可重复刷）；与局内金币无关。
- `offers.json`：`schema_version: 1`；`offers[]` 3 件 `kind: "title"` 纯外观称号（`title_nap_master` 3 金 / `title_floor_regular` 5 金 / `title_shop_legend` 8 金），字段 `id/kind/price/order/name/desc`；zh 原文在表内，英文覆写走 `data/i18n/en_US/content.json` 的 `stall.<id>.name|desc`（`I18n.content_text("stall", id, field, 原文)`）。逻辑 `core/stall_offers.gd:StallOffers`（`table/offers` 按 order 再 id 排序、`find`、`validate` 错误清单、`normalize_owned` 去重排序、`normalize_equipped` 须在 owned 且商品存在、`can_afford/gap/buy`（扣 `meta.coins` 写 owned、**不自动佩戴**）、`equip/unequip/equipped_id/equipped_title`）；坏表/坏条目/重复 id 跳过降级空表不崩。
- 存档 `meta.stall_owned`（已拥有 id，去重排序）/ `meta.stall_equipped`（当前佩戴称号 id，空 = 未佩戴；须在 owned 且商品存在否则回落空串）；`GameSave.stall_owned/stall_equipped/stall_can_afford/stall_buy/stall_equip/stall_unequip/stall_equipped_title`。
- 界面静态文案双表 `stall.*`（16 key：标题/副标/气泡/名牌/余额/价格/购买·还差/佩戴·佩戴中/已拥有/成功提示/金币不足/空态）。
- 纯外观收集，不进场内数值、不改 `sim/`、不动 balance 基线；摊位页见 `stall-page` 切片；规格见 `docs/design/stall/README.md`。
- 测试 `tests/unit/test_stall_coins.gd` / `tests/unit/test_stall_store.gd`。
