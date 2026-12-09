# P0-03 毛茸茸 4 层「毛墙分摊」只发事件不改血（假绿）

- **优先级**：P0（比没实现更糟：UI 有反馈、日志有记录、测试会绿）
- **位置**：`sim/habit_runtime.gd:484-515 _wool_wall_share`
- **状态**：**已修（2026-12-08）** —— `_wool_wall_share` 注入 `_deal_damage` 回调，分摊伤害真扣在相邻毛茸茸身上，不再只发事件。

## 现象

```gdscript
var share: int = amount / 2
var remain: int = amount - share
...
if dmg > 0 and attacker != null:
    # 直接改血由 battle 处理较安全；这里仅减主目标承担量
    pass
...
_emit_habit("wool_wall_share", {...})   # 事件照发
return remain
```

`return remain` 让主目标少挨一半，但 `share` 那一半**没有人真的挨**——`sim/battle.gd` 侧没有对应接收方，邻居毛茸茸的 `hp` 不变。

## 影响

- 数据里 `fluffy.json` tier 4 的 `wool_wall_share {share_ratio: 0.5}` 等于「主目标永久减伤 50%，且不付任何代价」，是**隐性超模**，与设计意图（分摊给邻居）相反。
- 任何按「事件已发出」写的断言都会通过，属于典型的 `pass` 占位假绿。

## 建议

两种走向二选一，别停在中态：

1. **实现**：在 `battle._apply_damage()` 里给 `wool_wall_share` 返回结构（或回调）真正对邻居 `_deal_direct()`；
2. **摘掉**：从 `data/habits/fluffy.json` 移除该效果，等有预算再做。

同时把「事件发出 ≠ 状态改变」的验收口径写进组合关用例：断言邻居 `hp` 下降量。

## 验收标准

摆 4 只毛茸茸（触发 tier 4）挨一次 4 点伤害：相邻毛茸茸 hp 合计下降 2，主目标下降 2；或该效果已从数据中移除。
