# 组合测试关

八个组合的脚本对局（JSON），可在模拟层加载、摆位、步进并单测。不是完整冒险或商店流程。

字段：`id` / `name` / `combo_id` / `player` / `enemy`。站位用 `front_left` 等名字。可选 `hp` 用于脚本开局血量（例如把装死线压到翻肚皮窗口），不改棋子数据草案。

## 精益环表（不参与组合关加载）

这两个文件没有 `id`，`StageCatalog.load_all()` 不会把它们当测试关，只由 `RunLoop` 读：

- `enemy_plans.json`：`rounds` 为 `回合号 → [{slot, unit_id, star}, ...]`，即每回合预定敌阵。`slot` 是棋盘 0~4。
- `shop_weights.json`：`weights` 为按回合爬升的 `[common, uncommon, rare]` 权重档位；`RunLoop` 沿用旧索引（回合 1 落在第 2 档，超出取最后一档）。

