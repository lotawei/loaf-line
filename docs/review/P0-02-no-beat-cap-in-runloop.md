# P0-02 `RunLoop.step_battle()` 没有拍数上限，卡死时 UI 不会收场

- **优先级**：P0（把 P0-01 的死锁从「逻辑 bug」放大成「玩家以为死机」）
- **位置**：`sim/run_loop.gd:426 step_battle`；对照 `sim/battle.gd:168 run_until_end(max_beats=100)`
- **状态**：**已修（2026-12-08）** —— `RunLoop.MAX_BEATS = 90`，`step_battle()` 内 `beat_count() >= MAX_BEATS` 时 `force_finish()`，UI 一定会收场。

## 现象

`Battle` 自己留了兜底：`run_until_end()` 超过 `max_beats=100` 就 `_finish(&"draw")`。
但**表现层用的是 `RunLoop.step_battle()`，它只做 `_battle.step()` 并检查 `is_finished()`，没有任何拍数上限**。

`view/run_demo.gd` 的 `_process` 每 `0.55s / speed` 调一次 `_step_battle_once()`，遇到死锁（P0-01）就无限空转。

## 影响

- 玩家侧唯一出口是「暂停 → 放弃本场（掉 1 心）」，等于白送一颗心，且他会认为游戏卡了。
- 探针侧表现更糟：`while phase == BATTLE: step_battle()` 直接跑不完，3/20 局统计被污染成「RUNNING」。

## 建议

- `step_battle()` 内维护 `_beat_counter`，超过 `MAX_BEATS`（建议 120~150，一场正常战斗实测 10~40 拍）走既有 `draw` 分支；
- 平局按「落败」结算（复用 `_settle_from_battle()` 的 `winner() != &"player"` 路径），不要新造状态；
- 顺带删掉 `forfeit_battle()` 里恒真的 `_had_fainted_allies = _any_player_fainted_or_missing() or _has_any_field_unit()`（`run_loop.gd:444`），它让「放弃本场」永远展示创可贴文案。

## 验收标准

构造任一场「打不死」的对局（可直接用 P0-01 的双毛茸茸局面），`step_battle()` 在第 150 拍内让 `phase` 离开 `BATTLE`。
