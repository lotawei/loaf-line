# 《趴趴战线》loaf-line · demo 试玩版评审意见

评审对象：`/Users/work/game/loaf-line`（Godot 4.7.2，`run/main_scene = res://view/run_demo.tscn`）
评审日期：2026-12-06
评审方式：读代码 + **headless 实跑**（GUT 全量测试 + 20 种子自动对局探针 + 卡死局面事件直方图）
约束：**只提意见，未改动仓库任何一行代码**（探针脚本跑完已删，`git status --short` 为空）

---

## 一句话结论

架构骨架（sim / view / data 分层、GUT、CI）在 demo 里属上游水平，**但这一版不能发给试玩玩家**：有战斗可永久卡死，20 局自动对局里通关 0 次。

---

## 实测基线

| 项 | 结果 |
| --- | --- |
| GUT 全量 | 20 scripts / **117 tests / 117 pass** / 1193 asserts / 1.14s |
| 退出卫生 | `833 ObjectDB instances leaked`、`8 resources still in use` |
| 自动对局（贪心买 + 按 `preferred_row` 摆位，20 种子） | 平均胜场 **4.50 / 8**，**通关 0 局**，落败 17 局，**卡死 3 局** |
| 每回合落败次数 | R5=11 · R6=12 · R7=12 · R8=17（断崖在第 5~8 回合） |
| 主场景实例化测试 | 仅 3 个用例（`test_lineup_enemy_reveal` / `test_run_phase_chrome` / `test_lineup_hint_cleanup`） |
| 音频 | 全项目 `AudioStream` 命中 **0** |

---

## 索引

### P0 · 阻断（不修不能发试玩）

| 编号 | 标题 | 位置 |
| --- | --- | --- |
| [P0-01](P0-01-battle-stall-fur-block.md) | 战斗可永久卡死：毛球全免伤 + 受击补毛球 + 治疗无冷却 | `sim/habit_runtime.gd:121,455` `sim/battle.gd:453` |
| [P0-02](P0-02-no-beat-cap-in-runloop.md) | `RunLoop.step_battle()` 没有拍数上限，卡死时 UI 不会收场 | `sim/run_loop.gd:426` vs `sim/battle.gd:168` |
| [P0-03](P0-03-wool-wall-share-noop.md) | 毛茸茸 4 层「毛墙分摊」只发事件不改血（假绿） | `sim/habit_runtime.gd:501-515` |
| [P0-04](P0-04-difficulty-0-percent-clear.md) | 难度曲线：20 种子 0 通关，「本趟通关」爽点摸不到 | `sim/run_loop.gd:32-90` |

### P1 · 体验缺口（发出去一定被反馈）

| 编号 | 标题 | 位置 |
| --- | --- | --- |
| [P1-01](P1-01-no-save.md) | 没有任何存档，一局进度关掉就归零 | `platform/save_store.gd` |
| [P1-02](P1-02-ios-haptic-noop.md) | iOS 触觉壳只写 log，真机无震动 | `platform/ios_shell.gd:36-45` |
| [P1-03](P1-03-no-audio.md) | 全项目零音频，美术契约的拟声词没接 | `project.godot` / `README.md` |
| [P1-04](P1-04-bandage-copy-without-rules.md) | 创可贴有文案无规则，`bandage_rules_applied=false` | `sim/run_loop.gd:20,260` |
| [P1-05](P1-05-hardcoded-safe-area.md) | 安全区写死常量，未用系统安全区 API | `view/display_layout.gd:10-15` |
| [P1-06](P1-06-no-onboarding.md) | 无新手引导，且商店事件强制二选一才能去上阵 | `view/run_demo.gd:675-682` |

### P2 · 架构债（影响下一版改动成本，按「加第 25 只棋子有多痛」排序）

| 编号 | 标题 | 位置 |
| --- | --- | --- |
| [P2-01](P2-01-combatant-god-object.md) | `Combatant` 被单只单位私有机制撑爆（30+ 布尔量） | `sim/combatant.gd:17-39` |
| [P2-02](P2-02-cross-class-private-access.md) | 跨类 `_` 私有访问，技能效果无法单独测 | `sim/skill_runtime.gd` ↔ `sim/battle.gd` |
| [P2-03](P2-03-main-gd-dead-duplicate.md) | `view/main.gd`(734 行) 是主场景的死重复副本 | `view/main.gd` `view/main.tscn` |
| [P2-04](P2-04-unit-card-duplication.md) | 单位卡渲染重复三处 + 每帧字符串 `get_node` | `view/run_demo.gd:365` `view/main.gd:265` `view/battle_fx.gd:137` |
| [P2-05](P2-05-events-full-duplicate.md) | `events()` 每拍全量 `duplicate(true)` 且从不裁剪 | `sim/battle.gd:181` `view/run_demo.gd:791` |
| [P2-06](P2-06-enemy-plans-hardcoded.md) | 8 回合敌阵硬编在 `run_loop.gd`，没进 `data/stages/` | `sim/run_loop.gd:32-90` |
| [P2-07](P2-07-stringly-typed-events.md) | 事件全是字符串键 + `match` 默认分支吞错 | `sim/skill_runtime.gd:216,289` |
| [P2-08](P2-08-gold-sample-hardcode.md) | view 层给单只棋子开「金样」硬编码 | `view/run_demo.gd:7` `view/feedback_scheduler.gd:212` |

### ENG · 工程 / 交付

| 编号 | 标题 | 位置 |
| --- | --- | --- |
| [ENG-01](ENG-01-export-presets-not-committed.md) | `export_presets.cfg` 被 ignore 但它是唯一出口 | `.gitignore` / `export_presets.cfg` |
| [ENG-02](ENG-02-test-leaks.md) | 测试退出 833 实例泄漏（测试卫生，非运行时泄漏） | `tests/unit/*` |
| [ENG-03](ENG-03-no-e2e-scene-test.md) | 缺一条四屏端到端冒烟（含通关分支） | `tests/unit/` |
| [ENG-04](ENG-04-i18n-no-hook.md) | UI 全中文硬编码，国际化口子没留 | `view/run_demo.gd` |
| [ENG-05](ENG-05-build-artifacts-disk.md) | 仓库外堆 680M derived + 431M export | `/Users/work/game/loaf-line-ios-derived` |
| [ENG-06](ENG-06-unrelated-pygame-dir.md) | `pygamedemouselearning/` 与本项目无关，混在同一目录 | `/Users/work/game/pygamedemouselearning` |
| [ENG-07](ENG-07-content-scope-unreachable.md) | 24 只棋子 / 8 组合关全在包里，试玩只用到 6 只 | `data/units` `data/stages` `sim/run_loop.gd:22` |

---

## 进度（2026-12-06，分支 feat/integrate-art-ui）

| 已做 | 对应条目 |
| --- | --- |
| 程序化 UI 美术层（纸纹/木牌/底座/名牌/按钮） | 视觉本体，非本条板条目 |
| 技能横幅 + 施法高亮 + 强制起播 skill 态 | 让技能"看得见" |
| **跳字/气泡原先被裁剪**（卡片 clip_contents 把 VBox 末尾的 Bubble/Float 裁掉了）→ 改为立绘上的浮层 | 修为可见反馈的前提 |
| 命中反馈：星芒 + 精灵白闪 0.12s + 掉血数字 0.8s + 屏震 | 同上 |
| 战斗日志改为可配置调试面板（release 默认关闭） | ENG 类，见 `view/debug_options.gd` |
| 拍长 0.55s → 0.9s；技能相关停留 1.4s | P0-04 的节奏面 |
| 合并 CJK 字体/主题、备战席布局、评审板 | 分支集成 |

## 第二轮（玩法/数值/交互）

| 已做 | 结果 |
| --- | --- |
| P0-01 毛球死锁 | 毛团挡伤封顶改读 JSON `blocks: 1`（不再是硬编码 2）；满挡不再补毛；一次命中只结算一次挡伤 |
| P0-02 拍数上限 | `RunLoop.MAX_BEATS = 90`，打满按剩余血量判胜负（同血判负） |
| P0-03 毛墙空转 | 注入 `_deal_direct` 回调，分摊伤害真的扣在相邻毛茸茸身上 |
| P0-04 难度 | 星级倍率 2★1.9×/3★4.2×；敌阵曲线经 3 轮重排后，40 局逐回合胜率 100/100/75/85/63/50/65/50 |
| 经济 | 每回合 12 金、每胜 +1 金、开局 6 心、出售退款 1★原价/2★3×/3★9× |
| 出售 | `sell_field` / `sell_bench` + 商店与布阵屏「出售 +N 金」按钮 |
| 商店 | 改成贴顶半透明浮窗，棋盘不再清场；去掉店内重复的阵容预览 |

**难度实测（20 种子，贪心 bot）**：平均胜场 **6.35**、通关 **9**、失败 **11**、卡死 **0**
（改造前：4.50 / 0 / 17 / 3；落败最集中的回合仍是 R5，R8~R10 是第二坡）。

**仍未修**：P1-03（零音频已用程序化 8-bit 音效临时补上，素材版待做）、
P1-01（无存档）、P1-05（安全区写死）、P2 架构债。

---

## 这块板子怎么用

- **一条 issue = 一个文件**。状态写在每个文件头部的 `- **状态**：未修` 一行，修完改成 `已修（<提交号>）`；不要删文件，保留决策历史。
- **PR 里写编号**：`fix(run): 战斗拍数上限 (#P0-02)`；`pull_request_template.md` 里有一栏强制填关联编号。
- **CI 校验**：`.github/workflows/ci.yml` 的 `docs` job 会检查本目录的索引链接无死链、每个 issue 文件都有 `## 验收标准`、状态行格式合法。改文件别破坏格式。
- **难度回归**：`.github/workflows/playtest.yml`（手动触发）会跑 `evidence/difficulty_probe.gd`，把通关率/卡死数打印到 job summary。当前基线是 `通关 0 · 卡死 3`，属已知问题（P0-01/02/04）；修完后把该 workflow 改成 PR 必跑 + 阈值门禁。
- **新增评审**：按 `P0/P1/P2/ENG` + 两位序号命名，格式抄现有文件（现象 / 证据 / 位置 / 影响 / 建议 / 验收标准）。

---

## 复现方式（证据目录 `evidence/`）

两个探针是 `extends SceneTree` 脚本，**必须放进项目根**（`class_name` 全局类只在 `res://` 内可见）再跑：

```bash
cd /Users/work/game/loaf-line
cp docs/review/evidence/difficulty_probe.gd .
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s difficulty_probe.gd
rm difficulty_probe.gd && git status --short      # 跑完务必删，别提交
```

- `evidence/difficulty_probe.gd`：20 种子批量对局 → 通关率 / 平均胜场 / 每回合落败直方图（P0-04 的数据来源）
- `evidence/stall_hist_probe.gd`：复现 seed 4 第 3 回合卡死 → dump 双方单位状态 + 最近 100 拍事件直方图（P0-01/02 的数据来源）
- `evidence/probe-output.md`：本次实跑的原始输出留档

---

## 建议动手顺序

1. **P0-01 + P0-02**（半天）：不修，试玩反馈全是「卡死 / 打不完」。
2. **P0-04 + P2-06**（半天）：敌阵挪进 `data/stages/`，用探针跑 20 种子回归，目标普通玩家 40~60% 通关。
3. **P1-03 / P1-01 / P1-02 / P1-04**（一天）：感知质量与可交付性，不是锦上添花。
4. **P2-03 + P2-04**（半天）：再往后写 UI，重复代码的利息会翻倍。
5. **P0-03**：要么实现要么从数据里摘掉，别留「事件有、血没掉、测试绿」。
6. P1-05 / P1-06 / P2-01 / P2-02 / ENG-04 属下一版准备，不影响本次试玩。

## 第三轮 P0 复核（2026-12-08，分支 feat/integrate-art-ui @ 353da9d）

> 上一轮把四条 P0 都标成「已做」，但**条目文件里还写着「未修」**，属于典型的两份真相漂移。
> 这次逐条回到代码核对，并把结论写回各自的 `状态` 行。

| 条目 | 结论 | 代码证据 | 实测 |
| --- | --- | --- | --- |
| P0-01 战斗卡死 | **已修** | `habit_runtime.gd` 挡伤额度读 `blocks`（1）；`on_hit_resolved(..., allow_fur_drop)` 满挡不补毛；`battle.gd` 护卫不再二次减伤 | 40 局 **0 卡死** |
| P0-02 无拍数上限 | **已修** | `run_loop.gd:525` `beat_count() >= MAX_BEATS(90)` → `force_finish()` | 打满必然收场 |
| P0-03 毛墙假绿 | **已修** | `_wool_wall_share` 注入 `_deal_damage`，真扣相邻单位血 | 事件与掉血一致 |
| P0-04 0% 通关 | **已修** | 一次命中只结算一次挡伤（根因）+ 敌阵重排 + 星级 1.9×/4.2× | R1→R8 胜率 100/100/75/85/63/50/65/50 |

**根因记录**：P0-01/P0-04 的共同真凶是「同一次命中被减伤两次」——
前排目标先跑一次习性减伤，分给护卫的那半再跑一次，4 点攻击净落 1 点，
导致 atk 2（1★）与 atk 4（2★）净伤害完全相同，升星这条唯一成长轴被吃掉。
`fix/damage-pipeline`（be48da2）修完后 R5 胜率 45% → 98%。

**残留（未修，非 P0）**：`share_treat.json` 仍无冷却字段；靠毛团封顶 + 90 拍兜底不再致死锁。
