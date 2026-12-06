# ENG-02 测试退出 833 实例泄漏（测试卫生，非运行时泄漏）

- **优先级**：ENG（低；但不修以后真泄漏看不见）
- **位置**：`tests/unit/*`（尤其是实例化场景的 3 个用例）
- **状态**：未修

## 现状

GUT 全绿，但退出尾部：

```
WARNING: 833 ObjectDB instances were leaked at exit
ERROR:   8 resources still in use at exit
```

用 `--verbose` 看，泄漏主体是 `RefCounted`（refcount 1~2）与 `GDScript`（refcount 46~274）。

## 判断（重要，别误报成 P0）

这**不是运行时泄漏**。典型成因是测试里：

```gdscript
var demo: Node = preload("res://view/run_demo.tscn").instantiate()
add_child(demo)
...
demo.queue_free()          # 用例结束，没有 await 一帧
```

`queue_free()` 要到帧末才真正释放，GUT 用例同步结束 → 节点与其持有的 `_feedback/_fx/_hooks/_run/_catalog` 全部挂在退出时刻。`GDScript` 的 refcount 高是因为脚本被这些活着的实例引用。

## 建议

- 统一写成：

```gdscript
add_child_autofree(demo)     # GUT 自带
# 或
demo.queue_free()
await get_tree().process_frame
```

- 加一个 CI 断言：GUT 输出里 `Leaked instance` 数量必须为 0（GUT 有 `-gconfig` 选项，也可以用 `grep` 兜）。这样以后**真的**有泄漏时会红。
- `RefCounted` 泄漏如果清完测试还在，才说明是 `Signal` 持有 `Callable` 的环（Godot 不回收引用环），那时再查 `connect` 未 `disconnect`。

## 验收标准

`run_tests.sh` 输出 `Leaked instance` 计数为 0，并纳入 CI 断言。
