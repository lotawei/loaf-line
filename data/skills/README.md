# 技能数据

技能触发、目标、效果放于此目录（JSON）。模拟层按 `trigger` 挂钩，表现层只消费事件名。不为单只角色在规则层打补丁。

`trigger`：`after_basic_attack` / `on_lethal` / `on_battle_start_or_ally_hurt` / `on_front_ally_hit` / `as_action` / `on_battle_start` / `on_hit_taken`。

可选字段：

- `vfx`：表现层播哪套特效。目前可选 `slash_arc`（弧线斩击）/ `impact_burst`（命中星爆）/ `heal_rise`（上浮柔光）/ `shield_ping`（护盾半环）。**可省略**：省略或写了未登记的值，表现层回退到按事件类型的默认特效，不影响技能出手。表现层实现在 `view/vfx_library.gd`，数据里只放 id。
- `act_interval`：每隔 N 次行动机会才打出（树懒年糕两拍才打一下）。
- `start_effects`：开战时的场上物或准备效果（毛线球出场）。
- `revive_effects`：装死爬起时的效果（狸猫饱嗝）。

未写进数据、而由草案补齐的定性数值（策划未给精确数字时）：治疗 / 护盾 1、推迟 1 拍、雨衣减伤与溅湿 2 拍、泡澡减伤 2、舔醒反击伤害为攻击 +1、送信短暂效果暂用 1 点护盾（饰品系统后置）。兔兔拖鞋「装死半拍」按 1 拍实现。三星改模用技能 JSON 的 by_star 字段合并效果（整排/两次/护盾/减伤一拍/犹豫/分给两只/回弹等），不为单只角色写死 sim 分支。
