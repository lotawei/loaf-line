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
- 测试脚本解析失败不会让 GUT 退出非 0：必须核对 `Tests` 总数 ≥ 基线（当前 1750）+ 本次新增，并 `grep "Failed to load script\|Ignoring script"`。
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
| 123 | `philosophy-passives-halves-extract` | 技术债：sim/philosophy_passives.gd（526 行）按 行动钩子 / 被动伤害修正 拆成两个 helper | 新增 sim/philosophy_action_hooks.gd（PhilosophyActionHooks：on_own_action/on_skip_tick/attack_bonus/note_attack_resolved/on_wuwei_lay_turn/buff_misstep_swing/find_aura_unit/emit_bonus_habit/skill_effect_param/find_skill_effect）与 sim/philosophy_karma.gd（PhilosophyKarma：modify_incoming/account_damage/on_beat_tick/note_karma_debt/settle_karma/fortune_modify/on_ally_faint_after/trigger_enlighten/resolve_enlighten_end/roll_dodge/roll_whiff/cycle_has），全 static、host 为 PhilosophyRuntime 实例动态读 host._battle/_helpless_streak/_helpless_last_beat 并调 host._emit_shield_gain/host.on_damage_settled，函数体逐字节原样搬迁、互不引用、不反向引用 PhilosophyRuntime；sim/philosophy_passives.gd 只留同名 static 薄委托（PhilosophyRuntime 22 个薄委托与 skill_runtime/battle/测试直调路径不变）；新 tests/unit/test_philosophy_passives_halves.gd ≥5 条（薄委托同源行为、modify_incoming/roll_dodge/attack_bonus/on_wuwei_lay_turn 等逐值基线、源码契约行数与静态/不反向引用）；test_philosophy_passives.gd / test_philosophy_skills.gd 原断言不改；全量无加载失败脚本、lint ok、golden 6/6 零差异、validate ok、python tools 21 过；AGENTS.md 与 docs/ARCHITECTURE.md 同步 | queued |

队列空或全被阻塞时：读 `docs/design/commercial-plan.md` 的未完成项与代码 TODO，挑一个低风险、可验证的切片，先写进本队列（状态 `queued`）再进入下一周期执行；不要空转。

## 4. 待龙伟拍板（自主循环不擅自做）

- **已拍板（2026-12-22 龙伟）**：首页 / 图鉴 pen.dev 重设计稿（`docs/design/ui-redesign/`）由自主循环落地——队列 29 `ui-home-redesign` → 30 `ui-codex-redesign` → 31 `ui-motion-pass`，不算待拍板；规格见 `docs/design/ui-redesign/home-codex-redesign.md`。
- **已拍板（2026-12-22 龙伟）**：摊位「阿橘的杂货摊」= 纯外观收集 + 局外金币（不进场内数值、不做锻造/养成/卖饰品）——队列 64 `stall-coins` → 65 `stall-store` → 66 `stall-page` → 67 `stall-title-wear`，不算待拍板；规格见 `docs/design/stall/README.md`。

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
| 2026-12-25 | story-copy-data-extract | `d467cc8` (+本 docs) | 技术债：`view/story_copy.gd`（399 行）叙事表加载 / 本地化查表块拆出到 `view/story_copy_data.gd`（`StoryCopyData`，164 行，全 static、入参只有路径/字符串/字典/目录/表、不碰节点树、不反向引用 `StoryCopy`）：`STORY_DIR`/`EVENTS_DIR` 真值前移 + `read_dict`/`load_roster`/`load_cards`/`load_events`（DirAccess 扫 data/events 的 .json 按 id 收表）/`load_tables`（一次读齐 6 张表：roster/endings/cards/intro/events/beats）/`localize_beats`/`localize_beat_entry`（story id 模板 `beat_round_open_<key>`/`beat_match_point`/`beat_losing_streak_<losses>`/`beat_star3` 与 speaker·line 覆写逐字不变）/`active_tier`/`habit_name`/`ending_of`/`lesson_of` 原样搬迁；`view/story_copy.gd` 留 static 缓存 + reset（循环 clear 单表）/beats/roster_line/ending/lesson/habit_card/habit_snapshot/pick_habit_card/pick_bond_bonus/representative_unit/settle_line/event_flavor/intro_lines/_load_all + 11 个同名薄委托与 `STORY_DIR`/`EVENTS_DIR` 别名，**399 → 297 行**（≤300）；helper 164 行（≤170；验收原估 ≤140 不可达：为把宿主压到 ≤300 同批把 ending_of/lesson_of 本地化查表一并迁入）；新 `tests/unit/test_story_copy_data.gd` 8 条（read_dict 缺文件 {} / 实表、roster 24 池·cards 9 习性·events 5 件 flavor 基线、load_tables 六表、localize_beats story id 模板与 en_US 覆写·缺译回退·junk 安全、ending_of/lesson_of 本地化与空表、active_tier 档位夹取与 habit_name 覆写、薄委托同源与常量别名、源码契约 ≤300/≤170 行 + helper 全 static 不反向引用） | 1743/1743（+8）无加载失败脚本 · lint ok（477 文件）· golden 6/6 零像素差异 · validate ok · python tools 21 过 · balance fixtures 未动 · 已推 origin | 行为零变化，`test_story_data`/`test_story_beats`/`test_story_settle`/`test_story_intro_overlay`/`test_view_gameassets_reads` 原断言不改；队列空，补 order 122 `leader-runtime-effects-extract` |
| 2026-12-25 | leader-runtime-effects-extract | `2543fec` (+本 docs) | 技术债：`sim/leader_runtime.gd`（390 行）带队人阶段「效果应用」块拆出到 `sim/leader_effects.gd`（`LeaderEffects`，235 行，全 static、入参只有已解析 effects 数组 / run / battle / 字典 / 数组 / 整数、不碰节点树、不反向引用 LeaderRuntime，同 skill_interaction_handlers.gd 套路）：`apply_shop_effects`/`apply_battle_effects`/`ensure_item_offers` 与 `_params`/`_apply_opening_puddles`/`_apply_back_support_ready`/`_apply_battle_start_shield`/`_scope_slots`/`_slot_key`/`_matching_units`/`_has_offer_of_kind`/`_pick_shop_item`/`_shop_pool`/`_place_item_offer` 原样搬迁（函数体与拆分前逐行等价；effects 由宿主 `effects_for_round(def, round)` 解好传入——不反向引用避免 class_name 循环，helper 签名由 (run, def, round) 改 (run, effects)，行为不变）；常量 `EFFECT_*`/`BACK_SUPPORT_SKILLS`/`SLOT_NAMES` 真值迁 helper、宿主留 const 别名；`sim/leader_runtime.gd` 留 stages/active_stages/effects_for_round/stage_index_for_round/max_stage_index/stage_for_index/stage_notice/take_stage_notice/validate/_first_effect_type + 7 个同名薄委托（apply_shop_effects/apply_battle_effects/ensure_item_offers 与 _params/_scope_slots/_slot_key/_matching_units，`LeaderRuntime._matching_units` 契约与既有直调路径不变），**390 → 203 行**（≤220）；helper 235 行（验收原估 ≤220 不可达：14 个函数原样搬迁 + gdformat 顶层函数间 2 空行 + 12 行常量）；新 `tests/unit/test_leader_effects.gd` 7 条（薄委托转调与常量别名同源、3 leader×6 回合 delegate↔helper 护盾/充能/水洼三序列同源、逐值基线（浴场 R1/R3/R5 水洼分布与 +0/+0/+1 护盾、巡查员 R1 后左后中充能·R3 后左后中 +1·R5 后排三格 +1、暖垫不改战斗）、商店保底同源 + 件数·不同 id·零食/饰品基线、ensure_item_offers 默认/any/kinds 数组/满货架不超格、_scope_slots·_slot_key·_matching_units 白名单+extra_slots+阵亡+_params、源码契约 ≤220/≤240 行 + helper 全 static 不反向引用 + 宿主无迁出实现残留） | 1750/1750（+7）无加载失败脚本 · lint ok（479 文件）· golden 6/6 零像素差异 · validate ok · python tools 21 过 · balance fixtures 未动 · 已推 origin | 行为零变化（`test_leader_stages`/`test_leaders_v1`/`test_leader_layout` 原断言不改）；队列空，补 order 123 `philosophy-passives-halves-extract` |
