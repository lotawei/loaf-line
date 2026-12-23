# data/stall — 摊位「阿橘的杂货摊」数据表

- `coins.json`：`schema_version: 1`；`per_win`（每胜局外金币，默认 1）、`clear_bonus`（通关额外，默认 3）。
  主线结算产出 = `per_win * 实际胜场 + (cleared ? clear_bonus : 0)`，纯函数 `core/stall_coins.gd:StallCoins.run_reward`（读表经 `GameAssets.json`，坏表/负值回落默认）。
- 局外金币只写 `meta.coins`（`GameSave.add_coins / spend_coins / finish_run` 入账，`RunSaveBridge` 传真实胜场）；**每日挑战首版不产金币**（只升不降可重复刷）；与局内金币无关。
- 纯外观收集，不进场内数值、不改 `sim/`、不动 balance 基线；商品表 `offers.json` 与界面文案见 `stall-store` 切片；规格见 `docs/design/stall/README.md`。
- 测试 `tests/unit/test_stall_coins.gd`。
