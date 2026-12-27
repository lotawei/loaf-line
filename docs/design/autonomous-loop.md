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
- 测试脚本解析失败不会让 GUT 退出非 0：必须核对 `Tests` 总数 ≥ 基线（当前 1787）+ 本次新增，并 `grep "Failed to load script\|Ignoring script"`。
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
| 137 | `run-loop-battle-flow-extract` | 技术债：sim/run_loop.gd（866 行）开战/推进/放弃/回商店流程块拆到 sim/run_battle_flow.gd | 拆 sim/run_loop.gd（866 行）：新增 sim/run_battle_flow.gd（RunBattleFlow，全 static、host 为 RunLoop 实例动态读写 _battle/_field/_phase/_wins/_hearts/_round_index 等字段并调 host 既有 helper（_place_starred/_place_enemy_lineup/_settle_from_battle/_apply_settle_outcome/_any_player_fainted_or_missing/_has_any_field_unit/_round_cap/_apply_round_payout/_advance_leader_stage/_roll_shop）与 host.can_begin_battle()，不反向引用 RunLoop 避免 class_name 循环，同 sim/run_shop_actions.gd；Phase 用独立常量 PHASE_* 对齐 RunLoop.Phase）：begin_battle/step_battle/forfeit_battle/return_to_shop 原样搬迁（函数体逐字节一致，行为 / RNG 顺序 / last_battle_report / _settle_note 逐字不变）+ MAX_BEATS 常量真值迁 helper、宿主留 const 别名；RunLoop 保留 4 个同名薄委托（public methods 仍 40 不新增），866→≤700 行（测锁 ≤720）；新 tests/unit/test_run_battle_flow.gd ≥5 条（4 薄委托 + 源码契约含行数锁 ≤720/≤700 + 全 static + 不反向引用 + 常量别名同源、begin_battle 建 Battle/落阵/phase=BATTLE/清 notice、step_battle 推进与结束走 _settle_from_battle、forfeit_battle 掉心与 BattleReport、return_to_shop 推进 round/leader stage/冻结货品带入下一回合/roll_shop）；test_run_loop*.gd 原断言不改；balance fixtures 不变；全量 ≥1835+5 无加载失败脚本、lint ok、validate ok、python tools 过、golden 6/6 零差异；AGENTS.md 与 docs/ARCHITECTURE.md 同步 | queued |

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
| 2026-12-27 | skill-runtime-cast-extract | `98dcfd5` (+本 docs) | 技术债：`sim/skill_runtime.gd`（453 行）主动施法 / 效果分派块拆到 `sim/skill_cast.gd`——新增 `SkillCast`（261 行，全 static、host 为 SkillRuntime 实例动态读 `host._battle`/`host._philosophy` 并调 host 既有薄委托 `_effect_*`/`_emit_skill`/`_select_by_key`/`_pounce_with_squeezers`/`_heal_unit`/`_invite_lively`，不反向引用 `SkillRuntime`）：`on_battle_start`/`perform_as_action`/`can_cast_priority_skill`/`perform_priority_skill`/`after_basic_attack`/`on_revive`/`try_pounce`/`run_effect_list`/`apply_effect` 原样搬迁（函数体逐字节一致，事件字段 / RNG 顺序不变；`_apply_effect` match 分支与 `SkillStatusEffects`/`PhilosophyRuntime` 调用逐字不变）+ `FIRST_ACTION_TRIGGERS` 常量真值迁 helper、宿主留 const 别名；`sim/skill_runtime.gd` 保留 9 个同名薄委托（`on_battle_start`/`perform_as_action`/`can_cast_priority_skill`/`perform_priority_skill`/`after_basic_attack`/`on_revive`/`try_pounce`/`_run_effect_list`/`_apply_effect`）+ `setup`/哲学薄委托/`_effect_*` 薄委托/`_emit_skill`，**453 → 252 行**（≤300，测锁 ≤320）；新 `tests/unit/test_skill_cast.gd` 6 条（9 薄委托 + 源码契约 ≤320/≤320 + 全 static + 不反向引用 + 常量别名同源、`perform_as_action` 蓄力/释放两拍与 skill 事件逐字段、`can_cast_priority_skill` 白名单 + `perform_priority_skill` 三分支、`on_battle_start` 双方 `start_effects`+trigger、`try_pounce` 挤压态 `squeeze_pounce_target` + pounce 事件 + `on_revive`、`_run_effect_list` only_when / damaged_enemy / lively join 与 `_apply_effect` 分支逐值同源）；`test_skill_effect_handlers.gd`/`test_skill_interaction_handlers.gd`/`test_skill_status_effects.gd`/`test_philosophy_skills.gd`/`test_skill_star_tiers.gd`/`test_skill_star3_roster.gd` 原断言不改 | 1835/1835（+6，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（513 文件）· golden 6/6 零像素差异 · `[stage_schema] ok` · python tools 21 过 · 提交无 `.import/.uid/.translation` · `tests/fixtures/balance/*.csv` 未改 | 行为零变化（纯搬迁，事件/RNG 逐字不变）；`sim/skill_runtime.gd` 252 行 / `sim/skill_cast.gd` 261 行；队列下一项 `run-loop-battle-flow-extract`（order 137） |
| 2026-12-27 | debug-vfx-lab-extract | `0237f4a` (+本 docs) | 技术债：`view/debug/debug_vfx_lab.gd`（651 行）UI 构造/格栅与特效循环块拆两块——新增 `view/debug/debug_vfx_lab_ui.gd`（`DebugVfxLabUi`，221 行，全 static、host 为 lab 实例动态读写 `_btn_*`/`_status_label`/`_star`/`_family`/`_speed`/`_paused`/`_overlay` 并调 host 既有方法，不反向引用宿主）：`_make_label`/`_make_button`/`_make_row_button`/`_build_ui`/`_add_overlay`/`_add_footer`/`_sync_controls` 原样搬迁（节点名 `PaperBg`/`BtnBack`/`LabTitle`/`LabStatus`/`ControlRow`/`BtnReplayAll`/`BtnPause`/`BtnSpeed`/`Spacer`/`StarLabel`/`BtnStar_*`/`FamilyRow`/`BtnFamily_*`/`VfxOverlay`/`LabFooter`、坐标文案配色字号信号接线逐字不变）+ 常量真值 `FAMILY_ORDER`/`FAMILY_SHORT`/`FAMILY_TAG`/`FAMILY_COLOR`/`STARS`/`DEFAULT_STAR`/`SPEED_X2`/`COLS`/`ROWS`/`CELL_*`/`MARGIN_X`/`GRID_TOP`/`TOKEN_OFFSET`/`CAST_OFFSET_X`/`REPLAY_DELAY_MS`；新增 `view/debug/debug_vfx_lab_grid.gd`（`DebugVfxLabGrid`，281 行，全 static、单向复用 DebugVfxLabUi 常量与 `_make_label`，不反向引用宿主）：`_build_cells`/`_make_cell`/`_roster_ids`/`_read_json` + 特效循环 `_advance`/`_advance_cell`/`_spawn_effect`/`_pose`/`_drop_effect`/`_drop_all_effects` + `_apply_family_visibility` + 内嵌 `LabCell`/`PadArt` 原样搬迁（路径常量 `ROSTER_PATH`/`UNITS_DIR`/`SKILLS_DIR`/`VFX_DIR`/`DIRECTED` 真值迁 helper）；`view/debug/debug_vfx_lab.gd` 保留 public 测试接口（`cell_count`/`cell_unit_ids`/`visible_cells`/`effect_count`/`cell_info`/`effect_for`/`star`/`family`/`speed`/`is_paused`/`set_star`/`set_family`/`replay_all`/`set_paused`/`set_speed`/`step_ms`）与 18 个同名薄委托 + 常量别名，**651 → 291 行**（≤320）；`data/i18n/residual_whitelist.json` 两新 helper 各补 `debug_page` 条目；新 `tests/unit/test_debug_vfx_lab_parts.gd` 6 条（UI 节点/坐标/文案基线与按钮接线、`_sync_controls` 状态文案与选中样式、格栅 24 格/LabCell/PadArt/三行字 + 特效生成·推进·姿势·回收直调、常量别名同源、薄委托同源 + public 接口保留、源码契约 ≤320/≤260/≤320 + 全 static + 不反向引用 + 单向依赖）；`test_debug_vfx_lab.gd` 17 条原断言不改 | 1829/1829（+6，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（511 文件）· golden 6/6 零像素差异（debug 页不在 golden）· `[stage_schema] ok` · python tools 21 过 · 提交无 `.import/.uid/.translation` · `tests/fixtures/balance/*.csv` 未改 | 行为零变化（纯搬迁，节点名/坐标/文案/信号接线不变）；`view/debug/debug_vfx_lab.gd` 291 行；队列下一项 `skill-runtime-cast-extract`（order 136） |
