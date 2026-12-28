# 关卡数据

## 组合测试关

八个组合的脚本对局（JSON），可在模拟层加载、摆位、步进并单测。不是完整冒险或商店流程。

字段：`id` / `name` / `combo_id` / `player` / `enemy`。站位用 `front_left` 等名字。可选 `hp` 用于脚本开局血量（例如把装死线压到翻肚皮窗口），不改棋子数据草案。

组合关放在 `data/stages/*.json`，`StageCatalog.load_all()` 读取带 `id` 的顶层 json（不递归子目录）。

## 正式关卡（一等数据对象）：`data/stages/runs/`

正式关卡在 `data/stages/runs/` 子目录，避免被组合关加载器当成第 9 个组合关：

- `runs/index.json`：顺序索引 `{ "schema_version": 1, "stages": ["stage_1", "stage_2", "stage_1_hard"] }`；`order` 与索引顺序一致。
- `runs/stage_1.json`：正式关 1「午睡公园·第一站」（**6 回合 / 6 胜**，`unit_pool: pool_24`，`economy.overrides.starting_hearts: 5`，5 条事件全开）。
- `runs/stage_2.json`：正式关 2「夕照河堤·第二站」（`order: 2`，同样 **6 回合 / 5 心**，事件裁为 4 条：box_delivery / nap_bell / shower / treat_sale；敌阵（R4~R6 五只多 2★）与货架权重更硬：90/9/1 → 56/31/13；**专属关卡规则** `modifier: {type: "evening_shower", params: {rounds: [2, 6], wet_beats: 1}}`「夕照阵雨」——命中回合开战时双方全场挂湿 N 拍 + 双方后排 3 格登记水洼，实现 `sim/stage_modifiers.gd`（确定性、不消耗随机流、复用现有原语），选关卡显示摘要 `stage.modifier.*`）。
- `runs/stage_1_hard.json`：可选困难关「午睡公园·加练场」（`order: 3`、`hard: true`、`unlock_after: "stage_1"`；**6 回合 / 5 心**，事件裁为 3 条：box_delivery / nap_bell / shower；敌阵星数 5→7→8→8→8→9（R1 3 只），权重更硬：92/7/1 → 86/12/2 → 78/18/4 → 70/23/7 → 62/28/10 → 58/30/12）。**不在线性主线链**（`StageService.next_stage_id` 跳过带 `unlock_after` 的关），通关 `stage_1` 时 `stages_unlocked_by("stage_1")` = `[stage_2, stage_1_hard]` 一起解锁。
- **解锁**：`StageService.is_unlocked(id, meta)` 判 `order <= 1` 或 `meta.unlocked_stages` 含该 id；通关时 `GameSave.finish_run(cleared, round_index, stage_id)` 按 `StageService.stages_unlocked_by(stage_id)` 解锁（线性下一关 + `unlock_after` 指向本关的分支关）。`unlock_after_of(id)` 读数据的显式解锁条件。断点快照带 `stage_id`（`RunSnapshot.restore` 换回对应关卡表；旧快照/坏 id 不崩）。选关页见 `view/stage_select_screen.gd` + 路由 `stage_select`（困难关摘要显示「困难 · 6 回合 · 5 心 · 事件 3 条」，锁定提示优先读 `unlock_after` 指向的关名）。

正式关结构：
  - `schema_version` / `id`（与文件名一致）/ `name` / `order` / `unit_pool`（`data/roster/<id>.json`）
  - `hard`（可选 bool，困难关标 `true`，选关页用「困难」替代「第 N 站」）/ `unlock_after`（可选关卡 id：显式解锁条件，必须存在于 `runs/`、不能指向自己；带它的关不参与 `next_stage_id` 线性链）
  - `economy.overrides`：可选白名单（`starting_gold, gold_per_round, gold_per_win, starting_hearts, reroll_cost, interest_per_stack, interest_cap, sell_refund_floor`）；**禁止** `wins_to_clear`、`shop_slot_count`、`bench_slot_count`、`rarity_price`
  - `events`：可选 `enabled`（事件 id 列表，必须存在且 `enabled: true`；运行时可抽事件 = 本列表 ∩ data 里 `enabled:true`，缺省 = 全部已启用事件；`stage_1` 列全 5 条）/ `per_round`（0 或 1）
  - `rounds[]`：1~12 条，`round` 连续 1..N；每回合显式写 `enemy`（`slot` 0~4 不重复、`unit_id` 必须存在、`star` 1~3）与 `shop_weights`（长度 3 的 `[common, uncommon, rare]`，全 ≥ 0、和 > 0）；**关长度 = `rounds.length`（stage_1 = 6 档 = 6 胜通关）**；败场推进到超过关长时 `StageTables` 夹到第 6 档（敌阵 / 权重复用最终档，不会空敌阵白送胜）
  - `modifier`：可选关卡专属规则 `{type, params}`（`type` 走 `sim/stage_modifiers.gd` 的 `StageModifiers.TYPES` 白名单，当前只有 `evening_shower`；`params` 只允许 `rounds`（整数回合号数组、非空、不重复、1..rounds.length）与 `wet_beats`（1~3），由 `StageSchema` 校验；`stage_1` / `stage_1_hard` 无此字段；`StageTables.modifier()` 读表，`RunBattleFlow.begin_battle` 一行薄接入 `StageModifiers.apply_battle_opening(host)`）
  - `clear`：v1 只允许 `{"type": "win_all_rounds"}`
  - `rewards`：可选，只放本关独有奖励 `gold_on_clear`（0 = 现状）；不放 `gold_per_win`（仍在 `data/balance/economy.json`）

校验器唯一一份在 `sim/stage_schema.gd`（`StageSchema`），`StageCatalog.load_run_stage()` 与 `scripts/validate_stage_data.gd` 都走它；`python3 scripts/stage_tool.py validate` 通过 subprocess 调同一校验器。改关卡后跑：

```
python3 scripts/stage_tool.py validate
python3 scripts/stage_tool.py stats stage_1
```

旧 `enemy_plans.json` / `shop_weights.json` 已并入 `runs/stage_1.json` 并删除；`RunLoop` 读表失败会 `push_error`（debug 下 assert），不再有内置兑底表或兜底敌阵。
