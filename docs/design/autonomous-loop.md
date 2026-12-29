# 自主迭代循环（Autonomous Dev Loop）

> 2026-12-20 龙伟授权：以后不频繁介入开发，由自主循环持续迭代《趴趴战线》。
> 每个周期（cron，每 30 分钟；并发锁防重叠）只推进**一个功能切片**：开轮体检 → 绿灯 → 合 main → 推 origin → 更新状态 JSON 与本文件。
> **文档瘦身规则（2026-12-24）**：§3 只保留未完成项（完成后移除，状态/commit 在 `autonomous-loop.state.json`，历史见 `loop-queue-archive.md`）；§5 只镜像最近 2 行，完整日志按月份写 `docs/design/loop-log-YYYY-MM.md`（2026-12 已归档），`scripts/loop_health.sh` 强制本文件 ≤220 行 / ≤20 KB。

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
- 测试脚本解析失败不会让 GUT 退出非 0：必须核对 `Tests` 总数 ≥ 基线（当前 1888）+ 本次新增，并 `grep "Failed to load script\|Ignoring script"`。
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

> 队列状态以 `autonomous-loop.state.json` 为唯一事实来源，用 `python3 scripts/loop_state.py next|start|done|fail|block|add` 读写；下表只保留人看的验收要点，状态列在每轮收尾时同步。一轮只改自己那项，失败/中断记 `wip` 下轮优先续。
>
> 往队列插单（不再手抠 JSON）：`python3 scripts/loop_state.py add --id <id> --title "<标题>" --acceptance "<验收要点>" [--order N]` —— 新项 `{id, order, title, acceptance, status:"queued", attempts:0}`；`id` 非空且不重复、`--order` 缺省取 `max(order)+1` 且不能与现有项冲突（违规报错返回非 0、不改文件）；写完内部跑 validate 并由 `save_state` 原子落盘。要抢下一个跑就给比当前最小 queued 更小的 `--order`（注意会同步改人读表：§3 队列表补行、§4 已拍板类加 `approved_by` 说明）。

按顺序取第一个 `queued`：

> 主文档只保留未完成的行；完成后从下表移除（机器状态/commit 在 state JSON，历史验收见 `docs/design/loop-queue-archive.md`）。

| 顺序 | ID | 目标 | 验收要点 | 状态 |
|---|---|---|---|---|
| 192 | `ux-leader-v2` | UX refresh · 带队人页 v2（664×356 卡 + 阶段小格 + 底部悬浮栏） | 按 `docs/design/ui-redesign/ux-refresh.md` §2：三张带队人卡 664×356（y=166/538/910 间距 16 圆角 36；未选纸底 / 已选暖橙纸底 + 已选橙胶囊，无描边）；左列 `LeaderSpritePlate` 196×220 纸底 + 184 精灵（不透明不压暗）+ 起始/推荐胶囊；右列名字 40 + 定位短句 + 被动框 + 成长阶段框（3 回合小格 `leader.stage_round` 摘要 + 展开 `SkillInfoCopy.leader_stage_rows`）；Header `LeaderCountPill`（`leader.count_pill`）；`BtnLeaderContinue` 断点入口（仅有存档）；底部 `LeaderBottomBar`（`BtnLeaderBack` 112×96 + `BtnLeaderGo` 渐变 CTA，未选禁用不触发）；保留契约节点名；双表新增 `leader.*` + 同步计数断言；720×1560 与 720×1400 无溢出；无描边；golden 合法 `--update --only=leader`（余 5 屏零差异）+ 真渲染抽帧 OCR；全量 GUT 无加载失败脚本、lint ok、validate ok、python tools 全过、提交无 `.import/.uid/.translation`；docs+AGENTS 同步。 | queued |

队列空或全被阻塞时：读 `docs/design/commercial-plan.md` 的未完成项与代码 TODO，挑一个低风险、可验证的切片，先写进本队列（状态 `queued`）再进入下一周期执行；不要空转。

## 4. 待龙伟拍板（自主循环不擅自做）

- **已拍板（2026-12-22 龙伟）**：首页 / 图鉴 pen.dev 重设计稿（`docs/design/ui-redesign/`）由自主循环落地——队列 29 `ui-home-redesign` → 30 `ui-codex-redesign` → 31 `ui-motion-pass`，不算待拍板；规格见 `docs/design/ui-redesign/home-codex-redesign.md`。
- **已拍板（2026-12-22 龙伟）**：摊位「阿橘的杂货摊」= 纯外观收集 + 局外金币（不进场内数值、不做锻造/养成/卖饰品）——队列 64 `stall-coins` → 65 `stall-store` → 66 `stall-page` → 67 `stall-title-wear`，不算待拍板；规格见 `docs/design/stall/README.md`。
- **已拍板（2026-12-28 龙伟）**：战斗画面双方羁绊条（HUD 下简洁图标+个数，点图标才出羁绊面板；只做 BATTLE 相位展示、不改 `sim/` 规则）——队列 166 `battle-synergy-data` → 167 `battle-synergy-strip`，不算待拍板；规格见 `docs/design/battle-synergy/README.md`。
- **已拍板（2026-12-28 龙伟）**：摊位佩戴效果 = 纯外观展示位（称号先显示在首页 TopBar + 我的页 + 摊位提示；看板娘配饰/头像框/唱片/明信片仍待拍板）——队列 189 `stall-title-wear-visible`，规格 `docs/design/stall/wear-effects.md`。
- **已拍板（2026-12-29 龙伟）**：UX refresh v1 三屏改造（`docs/design/ui-redesign/ux-refresh.md`，原 `feat/ux-refresh` 分支只含设计稿 45adb80 已在 main）由自主循环落地——队列 190 `ux-profile-v2` → 191 `ux-home-v2` → 192 `ux-leader-v2`，不算待拍板。

- 首页/图鉴/我的 底部 HomeTabBar 的「摊位」tab：**已拍板（2026-12-22 龙伟：「按推荐的来，如果做不好还不如不做」）** = 「阿橘的杂货摊」纯外观收集 + 局外金币，不带局内数值；队列 64 `stall-coins` → 65 `stall-store` → 66 `stall-page` → 67 `stall-title-wear`，不算待拍板；规格见 `docs/design/stall/README.md`。皮肤包 / IAP 仍待拍板。
- 试玩切分 + IAP（StoreKit / Play Billing 或直接付费下载）、定价
- 商店素材（图标/截图/预告片定稿）、软著/备案/App Store 提审
- iOS 真机验收（BGM/特效/安全区/帧率）与 App Store Connect 操作
- 新美术风格、核心玩法循环大改、删减现有内容
- 需要付费账号/外部凭据的操作

## 4.5 循环工程化增强（v2，对齐业界长任务实践）

| 能力 | 落地 | 说明 |
|---|---|---|
| 结构化状态 | `docs/design/autonomous-loop.state.json` + `scripts/loop_state.py`（`status/next/add/start/done/fail/block/validate`） | 每轮只改 status/attempts/commit/note；原子写；done 重置 consecutive_failures，fail 累计并在 `max_consecutive_failures=2` 时返回退出码 3（CIRCUIT_OPEN）；Python 单测 `tests/tools/test_loop_state.py` |
| 开轮体检 | `scripts/loop_health.sh` | 开工前只读检查：无 merge 冲突/意外脏文件/state 合法/未落后 origin/validate 通过/核心 GUT 冒烟/Python 单测；FAIL 则本轮不写代码只报告（避免坏基线上叠活） |
| 单轮预算 | skill 约定 | 目标 ≤15 分钟、≤60 次 API 调用；做不完就落成 WIP 提交 + `loop_state.py fail`/notes，下一轮续，不硬塞大改 |
| 失败熔断 | `~/.hermes/scripts/loaf_loop_watchdog.sh`（Hermes cron no-agent，每 15 分钟） | 主循环 job 最近连续 ≥2 轮 `failed` → 自动 `hermes cron pause bfd0ad1ed31f` 并投递 Inbox 告警；恢复：`hermes cron resume bfd0ad1ed31f` |
| 独立复核 | cron「loaf-line 循环复核」（每 4 小时、新上下文、只读）+ `scripts/loop_review.py` + skill `loaf-line-review` | 独立重跑全量 GUT / Python 单测 / lint / golden / validate，并静态审计最近提交（禁提交文件、core/sim 分层越界、硬编码 unit_id、绕过 GameAssets/GameScheduler 的写法）；产出 PASS/WARN/FAIL 报告到 Inbox，不改仓库 |

## 5. 迭代日志

> 完整历史见 `docs/design/loop-log-2026-12.md`（当月新行继续追加至此文件）；本表只镜像最近 2 行，每轮追加后裁掉更早行（`scripts/loop_health.sh` 有大小上限门禁）。

| 日期 | ID | 分支 / commit | 内容 | 门槛 | 备注 |
|---|---|---|---|---|---|
| 2026-12-29 | ux-profile-v2 | `146090c` (+本 docs) | UX refresh v1 首单：我的页 v2（`view/profile_screen_parts.gd` 重写 + `view/profile_screen.gd` 同步）——四张纸卡填满 892→1396 空白：`ProfileCard_battle` 392（y168）/ `daily` 300（y580）/ `journal` 204（y900）/ 新增 `ProfileCard_titles` 248（y1124），x28 宽 664 gap 20 下缘 1372 距 TabBar 24；Header 108 加 `ProfileAvatar` 72×72 圆纸底（`ProfileAvatarIcon` cat 36）与佩戴称号胶囊（宽扣 72 不压头像）；数据块 `ProfileTile_*` 142 高标签 20 上/值 42 下 + 48 圆底 `ProfileStatIcon_*`；每日挑战新增 `ProfileDailyStreakStrip`（flame + `ProfileDailyStreakLabel`，0 天走 `profile.daily_streak_empty` 不编数字）；手记改 `ProfileJournalValue` 44 + `ProfileJournalProgress` 616×14 进度条 + `ProfileJournalHint`（`profile.journal_fraction` 改 `{unlocked} / {total}`、`journal_all_done`），删 `ProfileTile_journal`；新增 `ProfileCard_titles`（`ProfileTitlesOwned` 已拥有 N/M + 三张 `ProfileTitleTile_<id>` 196×100 已佩戴/已拥有/未解锁三态，读真实 `StallOffers.offers()` + `meta.stall_owned/stall_equipped`，空存档 0/3 全未解锁）；`UiIcons` 新增 `crown`/`lock`（31→33：`ui_icon_glyphs_misc.gd` + `ui_icon_shapes.gd` 分派 + 蒙版/形状哈希测试同步）；双表 460→474（+14 `profile.*`）；新 `tests/unit/test_profile_v2.gd` 9 条，`test_profile_screen(_parts)` 按新契约更新；profile 不在 golden；抽帧 `/Users/work/loaf-line-artifacts/profile-v2/{profile_zh,profile_en}.png` OCR+vision 复核 | 2178/2178（2169+9，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（610 文件）· golden 6/6 零像素差异 · `[stage_schema] ok` · python tools 21 过 · 提交 17 文件无 `.import/.uid/.translation` · 平衡 fixtures 未改 | 画面：我的页四卡填满、新增「我的称号」三态卡与连签条/手记进度条；抽帧 `/Users/work/loaf-line-artifacts/profile-v2/` + `scripts/capture_profile.gd`；队列下一项 191 `ux-home-v2` |
| 2026-12-29 | ux-home-v2 | `c5de62d` (+本 docs) | 首页 v2（`view/title_screen_bar.gd` + `title_screen_main.gd` + `title_screen_badge.gd` + `title_screen.gd` + `title_screen_parts.gd` 同步）：顶栏三件统一 64 高——`HomeProfilePill` 纸胶囊（圆角 32 / 纸底 0.90 / 柔影 12+(0,4)，52×52 `HomeAvatar` + cat 28 `COL_WOOD` + 22 粗体 `HomeLevelLabel`）/ `HomeTopRight` 右侧组 gap 12 贴右（`HomeCoinPill` 64 高纸胶囊 coin 28 @(18,18) + 26 粗体数字、`BtnSettings` 64×64 纸圆钮纯图标 `SettingsIcon` 30，text/tooltip 仍 `title.settings`、`clip_text` 不撑宽，en_US 右缘恒 692）；`layout_top_bar(host)` 按实时文案量宽重排（替换旧 `fit_settings_row`）；`HomeTitleBadge` 改贴 `HomeProfilePill` 右侧（顶栏中心 y=22），放不下落 TitlePlaque 左侧留白（宽 ≤186 / y=76）；`HomeStats`(32,1274,656×100) 三张等宽卡 `HomeStatCard_<id>`（约 210.67×100、圆角 26、纸底 0.92、柔影 14+(0,6)，上排 `HomeStatTop_<id>` / `HomeStatCaption_<id>` 19 粗体 + `HomeStatIconBg_<id>` 32 圆底 18 图标 trophy/book_open/flag、下排 `HomeStatValue_<id>` 32 粗体，roller 保留）；`TitlePlaque` 改纸卡 0.95 圆角 26 柔影 16+(0,6)、`TitleMain` 40 粗体；`UiIcons` 新增 `trophy`/`flag`（33→35，蒙版/形状哈希基线同步）；新 `tests/unit/test_home_v2.gd` 8 条；`test_title_screen_parts(_halves)` / `test_title_badge` / `test_ui_motion_coin` / `test_v1_shell_visual` 按新坐标更新；`scripts/capture_home_v2.gd` 真渲染抽帧 `/Users/work/loaf-line-artifacts/home-v2/{home_zh,home_en}.png` OCR 复核 | 2186/2186（2178+8，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（611 文件）· golden 仅 title 重拍（余 5 屏零像素差异）6/6 · `[stage_schema] ok` · python tools 21 过 · 提交 17 文件无 `.import/.uid/.translation` · 平衡 fixtures 未改 · `capture_i18n_en_us.gd` en_US 13 屏 `overflow_total=0` | 画面：首页顶栏统一 64 高、HomeStats 等宽统计条 + 圆底图标、TitlePlaque 纸卡；抽帧 `/Users/work/loaf-line-artifacts/home-v2/`；队列下一项 192 `ux-leader-v2` |
