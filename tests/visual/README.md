# 视觉回归（golden image）

改 UI 之后不用人肉看图：`scripts/visual_check.sh --check` 会真渲染六屏（标题 / 带队人 /
商店 / 布阵 / 战斗 / 结算），和已批准的基准图逐像素比对，超阈值就 exit 1 并写出差异图。

## 命令

```bash
scripts/visual_check.sh --check               # 比对（默认就是 --check）
scripts/visual_check.sh --update              # 看完改动没问题：重拍并写入基准
scripts/visual_check.sh --verify-determinism  # 同一份代码连拍两次：必须 0 像素差
scripts/visual_check.sh --only=shop,lineup    # 只跑其中几屏
GODOT_BIN=/path/to/godot scripts/visual_check.sh --check
```

依赖：Godot 4.7（真渲染，不能 `--headless`）+ `python3`（Pillow、numpy）。

## 基准放在哪

- `tests/visual/golden/<screen>.png` —— 小基准进仓库。
- 单张 > `max_repo_golden_bytes`（默认 500KB）的大基准自动放
  `../loaf-line-artifacts/visual-check/golden/<screen>.png`（比对时两处都找；`--update`
  会根据大小自动决定去留，仓库里只留小图）。
- 当前这次拍的六屏留在 `artifacts/visual/current/`（gitignore），失败时差异图在
  `artifacts/visual/diff_<screen>.png`（当前图压暗 + 差异像素涂洋红），汇总在
  `artifacts/visual/report.json`。

## 阈值（`tests/visual/thresholds.json`）

```json
{
  "max_diff_ratio": 0.001,     // 差异像素占比 ≤ 0.1%
  "max_channel_delta": 24,     // 且不允许任何单像素通道色差 > 24
  "max_repo_golden_bytes": 512000,
  "overrides": {}              // 可按屏覆盖：{"settle": {"max_channel_delta": 40}}
}
```

两个条件同时满足才算 PASS。报告行格式：
`screen PASS/FAIL diff_px=N/total (x.xxxx% ≤ 0.1%) bbox=[x0,y0,x1,y1] max_delta=D (≤ 24)`。

## 为什么连拍两次是 0 差异（确定性）

`scripts/visual_capture.gd` 冻的是 `SceneTree.paused = true`，不是 `Engine.time_scale = 0`：
实测 `time_scale = 0` 时 `_process(delta)` 的 delta 仍按真实时间走（9 帧累计 0.14s），
星级光晕 / 待机帧的呼吸动画会继续跑，两次截图像素就不一样（改前实测 lineup 605px、
battle 3886px、settle 140px 的差异）。暂停整棵树后默认 PAUSABLE 节点的 `_process`
不再被调用，渲染与布局照常、动画停在 `_age = 0`；结算卡的弹入 tween 停住后再按终值
统一 `scale = 1 / modulate = 白`。

当前实测：六屏 × 2 次独立进程，PNG sha256 完全一致、`diff_px = 0`（见
`--verify-determinism` 输出）。

## 基准更新流程

1. 改 UI → `scripts/visual_check.sh --check`，看 diff 图确认是预期改动；
2. `scripts/visual_check.sh --update` 写新基准，连同代码一起提交；
3. 提交前建议再跑一次 `--verify-determinism`（确定性坏了回归就是噪声）。

## 注意

- 基准截的是**当前工作树**的渲染结果。写基准时如果仓库里还有别的未提交 UI 改动
  （例如场地 / 棋盘重做、背景图替换），基准里会带上它们；那部分落地或回退后需要
  `--update` 重拍，否则 `--check` 会红在别人的改动上。
- 不要把 golden 当“像素风格验收”：它只回答「和上次批准的样子有没有变」。
