# 趴趴战线（Loaf Line）

萌系像素小动物 · 单机 Roguelike 自走棋。引擎：**Godot 4.7+**，平台：**iOS 优先、竖屏**。项目标识符：`loaf-line`。

> 本次仓库为脚手架 + 模拟层棋盘规则起步。商店、升星、六只棋子技能与完整战斗循环尚未实现。本次**不做** iOS 签名与出包。

## 锁定规格（美术 / 动画契约）

| 项 | 值 |
| --- | --- |
| 战斗单位画布 | **64×64**（全项目统一） |
| 调色板 | 共享 **12–16** 色 |
| 描边与锚点 | 统一描边粗细；**脚下锚点**统一 |
| 帧率 | **8 fps** |
| 必做状态 | `idle` / `attack` / `skill` / `hit` / `faint` |

模拟层只提供 `tick` / `hit` / `cancel` 钩子；表现层按动画表挂钩，不为单个角色在规则层打补丁。

## 架构分层

```
sim/        模拟层：确定性、可单测（无渲染 / 音频 / 平台 UI）
view/       表现层：播放模拟状态，挂动画表
platform/   平台层：iOS 壳、存档接口（本次仅占位）
data/       棋子 / 技能 / 系伤数据文件（不写死在逻辑里）
tests/      GUT 单测
addons/gut  测试框架（已 vendoring）
```

## 棋盘规则（已测）

- 五格：前排 2、后排 3
- 出手顺序：前左 → 前右 → 后左 → 后中 → 后右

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

- 玩法策划与开发流程见项目 Canvas（总调度维护）
- 程序实现规范：game-dev-tdd（先失败测试，再最小实现，测 + lint 都绿才开 PR）
