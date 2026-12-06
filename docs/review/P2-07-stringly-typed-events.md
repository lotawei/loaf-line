# P2-07 事件全是字符串键 + `match` 默认分支吞错

- **优先级**：P2（P0-03 就是被这套结构放过去的）
- **位置**：`sim/skill_runtime.gd:213-291 _apply_effect`、`:216 match etype`、`:625 match key`；`sim/battle.gd:565 _emit`；`sim/habit_runtime.gd` 全部 effect 判断
- **状态**：未修

## 现状

技能/系伤/事件/UI 反馈四条链路都靠裸字符串字典流转：

```gdscript
match str(effect.get("type", "")):
    "damage_enemy_front", "damage_attack_target", "damage_enemy_back": ...
    "heal_self": ...
    _:
        result = context_target        # 未知类型 → 静默无效果
```

事件同理：`{"type": "fur_block", ...}`，消费端 `match etype: ... _: pass`。

## 影响

- JSON 里把 `fur_block` 写成 `fur_blok` → **没有任何报错**，游戏静默少一个机制，测试还可能因为其它断言通过而绿（P0-03 的 `pass` 分支同理）。
- IDE 无法补全/跳转，改一个类型名要全库搜字符串。
- 事件契约（sim → view）没有单一事实来源，`feedback_scheduler` 与 `battle` 各写一份字符串。

## 建议（不需要上静态类型，两步就够）

1. **常量表**：`const Ev := { TICK="tick", HIT="hit", FUR_BLOCK="fur_block", ... }`（或 `StringName` 常量），`_emit(Ev.HIT)` 处统一引用。
2. **加载期校验**：`UnitCatalog.load_all()` 遍历所有 skill/habit/event 的 `type`，对照允许集合，未知即 `push_error` + 测例失败。这一条就能把「拼错静默」彻底堵死。
3. 消费端把 `_:` 从「静默」改成「`push_warning("未知事件 %s")`」，debug 版可见。

## 验收标准

故意把某个 JSON 的 `type` 改错 → 启动即报错（或测试红），而不是静默少效果。
