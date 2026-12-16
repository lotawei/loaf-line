# 池子表

- `pool_24.json`：当前商店池 24 只（旧 6 + 处世哲学三批各 6），`mix: [12, 8, 4]` = common / uncommon / rare；`RunLoop.lean_unit_ids()` 与 `RunLoop._pool_ids()` 读它。
- `reserve.json`：备用池。前 6 只为第三批未进池名单（尚无 `data/units` 数据），后 18 只为旧 MVP 无立绘数据（数据在 `data/units`，不进商店/敌阵）。
- 规则：`pool ∪ reserve` 覆盖 `data/units` 全集，`pool ∩ reserve = ∅`；进池必须 1 换 1 同稀有度，并同步图鉴与敌阵。校验见 `tests/unit/test_pool_wire.gd`。
