# ENG-03 缺一条四屏端到端冒烟（含通关分支）

- **优先级**：ENG（决定「117 个测试全绿」能不能代表「demo 能玩」）
- **位置**：`tests/unit/`
- **状态**：未修

## 现状

20 个用例文件、117 test、1193 assert，但**真正实例化主场景的只有 3 个**：

```
tests/unit/test_lineup_enemy_reveal.gd:59     preload("res://view/run_demo.tscn").instantiate()
tests/unit/test_run_phase_chrome.gd:65
tests/unit/test_lineup_hint_cleanup.gd:58
```

其余全是 helper 级：`BoardViewLayout`、`FeedbackScheduler`、`RunPhaseChrome`、`DisplayLayout`、`UnitCatalog`、`UnitSprites`……

而 `test_ui_contract_flow.gd` 虽然叫「界面契约流」，实际测的是 `RunLoop` 的状态机（不开 UI）。

## 影响

- **P0-01 的死锁、P0-02 的无上限、P0-04 的 0 通关，117 个测试一个都拦不住**——因为它们都在 sim 的「单点断言」层面，没有「跑完一整局」的口径。
- 结算页、`RUN_CLEAR`（通关）分支没有任何 UI 级覆盖：`settle_actions()` 返回 `["再来一局"]` 的路径只在 `test_pause_forfeit` 一类的 sim 测试里出现过。

## 建议

加 1 个 `tests/unit/test_run_demo_e2e.gd`（headless）：

1. `instantiate()` 主场景，`add_child_autofree()`；
2. 用 `demo._run.debug("set_gold", {"amount": 99})` + `debug("add_bench", ...)` 快速组阵容（DEBUG 口子已有）；
3. 逐回合 `_run.begin_battle()` → 手动 `_step_battle_once()` 直到 `phase != BATTLE`（带拍数上限判红）；
4. 断言 8 回合后 `phase == RUN_CLEAR`，且 `_settle_btn.text == "再来一局"`；
5. 再来一条「R1 直接输到 0 心」→ `RUN_OVER`。

一条用例 ≈ 60 行，能挡住 P0-01/02 这两类。

## 验收标准

该用例在注入「打不死的对局」时失败；正常对局通过时 < 2s。
