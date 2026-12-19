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

## 叙事层截图（人工过目）

```bash
godot --path . -s scripts/capture_story_settle.gd -- --out=/Users/work/loaf-line-artifacts/story-settle
```

- 产出：`win.png`（RUN_CLEAR 结局屏：结局主副句 + 这一站学会了 + 感悟卡 + 羁绊彩蛋）、
  `lose.png`（RUN_OVER 结局屏）、`event_flavor.png`（接受集体午睡铃后的 flavor toast）、
  `settle_line.png`（SETTLE 本场代表的赛后一句）。
- 只做人工过目，不参与 golden 比对；文案数据在 `data/story/`，查表/确定性选择在
  `view/story_copy.gd`，渲染块在 `view/story_settle_panel.gd`。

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

## 背景音乐合成（BGM）

```bash
python3 scripts/build_bgm.py                 # 生成 3 首候选到 /Users/work/loaf-line-artifacts/bgm-candidates，并把选中曲复制到 art/audio/
python3 scripts/build_bgm.py --no-copy       # 只生成候选，不动 art/audio/
```

- 合成器：`scripts/build_bgm.py`（numpy + 标准库 + ffmpeg），3 首候选都是循环缓冲里排音符 + 频域圆周混响/均衡，首尾无缝；
  自动用 ffmpeg `ebur128` 把每首拉到约 -18 LUFS、真峰值 ≤ -1 dBFS，并在编码后解码回 PCM 检验循环接缝（见输出与 `manifest.json`）。
- 编码：本机 ffmpeg 没编入 libvorbis 封装时，脚本用系统 libvorbis 现编 `scripts/ogg_encode.c`（pkg-config + cc，约 60 行）输出 OGG Vorbis；
  没有 libvorbis 开发文件的机器会自动退回 ffmpeg 自带 vorbis 编码器。
- 入包只放一首（`art/audio/bgm_nap_meadow.ogg`）；其余候选与响度/循环报告留在 `/Users/work/loaf-line-artifacts/bgm-candidates/`，说明见 `art/audio/README.md`。
- 播放层：`view/bgm.gd`（`class_name Bgm` 单例），截图/自检脚本 `scripts/capture_bgm.gd`（产物在 `/Users/work/loaf-line-artifacts/bgm/`）。

## 平衡探针（balance_probe）

```bash
godot --headless --path . -s scripts/balance_probe.gd                       # 默认：stage_1 · 40 局 × 6 回合 · 事件 skip
godot --headless --path . -s scripts/balance_probe.gd -- --event-policy=accept
godot --headless --path . -s scripts/balance_probe.gd -- --event-policy=random --seed-start=41
godot --headless --path . -s scripts/balance_probe.gd -- --leader=park_ranger --out=/tmp/probe.csv
```

- 参数：`--stage=`（默认 `stage_1`）、`--limit=`（默认 40）、`--seed-start=`（默认 1）、`--rounds=`（默认跟关卡
  `rounds.length`）、`--leader=`（默认无）、`--event-policy=skip|accept|random`（默认 `skip`）、`--out=`。
- 事件策略在 `scripts/balance_probe_runner.gd` 的 `resolve_shop_event()`：
  - `skip`：一律跳过（默认，输出与入库基线逐字节一致）；
  - `accept`：一律 `accept_shop_event()`，按事件数据扣 `accept_cost`；金不够、`accept_shop_event()` 返回 false
    时退回 `skip_shop_event()`——事件必须有终态（pending 不能过），买不起就跳过，保持可重放；
  - `random`：独立派生 rng（`seed_value * 1009 + round * 31 + 17`）每回合决定接受/跳过（金不够同样退回跳过）。
    不消费 run 的商店/战斗 rng，同 seed 下与 `skip` 的货架和战斗抽签完全一致，只差「接不接受」，且同 seed 两次一致。
- 非法 `--event-policy=` 会 `push_error` + `quit(1)`，不会静默退回 `skip`。
- 基线：`skip` 存 40 局明细 + 汇总（`tests/fixtures/balance/stage_1_seed1_40*.csv`，逐字节比对）；
  `accept` / `random` 只存 40 局汇总（`stage_1_seed1_40_accept_summary.csv` / `..._random_summary.csv`），
  由 `tests/unit/test_balance_probe_policy.gd` 与 `tests/tools/test_balance_fixtures.py` 校验一致性与验收带。

## 3★ 达成率探针（star_rate_probe）

```bash
godot --headless --path . -s scripts/star_rate_probe.gd                        # 默认：stage_1 · 40 局 · skip
godot --headless --path . -s scripts/star_rate_probe.gd -- --limit=40 --seed-start=41
godot --headless --path . -s scripts/star_rate_probe.gd -- --event-policy=accept --leader=park_ranger
godot --headless --path . -s scripts/star_rate_probe.gd -- --reroll-policy=spend --out=/tmp/star.csv
```

- M2.2 硬指标实测：**3★ 出现率**（一局中出现过 ≥1 只 3★ 棋子的比例，`star3_rate`）+ 人均峰值 3★ / 2★ 数
  （`avg_star3` / `avg_star2`）。每局完整打到通关 / 心耗尽（不按关卡回合数截断），落查回合、胜场、通关率、重抽次数与金币开销。
- 跑局策略与 `scripts/balance_probe_runner.gd` 同源：同样的 `skip|accept|random` 事件策略，同样「从第一格起买得起就买 →
  `auto_place_best` → `go_to_lineup` → 打到底」；只在买完后多扫一次场上 + 备战席的星级（`_star_counts`）。
- 参数：`--stage=`、`--limit=`（默认 40）、`--seed-start=`（默认 1）、`--leader=`、`--event-policy=skip|accept|random`、
  `--reroll-policy=none|spend`（默认 `none` = 不重抽，与 `balance_probe` 一致；`spend` = 买完继续刷新到金花光，
  用来量化重抽次数 / 金币杠杆）、`--out=`（默认 `/Users/work/loaf-line-artifacts/star-rate/star_rate_probe.csv`）。
- stdout：`## per-run`（每局一行：`seed,policy,leader,cleared,rounds,wins,lives_lost,appeared_2star,appeared_3star,
  peak_2star,peak_3star,max_star,first_2star_round,first_3star_round,rerolls,reroll_gold`）、
  `## summary`（一行汇总 `games,star3_rate,star2_rate,avg_star3,avg_star2,avg_rounds,avg_wins,clear_rate,avg_rerolls,avg_reroll_gold`）、
  `## by-round`（首次出 3★ 的回合分布）；同时落盘 `<out>` 与 `<out 去掉 .csv>_summary.csv`。同 seed 两次输出逐字节一致。
- 当前基线（skip，无带队人，seed 1~40）：`star3_rate = 0.900`、`avg_star3 = 1.725`、`avg_star2 = 7.750`；
  320 局（含三带队人）0.797。数据表与解读见 `data/balance/README.md`，测试 `tests/unit/test_star_rate_probe.gd`。

## 其它

`run_tests.sh`（GUT，headless）与 `lint.sh`（gdformat + gdlint）照旧。
