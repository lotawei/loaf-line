# 自主迭代循环（Autonomous Dev Loop）

> 2026-12-20 龙伟授权：以后不频繁介入开发，由自主循环持续迭代《趴趴战线》。
> 每个周期（cron，每 30 分钟；并发锁防重叠）只推进**一个功能切片**：开轮体检 → 绿灯 → 合 main → 推 origin → 更新本文件与状态 JSON。

## 0. 角色与边界

- 自主循环可以做：实现队列任务、写测试/文档、改数据、补表现、修 bug、整理技术债、更新基线。
- 自主循环**不做**（写入 §4「待龙伟拍板」并跳过，做队列下一项）：
  - 口味/审美大方向（新美术风格、重做整套 UI、改核心玩法循环）
  - 付费/上架/IAP/合规/定价/商店素材定稿
  - 删已有玩法/棋子/关卡/存档兼容性破坏
  - 真机测试需要设备/账号的操作（iOS 真机、App Store Connect、真实支付）
- 交互会话（龙伟在场）仍可随时打断/改队列；自主周期平时不需要提问，遇阻就记录并继续可做的。

## 1. 硬约束（每个周期都必须守）

- 分层：`data/ → core/ → sim/ → platform/ → view/`；规则只进 `sim/`，表现只进 `view/`，存档/iOS 只进 `platform/`，内容 `data/`，`core/` 不依赖 view/sim。新 JSON 用 `GameAssets`，新随机用 `RngStreams` 命名流，新页面走 `GameRouter` + `BaseScene`，新关卡走 `StageService`。
- 视觉红线：棋子/卡片/光环/文字**无描边**；棋子精灵不透明不压暗；棋盘不显示棋子名；滑动视图无灰色滚动条；720×1560 竖屏注意刘海安全区。
- 不提交 `*.import` / `*.uid` / `.translation`；不碰 `addons/godotsteam/`、`view/run_demo.tscn`、`view/ui_theme.tres`；不 `pkill -f Godot`。
- 不动 Cursor 遗留 worktree 与分支：`loaf-line-wt-shop-prop`（feat/shop-board-proportion）、`loaf-line-wt-skill-vfx`（feat/skill-vfx-layered）、`loaf-line-wt-enemy-overshoot`（fix/enemy-plan-overshoot-after-loss）。
- 行数红线：`gdlint` 全局 1200；`view/run_demo.gd` ≤1000；`sim/run_loop.gd` ≤1200 且 public methods 已达 40 上限（新逻辑放 `sim/shop_roller.gd`、`sim/stage_tables.gd` 或独立 runtime）。
- 新页面/新 `class_name`：建 worktree 后先 `Godot --headless --path . --import`，否则测试大面积假红。
- 改玩法数值 → 跑 `scripts/balance_probe.gd`（skip / accept / random × seed 1~40，必要时 seed 41~80）并更新 `tests/fixtures/balance/*.csv` 与带内断言；改经济/星级获取 → 跑 `scripts/star_rate_probe.gd`。只动 stage_1 数据也会动基线；不要 pick ours/theirs，整合树重跑。
- 改画面/表现 → `./scripts/visual_check.sh --check`；有意改画面才 `--update` 并**抽帧 + vision 复核**关键屏，同时在日志里写明哪几屏变了、为什么（golden 目录 `/Users/work/loaf-line-artifacts/visual-check/golden/` 所有 worktree 共用，合并前确认不是别人覆盖的）。
- `AGENTS.md` 是受保护文件：子代理写入会被拦；由主代理或 cron 代理用脚本 patch（如 python 精确替换），提交说明写清同步了什么。
- 测试脚本解析失败不会让 GUT 退出非 0：必须核对 `Tests` 总数 ≥ 基线（当前 1042）+ 本次新增，并 `grep "Failed to load script\|Ignoring script"`。
- 已知坑：`tests/fixtures/balance/` 的 `.csv.import` 是 `--import` 生成的未跟踪噪声，`git add` 只列具体文件，提交前 `git diff --cached --name-only | grep -E '\.(import|uid|translation)$'` 必须为空；`git push` 若报 `127.0.0.1:7890`，用
  `git -c http.proxy= -c https.proxy= -c "http.https://github.com.proxy=" push origin main`（本机全局 git 配了 URL 专用代理）。
- 不允许 force push / 改写已推送历史；合并只做 fast-forward / `--no-ff` 到 main 后普通 push。

## 2. 合并门槛（全过才能合 main）

1. 在独立 worktree 完成任务（分支 `auto/<id>`，基于最新 `main`）。
2. `./scripts/run_tests.sh` 全绿、计数达标、无加载失败脚本。
3. `./scripts/lint.sh` ok。
4. `./scripts/visual_check.sh --check` 6/6 PASS（或按上节合法 `--update` 并说明）。
5. `Godot --headless --path . -s scripts/validate_stage_data.gd` 输出 `[stage_schema] ok`（动了 data/stages / skills / units / items 必跑）。
6. 相关数据基线已更新（balance_probe / star_rate_probe）且断言在带内。
7. 无 `.import`/`.uid`/`.translation` 进入提交、无未跟踪调试脚本残留；`python3 -m unittest discover -s tests/tools` 全过（`loop_state.py` 等工具单测）。
8. 文档同步：`data/*/README.md`、`docs/design/*.md`、本文件日志；受保护 `AGENTS.md` 用脚本更新相关计数/契约。
9. `git checkout main && git merge --ff-only auto/<id> && <push 命令>`；`git worktree remove --force ../loaf-line-wt-auto-<id>` 并删分支（合并成功后）。
10. 在本文件 §5 追加日志 + 更新队列状态，提交并推送。

做不完/被阻塞：把进度与分支名写进队列「状态」（如 `wip: auto/stage-2 已提交数据，UI 未接`），保留 worktree 或把未提交改动 stash 成补丁放进 `docs`，不要留半成品在 main。下周期优先续 `wip`。

## 3. 任务队列（机器可读事实来源：`docs/design/autonomous-loop.state.json`）

> 队列状态以 `autonomous-loop.state.json` 为唯一事实来源，用 `python3 scripts/loop_state.py next|start|done|fail|block` 读写；下表只保留人看的验收要点，状态列在每轮收尾时同步。一轮只改自己那项，失败/中断记 `wip` 下轮优先续。

按顺序取第一个 `queued`：

| 顺序 | ID | 目标 | 验收要点 | 状态 |
|---|---|---|---|---|
| 1 | `stage-2` | 第二关关卡化 + 选关（数据、解锁、轻量选关 UI） | ① `data/stages/runs/stage_2.json`（用 `scripts/stage_tool.py` 从 stage_1 clone 后调强，id `stage_2`、order 2、6 回合、5 心、5 事件里可换/裁 1~2 条，敌阵与权重更硬）；`index.json` 加 stage_2；`validate_stage_data` ok。② 解锁：通关 stage_1 后 `unlocked_stages` 写进 meta/save，测试存档往返；未解锁不可选；`StageService.is_unlocked/unlock_stage` 接入。③ 选关页：新路由 `stage_select`（`BaseScene` 子类 + `.tscn`，注册 `GameRouter.ROUTES`；命令行 `-- --route=stage_select` 可开），显示两关卡片/锁定态/效果与关卡名；标题→选带队人后进入选关（若这步风险大，先给标题/菜单一个「关卡」入口且默认直进 stage_1，保证老流程 0 回归）。④ `balance_probe --stage=stage_2 --limit=40 --seed-start=1` 无 leader skip/accept/random R1~R6 在合理带（无 leader 中后期 0.35~0.65），基线写 `data/balance/README.md`（单独 `stage_2_*` fixture，不动 stage_1 基线）；`star_rate_probe --stage` 若不支持则先补参数。⑤ 全量测试 + golden（新屏/改动屏抽帧 vision 复核）。可拆两周期：先数据+解锁+存档，再 UI。 | done 2026-12-21（见 §5） |
| 2 | `collection` | 图鉴页（24 棋子 + 12 饰品 + 9 羁绊） | 新路由 `collection`（BaseScene；`-- --route=collection`）；24 棋子卡：立绘（扁平合成图）、名字、稀有度/价格、1★/2★/3★ 技文案（复用 `view/skill_info_copy.gd`，不再有「待实装」）、羁绊、台词/小传（复用 `data/story/roster_lines.json`，无则仅显示已有）；12 饰品：图标/名字/benefit/cost/价格（读 `data/items/*.json`）；9 羁绊两档效果（读 `data/habits/*.json`）；标签切换/筛选（至少 棋子/饰品/羁绊 三页或分区），可滚动但无灰色滚动条；测试（页面节点/数据驱动、路由注册）+ 抽帧 vision 复核；入口从标题或环形菜单可达，不破 golden（必要时更新并说明）。未见剪影规则如做，需要存档 meta `seen_units` 且默认不锁死已有体验（若复杂先全展示，把收集做成后续项）。 | done 2026-12-21（见 §5） |
| 3 | `daily-challenge` | 每日挑战（固定日期种子 + 当日最佳记录） | 确定性 seed 函数（如 `DailyChallenge.seed_for_date("YYYY-MM-DD")`，跨日边界/时区本地日期测试）；独立于主线存档：`daily_best{date: {cleared, rounds, stars, leader, score}}` 入 meta/save，不覆盖进行中的主线；标题入口「今日挑战」（显示日期与今日最佳）；开新局用 daily seed 并对齐随机命名流约定（不改变主线 seed 结果）；战绩结算/失败都能记录最佳（只升不降）；测试含 seed 稳定性、读写、跨日重置。 | done 2026-12-21（见 §5） |
| 4 | `park-ranger` | 修 `park_ranger` 阶段 2 空效果 | 现状 `_charged` 无 24 池消费方（仅 `act_interval>1` 技能用），阶段 2 实际空转；读 `sim/leader_runtime.gd` + `data/leaders/park_ranger.json` + `docs/design/m2-roster-stages-leaders.md`；换成一个 24 池真生效的通用原语（如每回合给后排辅助/最弱友军 1 护盾或 +1 充能类，数据驱动，不写 if unit_id），保留阶段 1 不变；补单测区分阶段 1/2；跑 `balance_probe --leader=park_ranger` 中后期 ≤0.65 且不越带，必要时更新该 leader 基线说明；文档同步。 | done 2026-12-21（见 §5） |
| 5 | `stage-1-hard` | 可选困难关 `stage_1_hard`（温和版）+ 解锁 | clone stage_1 → `stage_1_hard`（order 3 或标 hard=true，敌阵更强/权重更硬，6 回合 5 心），过关 stage_1 解锁；选关页展示（依赖 stage-2 的 UI）；`balance_probe --stage=stage_1_hard` 基线在合理带（中后期 0.30~0.55）并写文档；测试+golden 视改动。 | done 2026-12-21（见 §5） |
| 6 | `story-beats` | 局中叙事节拍（回合/阶段边界的短台词/卡片） | 数据驱动 `data/story/*`（回合开始/连败/决赛/3★ 达成等短句，可跳过）；轻量非阻塞浮层/toast（复用 StoryOverlay 或新短句组件）；只在我方视角、不挡操作；断点恢复不重播；测试数据覆盖与触发一次；画面改动抽帧复核。 | done 2026-12-21（见 §5） |
| 7 | `unlock-meta` | 局外解锁（内容，不卖数值） | 按通关次数/首次通关解锁内容（例如第 2/3 位带队人可选解锁或图鉴彩蛋/困难关/每日挑战徽章），**保留现有 3 位领队默认可用**（老存档兼容或默认全开只加新内容）；meta 持久化 + UI 锁定/解锁提示；不引入付费/数值成长；测试。实现前先读 commercial-plan §2/§3 再定最小切口。 | done 2026-12-21（见 §5） |
| 8 | `scheduler-adopt` | 生产时序接入 `GameScheduler` + 技术债清理 | 把一处真实延迟/重复时序（如调试页或结算/演出队列）从手写 timer 切到 `GameScheduler`（可暂停/倍速/测试步进），行为与画面不变（golden 6/6）；清理 `docs/review` 残留 / 过期文档链接（grep 验证无引用）；测试。 | done 2026-12-21（见 §5） |
| 9 | `i18n-foundation` | 国际化基础（文案 key 外置，中文默认） | 先做基础：文案表 schema + 读取层 + 一层页面/结算文案 key 化试点（如标题/领队/结算），不改变中文显示（golden 6/6），预留语言切换；大改前把设计与风险写进 `docs/design/i18n.md`，若超过一周期拆。 | done 2026-12-21（见 §5） |
| 10 | `i18n-pages` | 国际化续作：其余界面文案 key 化试点（设置/商店/图鉴/引导） | 沿用 `core/i18n.gd` + `data/i18n/zh_CN.json`，把设置面板、商店事件条/提示、图鉴、新手引导等剩余 view 硬编码中文 key 化；中文逐字不变、golden 6/6 零差异、缺 key 零增长；至少两屏有随 `set_locale`/`install_table` 切换的测试；数据内容文本（units/skills/story 等）与语言切换 UI 仍留后续，不引入新插件。 | done 2026-12-21（见 §5） |
| 11 | `i18n-battle-pages` | 国际化续作：战斗/结算/技能面板与顶栏菜单文案 key 化 | 战斗页/战斗日志/技能说明面板/结算称号与统计/顶栏环形菜单/选关页等剩余 view 静态中文按 `I18n.t` key 化；中文逐字不变、golden 6/6 零差异、缺 key 零增长；至少两屏补 `set_locale`/`install_table` 切换测试；数据内容文本与非静态拼接留后续。 | done 2026-12-21（见 §5） |
| 12 | `i18n-battle-log` | 国际化续作：战斗日志/状态名与结算称号理由收口 | 战斗日志模板与状态/原因/习性名（`run_demo_battle_feed.gd`、`feedback_scheduler.gd`）、`run_demo.gd` 操作流水日志、`sim/battle_awards.gd` 称号与理由（模板+数值）按 `I18n.t` key 化；中文逐字不变、golden 6/6 零差异、缺 key 零增长；补切语言测试；数据内容文本与语言切换 UI 仍留后续。 | done 2026-12-21（见 §5） |
| 13 | `i18n-settle-actions` | 国际化续作：结算标题/动作与伤退提示收口 | `sim/run_loop.gd` 结算标题（本场胜利/本场落败/本趟通关/冒险失败）、`settle_actions`（回商店/再来一局）、`BANDAGE_COPY` 提示按 `I18n.t` key 化；`view/run_demo_phase.gd` 靠中文子串 `find("再")` 选结算按钮图标的判断改成按 phase/结算结果取；中文逐字不变、golden 6/6 零差异、缺 key 零增长；补切语言测试；数据内容文本与语言切换 UI 仍留后续。 | done 2026-12-21（见 §5） |
| 14 | `i18n-locale-persist` | 国际化续作：语言偏好持久化 + 启动应用 | `GameSave` settings 增加 `locale`（默认 `zh_CN`，老存档缺字段按默认）；启动时 `I18n.set_locale(settings.locale)`（坏/缺表语言回退默认不崩）；提供「切换 + 持久化 + `GameEvents.emit("locale_changed")`」统一入口；只有 zh_CN 时设置页/画面不变（golden 6/6 零差异）；测试：注入 `en_US` 表 + 存档 `locale=en_US` 后外壳标题页显示英文、老存档仍中文、坏 locale 回退、缺 key 为空。数据内容文本翻译与设置页语言选择行留后续。 | queued |

队列空或全被阻塞时：读 `docs/design/commercial-plan.md` 的未完成项与代码 TODO，挑一个低风险、可验证的切片，先写进本队列（状态 `queued`）再进入下一周期执行；不要空转。

## 4. 待龙伟拍板（自主循环不擅自做）

- 试玩切分 + IAP（StoreKit / Play Billing 或直接付费下载）、定价
- 商店素材（图标/截图/预告片定稿）、软著/备案/App Store 提审
- iOS 真机验收（BGM/特效/安全区/帧率）与 App Store Connect 操作
- 新美术风格、核心玩法循环大改、删减现有内容
- 需要付费账号/外部凭据的操作

## 4.5 循环工程化增强（v2，对齐业界长任务实践）

| 能力 | 落地 | 说明 |
|---|---|---|
| 结构化状态 | `docs/design/autonomous-loop.state.json` + `scripts/loop_state.py`（`status/next/start/done/fail/block/validate`） | 每轮只改 status/attempts/commit/note；原子写；done 重置 consecutive_failures，fail 累计并在 `max_consecutive_failures=2` 时返回退出码 3（CIRCUIT_OPEN）；Python 单测 `tests/tools/test_loop_state.py` |
| 开轮体检 | `scripts/loop_health.sh` | 开工前只读检查：无 merge 冲突/意外脏文件/state 合法/未落后 origin/validate 通过/核心 GUT 冒烟/Python 单测；FAIL 则本轮不写代码只报告（避免坏基线上叠活） |
| 单轮预算 | skill 约定 | 目标 ≤15 分钟、≤60 次 API 调用；做不完就落成 WIP 提交 + `loop_state.py fail`/notes，下一轮续，不硬塞大改 |
| 失败熔断 | `~/.hermes/scripts/loaf_loop_watchdog.sh`（Hermes cron no-agent，每 15 分钟） | 主循环 job 最近连续 ≥2 轮 `failed` → 自动 `hermes cron pause bfd0ad1ed31f` 并投递 Inbox 告警；恢复：`hermes cron resume bfd0ad1ed31f` |
| 独立复核 | cron「loaf-line 循环复核」（每 4 小时、新上下文、只读）+ `scripts/loop_review.py` + skill `loaf-line-review` | 独立重跑全量 GUT / Python 单测 / lint / golden / validate，并静态审计最近提交（禁提交文件、core/sim 分层越界、硬编码 unit_id、绕过 GameAssets/GameScheduler 的写法）；产出 PASS/WARN/FAIL 报告到 Inbox，不改仓库 |

## 5. 迭代日志

| 日期 | ID | 分支 / commit | 内容 | 门槛 | 备注 |
|---|---|---|---|---|---|
| 2026-12-20 | infra | main `a9d53da` | 5 单整合：core 底座 / ShopRoller+RollModifier / 3★ 探针 79.7% / 24 只 3★ 实装 / 12 饰品 + CI gdtoolkit 4.5.0 | 953/953 · lint ok · golden 6/6 · 已推 origin | 龙伟验收并授权自主循环 |
| 2026-12-21 | loop-setup | `c55c506` | 建立自主循环（本文件 + cron 每 4h + skill）；commercial-plan 状态同步 | 文档变更 | 首个周期将执行 `stage-2` |
| 2026-12-21 | stage-2 | `5963729` | 第二关 `stage_2`（夕照河堤·第二站，6 回合/5 心/4 事件、更硬敌阵与权重）+ 解锁存档（`meta.unlocked_stages`，通关 stage_1 解锁 stage_2）+ 快照 `stage_id` + 选关页 `StageSelectScreen`/路由 `stage_select`（标题→带队人→选关→开跑）+ `balance_probe --stage=stage_2` 基线 + 抽帧 vision 复核 + 修 `capture_story_intro`/`capture_bgm` 走选关 | 969/969（+16）· lint ok · golden 6/6 未变 · validate ok · stage_2 基线在带 | 新屏未入 golden（新增 `scripts/capture_stage_select.gd` 抽帧在 `/Users/work/loaf-line-artifacts/stage-select/`）；下一项 `collection` |
| 2026-12-21 | collection | `e2503d5` | 图鉴页 `collection`（`CollectionScreen` 三标签：24 棋子立绘/名字/稀有度价格/羁绊/赛后一句/1★2★3★ 文案、12 饰品图标/benefit/cost/价格、9 羁绊两档效果；全读 data/roster·units·skills·story·items·habits；滚动条隐藏；`-- --route=collection`；标题页「图鉴」入口 `BtnCollection`）+ 抽帧 OCR 复核（`/Users/work/loaf-line-artifacts/collection/`） | 976/976（+7）· lint ok · golden 6/6（title 因新增图鉴入口更新；其余 5 屏 0 差异）· validate ok | 图鉴全量展示（未见剪影/收集 meta 留后续项）；下一项 `daily-challenge` |
| 2026-12-21 | daily-challenge | `b62c62f` | 每日挑战：`core/daily_challenge.gd`（`seed_for_date` 走 `RngStreams.derive_seed(20261221, "daily/"+date)` 锁定契约、本地日期/时区边界、计分、只升不降合并；配置 `data/daily/daily.json`）+ `GameSave.meta.daily_best{date:{cleared,rounds,stars,leader,score}}`（30 天上限）+ `RunSaveBridge` 每日用日期 seed（主线仍 seed 1）、不写/不清主线 `run` 槽不记 `runs_*` 只记当日最佳 + 标题「今日挑战 · MM-DD [· 今日最佳 通关/第N回合]」→ 选带队人 → 直接开 stage_1（每日再来一局保持每日模式；回标题不清主线断点）+ 抽帧 `scripts/capture_daily_title.gd` OCR 复核（`/Users/work/loaf-line-artifacts/daily-challenge/`；vision 403 走 OCR 兜底） | 989/989（+13，无加载失败脚本）· lint ok · golden 6/6（title 因新增按钮合法 `--update --only=title`；其余 5 屏 0 差异）· validate ok | 已推 origin `a796578`（cron 收尾时未自动推，主会话补推并实测推送门禁已放行）；无新增待拍板（全球同题排行需服务端/账号，已在 commercial-plan 记待拍板）；下一项 `park-ranger` |
| 2026-12-21 | park-ranger | `0e5e941` | `park_ranger` 阶段 2/3 空效果修复：`LeaderRuntime` 抽通用 `_scope_slots` / `_matching_units`，`battle_start_shield` 新增 `scope`（缺省 `all` / `back_all` / `back_support`）+ `skills` 白名单 + `extra_slots`（缺省与旧行为一致；bath_lifeguard 阶段 3 不动，无带队人基线逐字节不变）；`park_ranger` 阶段 1 不动（`back_support_ready`），阶段 2「巡护辅助」= 开场后排辅助棋子（摇尾巴/望风/合唱）各 +1 护盾、阶段 3「整排巡护」= 开场后排三格各 +1 护盾；试过阶段 2 `back_all` + 阶段 3 `all`（80 局均值 R6 0.725）与 `back_all×2`（R6 0.650 贴上限）超带未采用；测试 `test_leader_stages` 11→13 条（battle_start_shield 的 scope/skills/extra_slots 原语 + park_ranger 回合边界端到端）；文档 `data/leaders/README`、`docs/design/m2-roster-stages-leaders.md`、`data/balance/README`（park_ranger 复测表 + 3★ 三行）、`docs/design/commercial-plan.md`、`AGENTS.md`（991 + 带队人阶段契约） | 991/991（+2，无加载失败脚本）· lint ok · golden 6/6（leader 因阶段名改字合法 `--update --only=leader`，OCR 复核「第1回合 省去热身 · 第3回合 巡护辅助 · 第5回合 整排巡护」；其余 5 屏 0 差异）· validate ok · `balance_probe --leader=park_ranger` skip 80 局 R5 0.438→0.500 / R6 0.588→0.600、R3 0.650 不变，accept/random R5/R6 全 ≤0.65 | cron 内 push 被门禁拦（本地 main 已就绪，待主会话 push origin）；下一项 `stage-1-hard` |
| 2026-12-21 | loop-v2 | (本提交) | 循环工程化：结构化状态 JSON + `loop_state.py`、`loop_health.sh` 开轮体检、独立只读复核 cron + `loop_review.py`、失败熔断 watchdog；补 `tests/tools/test_stage_tool.py` 在新增 stage_2 后的 order/index 断言（被体检发现） | Python 15 项通过 · 体检 OK · 全量门槛随后复核 | 来源：Anthropic long-running harness / Ralph loop / Cognition 单写者 / Temporal durable execution 对照后补强 |
| 2026-12-21 | stage-1-hard | `cf20f9c` (+`3b97477`) | 可选困难关 `stage_1_hard`「午睡公园·加练场」（`order: 3`、`hard: true`、`unlock_after: "stage_1"`；6 回合 / 5 心 / 3 事件 box_delivery/nap_bell/shower；敌阵星数 5→7→8→8→8→9、权重 92/7/1 → 58/30/12）；`sim/stage_schema.gd` 校验 `hard`/`unlock_after`、`stage_tool.py` 同步；`StageService.unlock_after_of/stages_unlocked_by`（带 `unlock_after` 的分支关不占 `next_stage_id` 线性链）→ `GameSave.finish_run` 通关 stage_1 同时解锁 `stage_2` 与 `stage_1_hard`；选关页摘要「困难 · 6 回合 · 5 心 · 事件 3 条」+ 锁定提示读 `unlock_after`；`tests/unit/test_stage_1_hard.gd`（10 条）+ `test_stage_1_hard_balance.gd`（3 条）与 `stage_1_hard` 基线 fixture；`capture_stage_select.gd` 新增困难关抽帧 + macOS OCR 复核（`/Users/work/loaf-line-artifacts/stage-select/`） | 1004/1004（+13，无加载失败脚本）· lint ok · golden 6/6（0 像素差异，未改 golden）· validate ok · Python 15 项通过 · stage_1_hard skip/accept/random R4~R6 全在 0.30~0.55（seed 41~80 复跑同在带） | cron 内 push 被门禁拦（本地 main 已就绪，含本日志提交；待主会话 push origin）；下一项 `story-beats` |
| 2026-12-21 | story-beats | `5074b28` (+docs) | 局中叙事节拍：`data/story/beats.json`（`round_open` 1/3/final、`match_point`、`losing_streak` 2/3、`star3` `{name}`）+ `view/story_beats.gd`（纯状态机：每个 key 每局只出一次，`state()`/`restore()`/`suppress_for_resume()`）+ `view/story_beat_toast.gd`（单行纸胶囊，2.8s 淡出、点短条可跳过、排队、不挡操作、不进战斗日志，羁绊横幅在播时下移避让）+ `view/story_copy.gd:beats()` 读表 + `run_demo._refresh_phase` 接线 + `RunSaveBridge` 把 `story_beats{seen,loss_streak}` 并入 run 断点快照、恢复压制不重播（含老快照）+ `scripts/visual_capture.gd` 拍稳态前清临时短条 + 抽帧 `scripts/capture_story_beats.gd`（4 张：round1/star3/match_point/settle_streak 在 `/Users/work/loaf-line-artifacts/story-beats/`，OCR 复核单行完整）+ `tests/unit/test_story_beats.gd` 9 条 | 1013/1013（+9，无加载失败脚本）· lint ok · golden 6/6（0 像素差异，未改 golden）· validate ok · Python 15 项通过 | cron 内 push 被门禁拦（本地 main 领先 origin，含 stage-1-hard 与本次；待主会话 push origin）；下一项 `unlock-meta` |
| 2026-12-21 | unlock-meta | `848fe3d` (+本 docs) | 局外解锁（纯内容，不卖数值）：`data/meta/unlocks.json` 5 条图鉴「手记」彩蛋（通关 1/3/5、每日挑战通关 1 天、失败 3 次）+ `core/unlock_table.gd`（派生判定 / 进度提示 / `sync()` 首次登记，老存档缺 `unlocks` 也按计数认）+ `GameSave.meta.unlocks` 持久化（`finish_run()` 返回本次新解锁、`sync_unlocks()` 给每日挑战）+ `RunSaveBridge` → `run_demo.queue_unlock_toasts()`（复用 `StoryBeatToast` 结算短条「新解锁 手记 · <标题>」）+ 图鉴第四标签「手记 N/M」（锁定卡不透明纸底「未解锁 · 还差 N 次…」/ 解锁卡立绘+正文）+ 抽帧 `scripts/capture_unlock_meta.gd`（3 张在 `/Users/work/loaf-line-artifacts/unlock-meta/`；vision 403 走 macOS Vision OCR 复核：手记 0/5 五条锁定提示齐全、3/5 三条已解锁正文完整、结算短条「新解锁 手记 · 第一篇手记」单行）+ `tests/unit/test_unlock_meta.gd` 8 条 | 1021/1021（+8，无加载失败脚本）· lint ok · golden 6/6（0 像素差异，未改 golden）· validate ok · Python 15 项通过 | 保留 3 位带队人 / 24 棋子默认可用（只加内容）；cron 内 push 被门禁拦（本地 main 领先 origin，待主会话 push）；下一项 `scheduler-adopt` |
| 2026-12-21 | scheduler-adopt | `1d89342` (+本 docs) | `RunDemoBattlePlayback` 施法前摇（windup → strike）从手写 `elapsed_ms` 累加切到 `GameScheduler`：`_begin_cast` 按 `windup_ms/1000` 排 `tag="cast"` 任务、`advance(delta, speed)` 委托 `_scheduler.advance`、`pending_elapsed_ms()` 读调度器时间轴；`cancel_cast`/`flush_cast`/新施法先 `cancel_tag("cast")` 防旧任务误打新前摇；新增 `scheduler_pending_count()` 供测试；`vfx_impact.gd` 顿帧（`ignore_time_scale` + 真实毫秒看门狗）与调试页（已是 `_process` 手动步进 + `step_ms()` 测试时间轴）评估保留并写进 architecture-foundations 后续可迁理由；`docs/review`/`designs/`/过期文档链接 grep 无残留（仅队列行文字，随状态更新） | 1026/1026（+5，无加载失败脚本）· lint ok · golden 6/6（0 像素差异）· validate ok · Python 15 项通过 · 行为/画面不变（`test_skill_cast_timing.gd` 原契约全绿） | cron 内 push 被门禁拦（本地 main 领先 origin，待主会话 push）；下一项 `i18n-foundation` |
| 2026-12-21 | i18n-foundation | `3027fd2` (+本 docs) | 国际化基础：`core/i18n.gd`（`I18n.t` 点分 key + `{name}` 占位符、缺 key 回退 `zh_CN` 再原样返回并记 `missing_keys()`、`set_locale/install_table` 预留切换，读表走 `GameAssets.json`）+ `data/i18n/index.json` + `data/i18n/zh_CN.json`；试点 key 化 `view/title_screen.gd`、`view/app_shell.gd`（继续/今日挑战动态文案）、`view/leader_screen.gd`、`view/story_settle_panel.gd`、`view/run_end_chrome.gd`；`tests/unit/test_i18n.gd` 7 条；`docs/design/i18n.md` + `data/i18n/README.md` + AGENTS/ARCHITECTURE 同步；未改数据内容文本、未做语言切换 UI | 1033/1033（+7，无加载失败脚本）· lint 272 文件 ok · golden 6/6（0 像素差异）· validate ok · Python 15 项通过 | 上一轮 timeout 中断收尾，本轮在 main 复跑门槛后补齐登记；cron 内 push 仍被门禁拦（本地 main 领先 origin，待主会话 push）；空队列按 §3 补 `i18n-pages`（下一项） |
| 2026-12-21 | i18n-pages | `dc96e24` (+本 docs) | 界面文案二期 key 化：`data/i18n/zh_CN.json` 加 `settings.*`/`shop.*`/`item.kind_*`/`collection.*`/`tutorial.*`/`settle.stats`；`view/settings_screen.gd` 全量、`shop_sheet.gd`（`CTA_AUTO/CTA_START/SHELF_TIP` 常量改 `cta_auto()/cta_start()/shelf_tip()` 静态函数 + 按钮/提示）、`run_demo_shop_view.gd`（无事件/主 CTA tooltip/零食饰品 hint）、`run_demo_copy.gd`（出售/事件条/饰品提示/结算统计）、`collection_screen.gd`（`TAB_LABELS` 改 `tab_label()` + 标题/返回/标签/手记/价格/羁绊/代价）、`tutorial_overlay.gd`（跳过按钮）；`tests/unit/test_i18n.gd` +3 条（设置页/图鉴页/商店文案随语言切换、`missing_keys()` 空）、`test_shop_flow.gd` 改静态函数调用；`docs/design/i18n.md` §4.1 + `data/i18n/README.md` + AGENTS 同步 | 1036/1036（+3，无加载失败脚本）· lint 272 文件 ok · golden 6/6（0 像素差异，未改 golden）· validate ok · Python 15 项通过 | 中文逐字不变；cron 内 push 被门禁拦（本地 main 领先 origin，待主会话 push）；按 §3 空队列补 `i18n-battle-pages`（下一项） |
| 2026-12-21 | i18n-battle-pages | `856aea4` (+本 docs) | 界面文案三期 key 化：`data/i18n/zh_CN.json` 加 `stage.*`/`top_menu.*`/`battle_exit.*`/`hud.*`/`skill_info.*`/`settle.kicker|awards_title|fallback_action`/`battle.*`/`story.unlock_*`/`leader.stage_*`（共 60 key）；`view/stage_select_screen.gd` 全量（标题/返回/出发/关卡摘要/锁定提示）、`top_menu.gd`（OPTIONS 改 `label_key` + 设置卡/开关文案 `top_menu.toggle`）、`battle_exit.gd` 离开确认全量、`hud_bar.gd`（标题/胜/回合）、`skill_info_panel.gd` 静态标签 + `run_demo_skill_info.gd` 我方/敌方、`run_battle_awards.gd` 标题、`run_demo_phase.gd`（VS 回合/暂停/回商店兜底/带队人阶段前缀）、`run_demo.gd`（暂停/倍速/日志/结算 kicker/暂停卡/解锁短条/事件阻断/备战席满）；`tests/unit/test_i18n.gd` +2 条（选关页/顶栏菜单随语言切换、缺 key 空）；`docs/design/i18n.md` §4.2 + README + AGENTS 同步 | 1038/1038（+2，无加载失败脚本）· lint 272 文件 ok · golden 6/6（0 像素差异，未改 golden）· validate ok · Python 15 项通过 | 中文逐字不变；战斗日志模板/状态习性名/操作流水/sim 称号理由留 `i18n-battle-log`（下一项）；cron 内 push 被门禁拦（本地 main 领先 origin，待主会话 push） |
| 2026-12-21 | i18n-battle-log | `3214064` (+本 docs) | 界面文案四期 key 化：`data/i18n/zh_CN.json` 加 `battle.feed.*`(22)/`battle.status.*`(17)/`battle.reason.*`(7)/`battle.habit.*`(28)/`battle.bubble.*`(4)/`battle.skip_bubble.*`(8)/`battle.oplog.*`(22)/`award.title|line.*`(8) + 3 条 `battle.*` 提示（共 119 key，146→265）；`view/run_demo_battle_feed.gd` 整行模板+`status_name/reason_name/habit_name`（`I18n.has` 缺条目回显原 id，转 public）；`view/feedback_scheduler.gd` 删 `STATUS_LABELS` 改 `status_label()` 委托 feed 同源表、`_skip_bubble_text`/免疫/扑空/没目标/毛团挡下气泡走 key；操作流水 `run_demo.gd`（接受/跳过/买不起/买到提示/出售/刷新/开战/日志开关/暂停/继续/放弃）+ `run_demo_copy.gd:settle_log_line` + `run_end_chrome.gd` + `run_save_bridge.gd` + `run_phase_chrome.gd` 两条提示 + 一键上阵空场 toast；`sim/battle_awards.gd` `CATEGORIES.title`→`title_key`、称号理由 `award.title|line.*`（sim 只用 core I18n）；`tests/unit/test_i18n.gd` 12→16 条（日志模板/状态名、FeedbackScheduler 状态签与气泡、BattleAwards 称号理由、结算流水随语言切换），`test_pool_wire.gd`/`test_philosophy_batch3.gd` 改调 `FeedbackScheduler.status_label()`；`docs/design/i18n.md` §4.3 + README + AGENTS 同步 | 1042/1042（+4，无加载失败脚本）· lint 272 文件 ok · golden 6/6（0 像素差异，未改 golden）· validate ok · Python 15 项通过 | 中文逐字不变；cron 内 push 被门禁拦（本地 main 领先 origin，待主会话 push）；按 §3 补 `i18n-settle-actions`（下一项） |
| 2026-12-21 | i18n-settle-actions | `b571b07` (+本 docs) | 界面文案五期 key 化：`data/i18n/zh_CN.json` 加 `settle.title.win|lose|run_clear|run_over`、`settle.action.back_to_shop|replay`、`settle.bandage_copy`（7 key，265→272）；`sim/run_loop.gd` `_settle_title()`/`settle_actions()` 改走 `I18n.t`（未加 public 方法，守 40 上限），`const BANDAGE_COPY` 撤 → `const BANDAGE_COPY_KEY`；`sim/run_memory.gd` + `view/ui_formal_copy.gd` + `test_run_memory_bandage.gd` 改 `I18n.t(RunLoop.BANDAGE_COPY_KEY)`；`view/run_demo_phase.gd` 新增 `static settle_action_icon(phase)`（RUN_CLEAR/RUN_OVER→refresh、SETTLE→back）替代 `find("再")`；`tests/unit/test_i18n.gd` 16→19 条（标题/动作随语言切换、创可贴提示随语言切换、图标按相位取）；`docs/design/i18n.md` §4.4 + `data/i18n/README.md` + AGENTS 同步 | 1045/1045（+3，无加载失败脚本）· lint 272 文件 ok · golden 6/6（0 像素差异，未改 golden）· validate ok · Python 15 项通过 | 中文逐字不变；已推 origin `b571b07`；空队列按 §3 补 `i18n-locale-persist`（下一项） |
