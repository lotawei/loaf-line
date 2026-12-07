# P1-04 创可贴有文案无规则（`bandage_rules_applied=false`）

- **优先级**：P1（文案承诺了玩家会去验证的行为）
- **位置**：`sim/run_loop.gd:20 BANDAGE_COPY`、`:260 bandage_rules_applied`、`:508 结算赋值
- **状态**：未修（README 已声明「规则数据尚未落到 sim」）

## 现状

落败结算会展示：

> 阵亡的棋子带着创可贴回备战席：下场开局少一点血，但技能更容易触发。

但 `settle_info()` 里 `bandage_rules_applied` 恒为 `false`，sim 里没有任何创可贴相关字段/逻辑，下一场开局也**没有任何数值变化**。

## 影响

- 试玩玩家看到这句话会去验证 → 发现没发生 → 判定为 bug，而不是「未实现」。
- 同一句文案还出现在 `test_ui_contract_flow.gd` 的断言里，看起来像「已实现的功能被测试保护着」。

## 建议

三选一，别留在中态：

1. **实现**：next run 给阵亡单位加 `bandage` 标记（`{"hp_penalty":1,"skill_trigger_bonus":1}`），`_place_starred()` 时扣血、`SkillRuntime` 判定时加成；
2. **改文案**：改成玩家能验证的真话，例如「阵亡的棋子会在下一场以残血归队」并同步实现；
3. **摘掉**：结算不展示该句（`consequence` 留空），`BANDAGE_COPY` 删除，测试断言同步去掉。

## 验收标准

选 1/2：落败后下一场，阵亡单位开局 hp 确实少 1（或技能触发次数确实 +1），`bandage_rules_applied=true`；选 3：结算页不出现该句。
