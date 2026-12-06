# 表现层（view）

只播放模拟层状态。通过 tick / hit / cancel 钩子挂动画表，不为单个角色在规则层打补丁。

本目录放场景、精灵、动画绑定；不写战斗规则。

## 界面契约（run_demo.tscn）

对齐美化稿四屏：**商店 → 上阵 → 战场 → 结算**。正式对战场设计视口 **720×1560**。

```bash
godot --path .
```

- 商店：事件「接受 1 金 / 跳过」（未默认生效）、阵容预览前 2 上后 3 下、货架、主 CTA「去上阵」
- 上阵：敌方「布阵中」、备战 6、回商店 / 开战；站位与战场一致
- 战场：底栏仅「暂停」+「速度」；打开暂停时藏底栏，面板提供「继续」与「放弃本场（掉 1 心）」（走既有落败结算）
- 上阵：敌方半场显示「布阵中」，不画成「空」
- 结算：中途「本场胜利 / 本场落败」主按钮「回商店」；终局「本趟通关 / 冒险失败」主按钮「再来一局」；创可贴官方句有则显示、无则不空行
- 正式 64×64 精灵：`art/units/<id>/` 五态横条表 + `animation.json`（idle 循环 / attack / skill / hit / faint 停末帧；概念 maps-v2 不当战斗精灵）
- 反馈消费对齐调度器：`kind`（bubble / float_number / status_icon / pose / squash / decal / haptic）
- AnimHooks 仅用 tick / hit / cancel；不调用不存在的 `on_event`
- 创可贴规则数据仍未落 sim：只展示文案，`bandage_rules_applied=false`
