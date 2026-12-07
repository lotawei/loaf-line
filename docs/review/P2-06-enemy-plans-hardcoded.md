# P2-06 8 回合敌阵硬编在 `run_loop.gd`，没进 `data/stages/`

- **优先级**：P2（直接卡住 P0-04 的调参）
- **位置**：`sim/run_loop.gd:32-90 _ENEMY_PLANS`
- **状态**：未修

## 现状

60 行敌阵常量直接写在 sim 逻辑里：

```gdscript
const _ENEMY_PLANS := {
    1: [{"slot": 0, "unit_id": "possum_flop", "star": 1}, ...],
    ...
    8: [... 5 × star 2 ...],
}
```

而项目已经有 `data/stages/`（8 个组合测试关）、`data/units/`、`data/skills/`、`data/habits/`、`data/combos/`、`data/events/`，并明确写着「棋子 / 技能 / 系伤 / 组合 / 商店事件 / 测试关数据文件（不写死在逻辑里）」。

## 影响

- 调难度（P0-04）必须改代码 → 过 lint + CI + PR，一次平衡性微调的成本被放大成一次提交；
- 敌阵和 `data/units` 的 id 是**无校验的字符串引用**，写错只会在 `Battle.place()` 的 `assert` 里炸（release 版直接跳过 assert）；
- 想做多套关卡/多难度无路可走。

## 建议

- 新增 `data/stages/run_lean.json`（或 `data/enemy_plans/round_1..8.json`）：

```json
{ "rounds": [ { "round": 1, "units": [{"slot":0,"unit_id":"possum_flop","star":1}] }, ... ] }
```

- `StageCatalog`（已有）加 `load_enemy_plans()`，`_enemy_plan_for_round()` 读它；
- 加载时校验 `unit_id` 存在 + `star ∈ 1..3` + `slot ∈ 0..4`，非法直接报错退出；
- 探针（`evidence/difficulty_probe.gd`）改成可指定 `stages` 文件路径，便于 A/B 两套曲线。

## 验收标准

改敌阵只改 JSON；`_ENEMY_PLANS` 从 `run_loop.gd` 消失；非法 `unit_id` 在启动时报可读错误。
