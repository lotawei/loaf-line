# P1-02 iOS 触觉壳只写 log，真机无震动

- **优先级**：P1（做了一半的能力比没有更误导）
- **位置**：`platform/ios_shell.gd:36-45 play_haptic`；`tests/unit/test_ios_haptic.gd`
- **状态**：未修

## 现状

```gdscript
func play_haptic(kind: StringName) -> void:
    if not haptic_enabled: return
    var key := String(kind)
    if not ALLOWED_HAPTICS.has(key): return
    _haptic_log.append(key)
    if not is_ios(): return
    ## iOS 桥接后置：UIImpactFeedbackStyle* / UINotificationFeedbackType*
```

即使 `is_ios()` 为真，也只是**掉进注释然后返回**。而 `test_ios_haptic.gd` 断言的是 `haptic_log()`，所以测试绿、玩家摸不到。

## 影响

- `FeedbackScheduler._push_haptic()` 每条「light / medium / rigid」指令都在空转，战斗手感的半条腿是假的。
- 文档/README 里「iOS 触觉壳已接」的表述会误导排期。

## 建议

二选一，别留中态：

1. **接**：Godot iOS 原生桥（`ios` plugin 或 `godot-cpp` 里的 `UIImpactFeedbackGenerator`），`play_haptic` 在 `is_ios()` 分支真正调用；桌面保持 no-op。
2. **摘**：把 `IosShell` 从 demo 路径移除（`run_demo` 不再注入 `_shell`），`FeedbackScheduler` 的 haptic 指令保留但 UI 不消费；测试改成断言「不合规 kind 被过滤」这类纯逻辑，不再暗示有触觉。

建议先做 2 保住交付，触觉排到下一版。

## 验收标准

选 1：真机 `UIImpactFeedbackGenerator` 有可感知震动；选 2：仓库里不再有「触觉已接」的表述，且 `run_demo` 不依赖 `IosShell`。
