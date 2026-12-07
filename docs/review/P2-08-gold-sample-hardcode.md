# P2-08 view 层给单只棋子开「金样」硬编码

- **优先级**：P2（与「规则层不打补丁」同源的坏味道，只是换到了表现层）
- **位置**：`view/run_demo.gd:7 GOLD_WET_TOWEL`、`:804`；`view/feedback_scheduler.gd:212 _append_gold_wet_towel`
- **状态**：未修

## 现状

```gdscript
const GOLD_WET_TOWEL := true   ## 金样：三星信息链仅 view 编排，不改 sim
...
_feedback.schedule(batch, {"skill_names": ..., "speed": _speed, "gold_wet_towel": GOLD_WET_TOWEL})
```

`FeedbackScheduler._append_gold_wet_towel()` 里对 `skill_id == "wet_towel"` 做了一整套特制演出（湿毛巾三星信息链）。

## 影响

- 项目原则是「表现层按动画表挂钩，不为单个角色打补丁」（`view/README.md`），这条是直接在表现层给单只棋子开小灶；
- 关掉它需要改代码 + 重新出包，不能配置；
- 以后每只棋子想要「特制演出」都会走同一条路 → 表现层逐渐长成第二个 patch 农场。

## 建议

- 把「哪个技能的反馈需要额外编排」下沉到数据：`data/skills/wet_towel.json` 加 `"feedback": {"gold": true, "bubbles": [...]}`，或独立的 `data/feedback/overrides.json`；
- `FeedbackScheduler` 只按数据决定是否走金样分支，不再硬编码 `skill_id == "wet_towel"`；
- 若短时间不打算做通用机制，就把这个常量删掉、默认关，等有第二例再抽象（**一个特例不值得一套机制，但也不该留成隐式常量**）。

## 验收标准

`grep -rn "GOLD_WET_TOWEL\|gold_wet_towel" view/` 为空；湿毛巾的特制演出由数据开关控制。
