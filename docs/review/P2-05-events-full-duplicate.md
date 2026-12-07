# P2-05 `events()` 每拍全量 `duplicate(true)` 且从不裁剪

- **优先级**：P2（现在不卡，长战斗会越来越慢）
- **位置**：`sim/battle.gd:181 events()`、`view/run_demo.gd:787-812 _drain_events`
- **状态**：未修

## 现状

```gdscript
func events() -> Array:
    return _events.duplicate(true)
```

`_drain_events()` **每一拍**都调一次，并用 `_event_cursor` 手动跳过已消费的部分——也就是说，每次都在深拷贝整段历史，然后丢掉 99%。

一次典型战斗事件量（实测卡死局面 100 拍）：

```
tick=100 basic_attack=77 skill=61 hit=61 fur_drop=72 habit=127 heal=61 fur_block=55 ...
≈ 600 事件 / 100 拍 ≈ 6 事件/拍
```

一场 300 拍 ≈ 1800 个 Dictionary，每拍深拷贝一次 → O(n²)。

## 影响

- 低端真机上表现为「战斗越到后面越卡」，但因为 demo 短，容易被归因为「手机不行」；
- `_events` 永不裁剪，内存随战斗时长线性涨（`battle_start` 到 `battle_end` 全程保留）。
- 目前 `×3` 速度（0.18s/拍）下问题最明显。

## 建议

- `events()` 改成 `events_since(cursor: int) -> Array`（只返回切片，且**只做浅拷贝或直接返回只读切片**），`view` 维护 cursor；
- 或者在 `step()` 返回本拍新增事件（`step() -> Array`），从根本上去掉轮询；
- `battle_end` 之后清空 `_events`，UI 需要的收尾信息走 `winner()` / `settle_info()`；
- 加一条用例：`events()` 的调用次数与战斗拍数解耦（不再全量拷贝）。

## 验收标准

一场 300 拍战斗，单拍事件消费耗时随拍数**不增长**（可用 `Time.get_ticks_usec()` 在 headless 里量）。
