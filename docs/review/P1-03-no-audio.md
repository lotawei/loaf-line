# P1-03 全项目零音频，美术契约的拟声词没接

- **优先级**：P1（萌系战斗没打击音，手感直接砍半；性价比最高的一项）
- **位置**：`project.godot`（无 `[audio]` 配置）、`art/README.md` / 根 `README.md` 的拟声词契约
- **状态**：未修

## 现状

```
grep -rn "AudioStream\|AudioServer\|AudioStreamPlayer\|\.wav\|\.ogg" --include=*.gd --include=*.tscn .
→ 0 命中（不含 addons）
```

而美术契约明确写了：攻击 `yi-ha / yahu`、受击 `uwa`、倒下 `puu`、可爱技能 `fuwa / nyah / poyo`。

## 影响

- 战斗只剩 0.55s 一拍的静默跳字，demo 的「萌」几乎全部依赖文字和像素图。
- `FeedbackScheduler` 已经有 `bubble / float_number / squash / haptic` 等指令通道，缺的只是 `sfx` 一种 kind。

## 建议

- `FeedbackScheduler.schedule()` 增加 `{"kind": "sfx", "id": "hit|attack|faint|skill:<id>"}`；
- `view` 侧加一个 `AudioBus` 单例（`AudioStreamPlayer` 池，4~6 个，避免同帧抢声道），映射 `data/audio/sfx.json`；
- 素材先用免费/自制短音占位（0.1~0.3s），6 只棋子 6 类音效 ≈ 20 个文件，一天能到位；
- BGM 可后置，但**至少要有攻击/受击/倒下三种**，否则「打起来了」这件事在手机上感知不到。

## 验收标准

开战后每拍至少能听到攻击音；受击与倒下音与 `hit/faint` 事件 1:1；静音开关可用。
