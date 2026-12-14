# scripts 工具说明

## 视觉回归（截图对比）

```bash
scripts/visual_check.sh --check               # 六屏逐像素比对基准（默认）
scripts/visual_check.sh --update              # 重拍并写基准
scripts/visual_check.sh --verify-determinism  # 连拍两次必须 0 像素差
scripts/visual_check.sh --only=shop,lineup    # 只跑部分屏
```

- 截图：`scripts/visual_capture.gd`（Godot 真渲染 720×1560，六屏：title / leader /
  shop / lineup / battle / settle）。`SceneTree.paused = true` 冻结动画相位，
  `Engine.time_scale = 0` 冻不住 `_process(delta)`——别改回去。
- 比对：`scripts/visual_check.py`（Pillow+numpy），阈值 `tests/visual/thresholds.json`，
  细则见 `tests/visual/README.md`。
- 大基准（>500KB）自动放 `../loaf-line-artifacts/visual-check/golden/`，不进仓库。
- 不塞进 GUT（GUT 是 headless，视觉回归必须真渲染）；CI 里也没挂，原因同上 +
  当前基准依赖工作树里的底图，等场地改动落地后可按需在 `.github/workflows/ci.yml` 加一步。

## 战斗回放录屏（Godot Movie Maker）

```bash
python3 scripts/visual_movie.py               # 默认 seed=7，产物写到 ../loaf-line-artifacts/visual-check/
python3 scripts/visual_movie.py --seed=7 --out=/tmp/movie-test
```

产物（默认 `/Users/work/loaf-line-artifacts/visual-check/`）：

| 文件 | 内容 |
| --- | --- |
| `run.mp4` | 720×1560 @ 60fps H.264+AAC，一整场战斗（约 5.6s：6 拍，含 4 次普攻） |
| `contact_sheet.png` | 普攻那一拍的 12 帧关键帧拼图（起手→冲刺→命中星花→白闪→屏震/顿帧→伤害数字→回弹收势），每格带帧号 / 时间 / 阶段标注 |
| `markers.json` | 每拍起始帧 + 事件清单 + 抽帧用到的实际帧号（时序对照用，不是手标） |

- 录制脚本：`scripts/visual_battle_movie.gd`（SceneTree）。固定 seed=7、阵容
  仓鼠跑轮 2★ + 柯基屁股 2★（每拍基本都有 plain `basic_attack`），自动跳过商店事件 →
  上阵 → `_on_fight()`，按拍跑到战斗结束再停 1s，然后 `quit(0)` 收尾。
- 为什么 PNG 序列再压 mp4：Movie Maker 直接写 `.avi` 是 MJPEG 大文件，写 `.png`
  序列后 `ffmpeg -crf 20` 更小也更稳；`visual_movie.py` 自动抽帧拼图。
- 为什么临时工程副本：`project.godot` 的 `window_width_override=360` 会让 Movie Maker
  按 360×780 写帧（`--resolution` 也盖不过）；`visual_movie.py` 在 `$TMPDIR` 里用符号
  链接搭一个工程副本、只删掉这两行 override，录出来才是 720×1560，仓库文件不动。
- 时序注意：Movie Maker 帧步长固定 1/60s，但顿帧（`VfxImpact.hitstop`）的看门狗按真实
  毫秒判定，非实时录制时每拍起点会有 ±2 帧抖动（不影响出什么画面）；抽帧标签以当次
  `markers.json` 的拍点为准。
- 手工直接跑（不用 python 驱动）：

```bash
godot --path . --fixed-fps 60 --write-movie /tmp/loaf-movie/frame.png \
  -s scripts/visual_battle_movie.gd -- --seed=7 --markers=/tmp/loaf-movie/markers.json
ffmpeg -framerate 60 -i /tmp/loaf-movie/frame%08d.png -c:v libx264 -pix_fmt yuv420p -crf 20 run.mp4
```

（这条手工命令录出来是 360×780，因为没绕过 window override；要 720×1560 用
`scripts/visual_movie.py`。）

## 其它

`run_tests.sh`（GUT，headless）与 `lint.sh`（gdformat + gdlint）照旧。
