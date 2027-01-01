# 趴趴战线（Loaf Line）

萌系扁平矢量小动物 · 竖屏单机 Roguelike-lite 自走棋。引擎：**Godot 4.7+**（当前 4.7.2），平台：**iOS 优先、竖屏 720×1560 逻辑画布**。项目标识符：`loaf-line`。

> **状态（2027-01-01）**：**1.0.0 上架准备中**（iOS 首发）；上架清单/商店文案/截图/隐私政策见 [`docs/release/1.0.0/README.md`](docs/release/1.0.0/README.md)。
> 商业化路线见 [`docs/design/commercial-plan.md`](docs/design/commercial-plan.md)；24 只池子 / 关卡数据化 / 带队人阶段规划见 `docs/design/m2-roster-stages-leaders.md`；处世哲学技能线见 [`docs/design/philosophy-skills.md`](docs/design/philosophy-skills.md)。

## 怎么跑

```bash
godot --path .                       # 主场景 view/app_shell.tscn（标题 → 带队人 → 一趟）
./scripts/run_tests.sh               # GUT headless 全量（当前 2339 条）
./scripts/lint.sh                    # gdformat --check + gdlint
./scripts/visual_check.sh --check    # 6 屏 golden 视觉回归（需真渲染）
```

环境：Godot 4.7.2；Python 3.10+（lint 用 `pip install "gdtoolkit==4.*"`；视觉回归用 Pillow + numpy）。

## 一局怎么玩（6 回合 / 6 胜）

标题 / 继续上一局 → 选带队人（3 位）→ **选关**（`stage_1` 午睡公园·第一站 / `stage_2` 夕照河堤·第二站，通关 stage_1 解锁）→ **商店**（货架 5 格、刷新 1 金、回合事件、买入自动穿饰品；棋盘 5 格 + 备战席 8 格同屏，空场主 CTA「一键上阵」→ 有棋后变「开始本回合」直接开战，手动布阵用先点再点）→ **自动战斗**（拍子制，前左→前右→后左→后中→后右）→ **结算**（本场之最 / 胜败）→ 回商店。

- 资源：开局 10 金，每回合 +6 金，利息每 5 金 +1（上限 +5），每胜 +2 金；**6 胜通关**（关卡 `rounds.length`），`stage_1` 覆盖为 **5 心**（全局默认 6 心，见 `data/balance/economy.json` 与 `data/stages/runs/stage_1.json`），心归零结束。
- 升星：**2 合 1**（`economy.json` 的 `merge_copies: 2`：1★×2→2★、2★×2→3★，3★ 共 4 张），最高 3★；1★/2★/3★ 有不同徽章与光环表现。卖价按成本重定（1★ 1× / 2★ 1× / 3★ 2× 本体价，永远低于重攒成本）。
- 商店池 24 只（旧 6 + 处世哲学三批 18 只，`data/roster/pool_24.json`，稀有度 12/8/4）：稀有度 common/uncommon/rare → 1/2/3 金（`rarity_price`）；关卡 `data/stages/runs/stage_1.json` 逐回合写敌阵与货架权重（6 档：R1 88/10/2 爬升到 R6 54/31/15）。
- 羁绊（**9 条 `data/habits/*.json`**）：旧 6 条（fluffy / glutton / lively / nap / playdead / soggy）+ 哲学 3 条（老油条 / 天命人 / 躺平学）。**按不重复 `unit_id` 计数**，2 只起效、部分 4 只（或 3 只）升级；每只棋子带 1 旧习性，新 6 只再加 1 哲学羁绊。顶条「我方羁绊」实时显示已激活 / 差 1 只，点开看两档效果与来源棋子；商店卡 / 备战席 / 棋盘棋子带羁绊小标。
- 饰品：每只棋子最多 1 件（`MAX_ITEMS_PER_UNIT = 1`），「一件就够 —— 每件小东西都有代价」，买入自动穿，benefit/cost 在 `data/items/*.json`。
- 一局记忆：创可贴（阵亡带创可贴回备战席，下次上场少 1 血但首动直接放技能）；小情绪 / 并肩绒球在 `sim/run_loop.gd`。
- 商店事件：5 条数据全部启用（纸箱到货 / 集体午睡铃 / 猫薄荷茶 / 阵雨 / 小鱼干打折），`stage_1` 每回合随机抽 1 条。
- 存档与设置：`platform/save_store.gd` 落 `user://saves/*.json`（断点续玩、战绩 meta、`tutorial_done`、音效/音乐/震动设置）；headless 测试默认 `MemorySaveStore`。
- 音频：`view/bgm.gd` 常驻循环 BGM（分场景三首：`art/audio/bgm_nap_meadow.ogg` 午后草垫=标题侧与第一关 / `bgm_puddle_pluck.ogg` 水洼拨弦=第二关 / `bgm_forest_sway.ogg` 林间摇椅=困难关；同曲不重头播、换曲短淡出淡入、缺文件回退默认曲；默认音量 60%，设置里可开关/调音量）+ 程序化 SFX（`view/sfx.gd`）。
- 新手引导：`view/tutorial_overlay.gd` + `data/ui/tutorial.json`，4 步高亮、可跳过。
- 顶部 HUD 常驻 + 环形功能菜单（设置 / 回主页 / 退出 / 预留）。

## 美术

- 棋子：**扁平矢量**（无描边、纯平色、暖色系），512 合成图 + 部件拆件 + `parts.json`；24 只 232 张部件，路径 `art/units_flat/`，说明 [`art/units_flat/README.md`](art/units_flat/README.md)。
- UI：扁平矢量代码皮肤 `view/ui_art.gd` + `view/ui_icons.gd`，规范 [`docs/design/flat-ui-spec.md`](docs/design/flat-ui-spec.md)，参数 `data/ui/theme.json`。
- 旧像素 64×64 精灵留在 `art/units/`，只作无扁平图时的兜底，不再上棋盘。
- 字体：Noto Sans SC + Noto Sans Symbols 2（`fonts/`，挂 `view/ui_theme.tres`）。

## 架构分层

人和 AI 加功能前先读 **[AGENTS.md](AGENTS.md)**（检查清单与锁定契约）和 **[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)**（分层与目录细则）。

```
sim/       模拟层：确定性、可单测（战斗、商店/冒险环、技能、习性、经济）
view/      表现层：外壳、四屏、动画、特效、UI 皮肤、BGM/SFX
platform/  平台层：存档（SaveStore / GameSave）、iOS 壳与触觉
data/      棋子 / 技能 / 习性 / 饰品 / 事件 / 关卡表 / 平衡 / UI / VFX
tests/     GUT 单测（tests/unit）+ 视觉回归阈值（tests/visual）
scripts/   测试 / lint / 视觉回归 / 录屏 / 数值探针 / BGM 合成
art/       扁平棋子、UI 底图、音频；fonts/ 字体
addons/    GUT 测试框架（vendored）与 godotsteam（未启用、导出已排除）
```

## 文档索引

| 文档 | 内容 |
| --- | --- |
| [`AGENTS.md`](AGENTS.md) | 人与 AI 共用契约、检查清单、锁定项、开发流程 |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | 分层边界、入口、文件组织、锁定契约 |
| [`docs/design/commercial-plan.md`](docs/design/commercial-plan.md) | 商业模式与 M1~M4 路线图 |
| [`docs/design/philosophy-skills.md`](docs/design/philosophy-skills.md) | 处世哲学技能线设计（3 羁绊 / 12 技能 / 三批 24 只） |
| [`docs/design/flat-ui-spec.md`](docs/design/flat-ui-spec.md) | 扁平矢量 UI 规范 |
| `docs/design/m2-roster-stages-leaders.md` | M2 规划：24 只稀有度比例、关卡数据化与批量复制、带队人阶段（进行中） |
| [`scripts/README.md`](scripts/README.md) | 视觉回归 / 录屏 / BGM 合成 / 探针 |
| `docs/ios-export.md` | iOS 导出要点（本地文件，gitignore） |

## 协作约定

- 从 `main` 开 `feat/` / `fix/` / `test/` / `art/` / `docs/` 分支 → PR；**合入 `main` 须龙伟本人同意，禁止直推 `main`**。
- 规则改动先写失败测试再实现；全量测试 + lint 绿才算完。
- 数据不写死在逻辑里；新表现拆独立脚本，不往 `view/run_demo.gd`（红线 1000 行）堆。
- 探针脚本跑完即删；不提交 `*.import` / `*.uid` 噪声与本地构建产物。
