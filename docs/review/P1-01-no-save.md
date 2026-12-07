# P1-01 没有任何存档，一局进度关掉就归零

- **优先级**：P1（试玩版第一条 bug 报告会是它）
- **位置**：`platform/save_store.gd`
- **状态**：未修（占位实现）

## 现状

```gdscript
func save(_slot: String, _payload: Dictionary) -> Error:
    return ERR_UNAVAILABLE
func load(_slot: String) -> Dictionary:
    return {}
func clear(_slot: String) -> Error:
    return ERR_UNAVAILABLE
```

全项目没有任何调用方，`RunLoop` 状态只活在内存。

## 影响

手机切后台被杀、来电、系统回收 → 一局进度归零。而当前一局是 8 回合 × 多场战斗，玩家会认为「白玩了 20 分钟」。

## 建议

- 试玩版的最小实现就够：`user://run.json`，在 `return_to_shop()` 成功后写一次、`_ready()` 探测到文件则续局、`RUN_CLEAR / RUN_OVER` 后清档。
- 序列化**只存 `RunLoop` 的可恢复字段**：`seed / round_index / gold / hearts / wins / bench / field`（`{unit_id, star}` 数组即可）；`Battle` 不存——中途退出就当本场放弃（现有 `forfeit_battle()` 语义）。
- 版本号写进文件（`{"v":1,...}`），避免以后加字段读旧档崩。
- 顺手把 `SaveStore` 从 `RefCounted` 静态方法改成实例接口，`RunLoop` 注入，便于测试用假实现。

## 验收标准

跑一局到第 3 回合商店 → 杀进程重开 → 金币/心/阵容/回合数完全一致；通关后重开是全新一局。
