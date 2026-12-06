# 趴趴战线（Loaf Line）

萌系像素小动物 · 单机 Roguelike 自走棋。引擎：**Godot 4.7+**，平台：**iOS 优先、竖屏**。项目标识符：`loaf-line`。

> 六人精益冒险环（商店→上阵→自动战斗→结算→回商店）、六只棋子瘦循环、六种习性系伤、24 只棋子数据与 8 个组合测试关已落地。三合一升星（精益环内）、经济/爱心规则已对齐策划。带队人、饰品、创可贴规则数据与 24 只商店池后置。商店事件（接受 1 金 / 跳过）与界面契约四屏已接。本次**不做** iOS 签名与出包。

## 锁定规格（美术 / 动画契约）

| 项 | 值 |
| --- | --- |
| 战斗单位画布 | **64×64**（全项目统一） |
| 调色板 | **暖垫 16**（已锁定）：[`art/palette.json`](art/palette.json)，色卡 [`art/palette-warm16.png`](art/palette-warm16.png)，说明 [`art/README.md`](art/README.md)。新角色只用少量点缀色，不另开一套 |
| 描边 | **1** 像素 **#3B2A28**，禁止混用不同粗细 |
| 脚下锚点 | **(32, 60)**（画布底边中点向上 4 像素） |
| 光照 | 左上，阴影在右下 |
| 帧率 | **8 fps** |
| 必做状态 | `idle` / `attack` / `skill` / `hit` / `faint` |
| 默认帧数 | `idle` 4 帧可循环；`attack` 4 帧（含恢复，禁止攻击末帧直接跳回 `idle` 第 1 帧）；`skill` 4–6 帧（进入、关键、恢复；技能明确需要更长时在动画表写明）；`hit` 2 帧（禁止 1 帧闪）；`faint` 3 帧，停在末帧不循环 |
| 拟声词 | 攻击 `yi-ha` / `yahu`；受击 `uwa`；倒下 `puu`；可爱技能 `fuwa` / `nyah` / `poyo`（写在对应帧旁，不做真实语言台词） |

模拟层只提供 `tick` / `hit` / `cancel` 钩子；表现层按动画表挂钩，不为单个角色在规则层打补丁。

## 架构分层

人和 AI 加功能前先读 [AGENTS.md](AGENTS.md)（检查清单与契约）和 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)（分层与目录细则）：先想清落在哪一层、文件放哪，不要只在局部打补丁。

```
sim/        模拟层：确定性、可单测（无渲染 / 音频 / 平台 UI）
view/       表现层：播放模拟状态，挂动画表
platform/   平台层：iOS 壳、存档接口（本次仅占位）
data/       棋子 / 技能 / 系伤 / 组合 / 商店事件 / 测试关数据文件（不写死在逻辑里）
tests/      GUT 单测
addons/gut  测试框架（已 vendoring）
```

## 棋盘规则（已测）

- 五格：前排 2、后排 3
- 出手顺序：前左 → 前右 → 后左 → 后中 → 后右

## 24 只棋子（已测）

数据在 `data/units` / `data/skills`，名单与 1 星攻血对齐玩法策划。常见 8、少见 8、稀有 8。`preferred_row` 的 `mid` 对应策划「中」位，棋盘仍是前 2 后 3。已有瘦循环六只（呼噜棉棉、负鼠翻车、仓鼠腮帮、柯基摇摇、水獭毛巾、麻雀合唱）名称与数值未改。三星改模后置。

模拟层 `sim/battle.gd` + `sim/skill_runtime.gd`：摆位 → 拍子出手 → 普攻/技能事件 → 一方清空结束。技能按通用 `trigger` / `effects` 解释，不为单只角色在规则层打补丁。

## 六种习性系伤（已测低阈值）

数据在 `data/habits`，运行时 `sim/habit_runtime.gd`。开战按己方棋子习性标签计数（双标签两边都算），激活 2/3 或 2/4 阈值后改行为：午睡哈欠传染、贪吃阵亡分鱼干、毛茸茸掉毛挡伤、湿漉漉水洼滑倒、凑热闹夹击、装死系伤授予翻肚皮。高阈值效果已写入数据；商店相关高档（贪吃偷零食）以简化自疗落地。商店 / 升星 / 带队人 / 饰品不在本范围。


## 六人精益冒险环（已测）

模拟层 `sim/run_loop.gd` + `sim/run_economy.gd`：商店（5 货架 / 刷新 1 金）→ 上阵（备战 6 / 场上 5）→ 拍子制自动战斗 → 结算主按钮「回商店」→ 有心进下一场；8 胜通关，爱心归零结束。经济：开局 10 金、每回合发 10、利息每 5 金 +1 上限 +5、常见售价 1、卖出回 1。棋子只用呼噜棉棉、负鼠翻车、仓鼠腮帮、柯基摇摇、水獭毛巾、麻雀合唱。

演示主场景：`view/run_demo.tscn`（`godot --path .`）。四屏对齐界面契约：商店（事件接受/跳过、阵容预览前2上后3下、去上阵）→ 上阵（回商店/开战）→ 战场（仅暂停+速度）→ 结算（本场胜利/落败仅「回商店」；本趟通关/冒险失败「再来一局」）。正式 64×64 精灵挂 `art/units/`。本场落败可展示创可贴官方句；**创可贴规则数据尚未落到 sim**（不下场改血/技能触发）。

## 八个组合测试关（已测）

数据在 `data/combos` 与 `data/stages`。每个组合一条脚本对局：摆好棋子即可在模拟层演出来，并单测 `combo` 事件。

集体午睡会、舔醒反击、湿毛海绵、小鱼干派对、摇尾巴掩护翻肚皮、纸箱挤挤乐、毛线意面、哈欠装死。

## 环境

- Godot **4.7.2**（或同主版本稳定版），命令行可用：`godot --version`
- Python 3.10+（仅用于 lint）：`pip install "gdtoolkit==4.*"`

本机开发示例：

```bash
# Godot（Linux x86_64 官方包）
# https://godotengine.org/download/linux/
export PATH="$HOME/.local/bin:$PATH"
```

## 跑测试

```bash
./scripts/run_tests.sh
# 等价：
godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit
```

## 跑 lint / format

```bash
# 先格式化再检查
gdformat sim view platform tests
./scripts/lint.sh
# 或分步：
gdformat --check $(find sim view platform tests -name '*.gd')
gdlint $(find sim view platform tests -name '*.gd')
```

`addons/` 下的第三方代码不跑项目 lint。

## CI

GitHub Actions（`.github/workflows/ci.yml`）在 **push** 与 **pull_request** 上跑：

1. `gdformat --check` + `gdlint`
2. Godot headless + GUT

禁止直推功能到 `main`：走 `feat/` / `fix/` / `test/` / `art/` 分支 → PR → 合入。

## 参考

- 人与 AI 共用契约：[AGENTS.md](AGENTS.md)、[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- 玩法策划与开发流程见项目 Canvas（总调度维护）
- 程序实现规范：game-dev-tdd（先失败测试，再最小实现，测 + lint 都绿才开 PR）
