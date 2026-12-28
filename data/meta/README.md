# data/meta — 局外解锁表（图鉴「手记」彩蛋）

- `unlocks.json`：`schema_version: 1`；`metrics` 是 meta 计数指标（`runs_cleared` / `runs_lost` / `runs_started` / `daily_cleared`，含 `label`/`unit` 给锁定提示拼句）；`entries[]` 每条 = `{id, title, body, unit_id, require: {metric, count}}`。
- **只给内容，不卖数值**：条目只解锁图鉴「手记」里的一段彩蛋正文 + 对应棋子立绘，不给金币 / 掉落 / 属性 / 新棋子 / 新饰品；3 位带队人与 24 只棋子始终默认可用。
- **真值来源 = meta 计数派生**（`core/unlock_table.gd` 的 `is_satisfied`）；`meta.unlocks` 只记「已登记 / 已提示过」的 id，供 `sync()` 返回本次新解锁（老存档缺 `unlocks` 字段也按计数判定，首次 `sync` 补登记）。
- 当前 5 条：`first_clear`（通关 1）/ `clear_3`（通关 3）/ `clear_5`（通关 5）/ `daily_first`（每日挑战通关 1 天）/ `lost_3`（失败 3）。`daily_cleared` 数 `meta.daily_best` 里 `cleared == true` 的天数。
- 接线：`platform/game_save.gd`（`finish_run()` 返回本次新解锁 id；`sync_unlocks()` 给每日挑战等路径）→ `view/run_save_bridge.gd` → `run_demo.queue_unlock_toasts()`（复用 `StoryBeatToast` 单行短条，结算相位提示「新解锁 手记 · <标题>」）；图鉴页 `view/collection_screen.gd` 第四标签「手记 N/M」（锁定卡 = 不透明纸底 + 「未解锁 · 还差 N 次…」，解锁卡 = 立绘 + 标题 + 彩蛋正文）。
- 抽帧：`scripts/capture_unlock_meta.gd -- --out=DIR`（`journal_locked.png` / `journal_unlocked.png` / `settle_unlock_toast.png`，产物在 `/Users/work/loaf-line-artifacts/unlock-meta/`）。测试 `tests/unit/test_unlock_meta.gd`。

## 图鉴收集目标（meta.seen_units）

- `meta.seen_units`：已遇见棋子 id 列表（默认 `[]`，老存档缺字段回落 `[]`；load/save 走 `GameSaveNormalize.as_sorted_id_list` 去重排序；`GameSaveCollection.seen_units/record_seen_units`）。
- 只计 `pool_24`（`sim/codex_collection.gd` `CodexCollection.filter_pool` 是唯一过滤点）：`collected_count(meta)` 决定图鉴 Header「已收集 N/24」与满收集文案（`collection.subtitle_full`），`is_seen` 决定未遇见角标。
- 来源：`view/run_save_bridge.gd:_record_seen_units` 在每次 `save_breakpoint`（主线与每日挑战分支前）收集本局货架 / 场上 / 备战席 / 战斗（`run.battle() != null` 时读本回合敌阵）的 unit_id 并入 meta；有新增才写盘，不改 run 快照语义与规则。
