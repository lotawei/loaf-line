# P2-04 单位卡渲染重复三处 + 每帧字符串 `get_node`

- **优先级**：P2（再写 UI 之前必须先收口）
- **位置**：`view/run_demo.gd:365 _make_unit_card`、`view/main.gd:265 _make_unit_card`、`view/battle_fx.gd:137 paint_battle_card`；路径查找见 `run_demo.gd:603-610`、`battle_fx.gd:137-205`
- **状态**：未修

## 现状

同一个「棋子卡」被造了三遍：

1. `run_demo._make_unit_card()`：手搓 `PanelContainer + VBox + Sprite + Name/Hp/Bar/Status/Decal/Bubble/Float` 7 个子节点；
2. `main._make_unit_card()`：几乎逐行复制；
3. `battle_fx.paint_battle_card()`：每帧用字符串路径改这些子节点：

```gdscript
var hp_l: Label = panel.get_node("VBoxContainer/Hp")
var bar: ProgressBar = panel.get_node("VBoxContainer/Bar")
```

`_paint_idle_card()`（`run_demo.gd:600`）同样每张卡 8 次 `get_node`；一场战斗 10 张卡 × 每拍 → 每拍 80 次字符串解析。

## 影响

- 改一处卡片（加个星级角标 / 状态图标）要在 3 个文件同步，漏一个就视觉不一致；
- 节点名是**字符串契约**：改名不会报错，只会返回 `null` 然后崩在别处（`get_node_or_null("VBoxContainer/Decal")` 已经在防这个了）；
- 每帧 `get_node` 是 Godot 里典型的性能噪音，真机上低端机会掉帧。

## 建议

- 抽 `view/unit_card.gd` + `unit_card.tscn`：内部把 7 个子节点缓存成 `@onready` 变量，对外暴露 `paint(state: Dictionary)` 与 `set_overlays(bubble, float, status)`；
- `run_demo` / `battle_fx` / 未来的 `main` 全部只调 `card.paint(...)`；
- `BattleFx.paint_battle_card()` 瘦身成「组装字典 + 调 paint」，不再碰节点路径。

## 验收标准

全项目 `get_node("VBoxContainer/` 命中为 0；卡片相关代码只存在于 `unit_card.gd` 一处。
