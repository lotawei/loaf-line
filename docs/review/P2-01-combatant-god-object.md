# P2-01 `Combatant` 被单只单位私有机制撑爆（30+ 布尔量）

- **优先级**：P2（架构债，按「以后加第 25 只棋子有多痛」排序第一）
- **位置**：`sim/combatant.gd:17-39`（字段）、`:42-77 setup()`
- **状态**：未修

## 现状

```gdscript
var _play_dead_used, _play_dead, _play_dead_beats, _revive_hp, _habit_play_dead
var _shield, _stretch_ready, _acted, _just_yawned
var _hidden, _hidden_beats, _squeezed
var _bathing, _bath_skipped, _bath_damage_reduce, _bath_spill
var _slipper, _slipper_used, _hanging, _charged
var _last_attacker_side, _last_attacker_slot
```

每一个都对应**单只棋子的一种特定机制**：`_slipper`=兔兔拖鞋、`_bathing`=海豹浴缸、`_squeezed`=纸箱挤挤、`_hanging`=蜜袋鼯送信、`_charged`=蓄力拍技能、`_stretch_ready`=伸懒腰。

而项目自己的原则（根 `README.md`）是：

> 技能按通用 `trigger` / `effects` 解释，不为单只角色在规则层打补丁。

`_statuses` 字典已经存在（`apply_status/has_status`），这些旗标本可以都走它。

## 影响

- 加一只新棋子 = 改 `Combatant` + `Battle` + `SkillRuntime` **三个共享文件**，并且要记得在 `setup()` 里重置新字段（现在 27 行重置代码，漏一行就是跨局状态污染）。
- `Battle._resolve_actor_turn()`（`battle.gd:117-153`）已经变成一串 `if actor._is_hidden() / _is_slipper() / _is_bathing()` 的特例分支，而不是通用的「状态跳过行动」。
- 单测无法覆盖「新增单位」，只能靠组合关用例碰运气。

## 建议（渐进式，不必一次重写）

1. 把 `_slipper / _bathing / _hanging / _squeezed / _hidden` 迁移到 `_statuses`（它们本来就是「持续 N 拍的状态」），保留少量**真正属于单位的**（`_shield`、`_last_attacker`）。
2. `Battle._resolve_actor_turn()` 收敛成：`for s in skip_states: if actor.has_status(s): 跳过并 tick`。
3. 结算/伤害修正在 `apply_status` 的 metadata 里带参数（`{"beats":2,"damage_reduce":2}`），而不是新字段。

## 验收标准

新增一只「进入 2 拍不可选中状态」的棋子时，只需改 `data/skills/*.json`（+ 必要时一个通用 effect 类型），不改 `Combatant`。
