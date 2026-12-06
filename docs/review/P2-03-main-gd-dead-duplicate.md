# P2-03 `view/main.gd`(734 行) 是主场景的死重复副本

- **优先级**：P2（死代码，但会误导后续开发并分叉）
- **位置**：`view/main.gd`、`view/main.tscn`
- **状态**：未修

## 现状

- `project.godot` 的 `run/main_scene = res://view/run_demo.tscn`；`main.tscn` **没有任何引用**（场景、脚本、测试都没有）。
- 但 `main.gd` 是 `run_demo.gd` 的 70% 复制版：同样的 `UNIT_COLORS`、`SLOT_LABELS`、`PLAYER_LINEUP/ENEMY_LINEUP`、`_make_unit_card`、`_present_event`、`_drain_events`、`_refresh_card`、`_skill_name_map`。
- 本地运行说明文档甚至专门写了一句：**「官方启动场景：`view/run_demo.tscn`（不要改回 `main.tscn`）」** ——说明已经踩过一次。

## 影响

- 两份 UI 会分叉：改卡片样式只改一处，另一处变成「看起来一样但其实是旧逻辑」的陷阱。
- `git ls-files` 里它仍在，任何「全局搜索某段逻辑」都会命中两份，读代码成本翻倍。
- CI 的 lint 会保护它，维护成本持续存在。

## 建议

- 直接删除 `main.gd` / `main.gd.uid` / `main.tscn`（git 里有历史，想找回随时可 `git show`）；
- 若确实需要「5v5 固定阵容快速看战斗」这个自用入口，保留为 `view/debug_battle.tscn` 并在 `view/README.md` 注明「仅开发用，不是交付路径」，同时抽走重复的单位卡渲染（见 P2-04）。

## 验收标准

`view/` 下只剩一个可运行的入口场景；`git grep "main.tscn"` 无命中。
