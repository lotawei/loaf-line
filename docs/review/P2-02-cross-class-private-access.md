# P2-02 跨类 `_` 私有访问，技能效果无法单独测

- **优先级**：P2（决定「117 个测试」的真实含金量）
- **位置**：`sim/skill_runtime.gd:53,69,239,244,313,567` 等（`_battle._emit` / `_battle._habits._drop_fur` / `_battle._deal_skill_damage` / `_battle._select_enemy_front`）；反向 `sim/battle.gd:132,137,141,605`
- **状态**：未修

## 现状

`SkillRuntime` 是「通用技能解释器」，但它对 `Battle` 的调用几乎全是私有成员：

```gdscript
_battle._emit({...})
_battle._habits._drop_fur(target)
_battle._habits._register_token("yarn", ...)
_battle._deal_skill_damage(actor, target, amount)
_battle._select_enemy_front(actor.side, false)
_battle._other_side(actor.side)
```

`Battle` 反向也一样：`actor._is_hidden()`、`actor._tick_hide()`、`actor._mark_bath_skipped()`。

GDScript 的 `_` 只是**约定**，能跑，但等于模块边界不存在。

## 影响

- **技能效果无法单测**：想验证「湿毛巾给前排挂水洼」，必须先 `new Battle` + `place` 双方 + `start()`，这也是为什么 117 个用例里没有一个只测技能。
- 改 `HabitRuntime` 的内部方法名会**静默打断** 6 个技能效果，编译器不报错（GDScript 动态派发），只能靠跑组合关发现。
- `SkillRuntime` 知道 `Battle` 的选目标策略细节，想换选敌规则（比如以后加嘲讽）要同时改两个类。

## 建议

定义一个薄接口（GDScript 里就是一组公共方法约定，可选 `class_name BattleApi`）：

```
emit(event) / deal_damage(actor,target,amount) / habits() -> HabitApi
select_target(side, key) -> Combatant / other_side(side)
```

- `SkillRuntime` 只依赖这层；`_habits._drop_fur` 提升为 `habits().drop_fur()`。
- `Combatant` 的 `is_hidden() / is_slipper() / is_bathing()` 去掉下划线（它们本来就是给外部查的）。
- 补 3~5 条「单技能单测」：用假 Battle（只记录调用）断言效果列表 → 验证 schema 拼写，成本很低。

## 验收标准

`grep -rn "_battle\._" sim/ | grep -v "^sim/battle.gd"` 结果为空；存在不依赖真 `Battle` 的技能单测。
