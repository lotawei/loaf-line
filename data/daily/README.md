# 每日挑战数据（`data/daily`）

| 文件 | 内容 | 读取方 |
| --- | --- | --- |
| `daily.json` | 每日挑战标题、固定关卡 `stage_id`、计分权重 `score{clear_bonus, win, round, star, heart}` | `core/daily_challenge.gd`（`DailyChallenge.rules()`，经 `GameAssets.json` 缓存） |

## 规则（全在 `core/daily_challenge.gd` 纯函数，可单测）

- **日期键**：本地日期 `YYYY-MM-DD`（`today_date_key()` 取系统时区偏移；`date_key_for_unix(unix, offset_minutes)` 可测跨日/时区边界）；`override_today(date_key)` 只给测试/抽帧固定「今天」（空串/非法值恢复系统当天）——`scripts/visual_capture.gd` 固定 `VISUAL_CAPTURE_DATE = 2026-12-21`，否则标题页「今日挑战 · MM-DD」跨天会让 title golden 每天变。
- **seed**：`seed_for_date(date_key)` = `RngStreams.derive_seed(MASTER_SEED, "daily/" + date_key)`（31 位非负，0 回落 1）。同日期永远同序列；主线开局仍用 `start_run(1)`，互不影响。
- **记录**：`meta.daily_best[date] = {cleared, rounds, stars, leader, score}`。
  `score = (cleared ? clear_bonus : 0) + wins*win + rounds*round + stars*star + hearts*heart`；
  `rounds` = 结束时到达的回合号，`stars` = 场上 + 备战席棋子星级总和。
- **只升不降**：`merge_best` / `GameSave.record_daily_result` 只在 `score` 更高（同分再比 `cleared` → `rounds` → `stars`）时替换；日期表最多保留最近 `MAX_KEPT_DATES = 30` 天。
- **独立于主线存档**：每日挑战不写/不清 `run` 槽（断点续玩不受影响），不记 `runs_started/runs_cleared/runs_lost`，不解锁关卡；整趟通关/失败由 `RunSaveBridge.save_breakpoint()` 调 `record_daily_result`。
