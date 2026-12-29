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
| 211 | `stage-select-route-depart` | 特色：选关路由页「出发」接通主壳开局（结算下一关→出发直接进带队人页） | `view/stage_select.gd:_on_depart` → `GameRouter.to_scene(ROUTE_MAIN, {"action":"depart","stage_id":stage_id})`；`AppShellRunWiring.apply_route_action` 增 depart 分支 → `begin_stage_depart(host, stage_id)`（校验已解锁、置 `_pending_stage_id`/`_daily_mode=false`、`_show_leader()`）；`app_shell._on_leader_depart` 有 pending 直接 `_on_stage_depart(_pending_stage_id)` 跳二次选关；back/title/replay 清 pending；主流程与每日支路零变化；新 `test_stage_select_route_depart.gd` ≥6 条；0 新 key；golden 6/6（全文见 state acceptance） | queued |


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
| 2026-12-30 | settle-stage-unlock | `537e6f6` (+本 docs) | 特色：结算卡「已解锁新关卡」提示（首次通关 stage_1 后在结算屏看得见 stage_2 / stage_1_hard 入口）——新增 `view/settle_stage_unlock.gd`（`SettleStageUnlock`，全 static、host 为结算卡 VBoxContainer、不反向引用宿主类）：`build(panel)` 建 `SettleStageUnlock` 纸胶囊行（叶绿 0.22 底、圆角 8、内边距 8×4、0 描边；`SettleStageUnlockIcon` = `UiIcons.texture("flag", UiArt.COL_LEAF_DK)` 22×22 + `SettleStageUnlockLabel` 19 号粗体 `COL_LEAF_DK`，默认 `visible=false`，幂等）、`compute(run, opts)` 返回 `{visible, ids, text}`、`refresh(panel, run, opts)` 刷文案/显隐（写 `stage_ids`/`text` meta）；`visible` 三条件 = phase == RUN_CLEAR、`opts.daily_date == ""`（每日挑战不解锁）、`opts.new_stage_ids` 非空；文案 = `settle.stage_unlock` + 分隔（zh「：」/ en ": "）+ 每个 id 的 `I18n.content_text("stages", id, "name", raw)`（raw 取 `StageService.load_stage(id).get("name", id)`，与选关页 `stage_name` 同源；多关卡 zh 用「、」en 用 ", " 连接）；新解锁来源：`view/run_save_bridge.gd:save_breakpoint` 主线 RUN_CLEAR 分支在 `finish_run` **之前**读 pre_meta 算 `StageService.stages_unlocked_by(stage_id)` 里 `not StageService.is_unlocked(id, pre_meta)` 的 id 写 `_demo._run_new_stage_unlocks`（`run_demo.gd` 新增字段默认 `[]`，`start_or_resume`/`restore` 与 `app_shell_run_wiring` 切关时清空）；`_new_stage_unlocks(run, game_save = null)` 单一口径，`RunDemoPhase.show_settle` 首次刷新时（早于 save_breakpoint）先按 pre_meta 同口径预览、落盘后沿用 `_run_new_stage_unlocks` 稳定不跳；接线：`RunDemoModals._build_settle_card` 在 `RunItemCosts.build(panel)` 之后 / `SettleCoinReward.build(panel)` 之前建，`RunDemoPhase.show_settle` 携 `_daily_date` / `_run_new_stage_unlocks` 调 refresh；双表 +1 key `settle.stage_unlock`（zh「已解锁新关卡」/ en「New stages unlocked」，488→489，`test_i18n_daily_title_source`/`test_i18n_residual_scan`/`test_i18n_residual_view_copy`/`test_codex_star3_progress`/`test_title_badge` 五处计数同步）；新 `tests/unit/test_settle_stage_unlock.gd` 8 条（源码契约与接线顺序 / 胶囊节点样式无描边 / compute 规则与 zh 文案 / en_US 无中文+540 宽不溢出 / 双表 489 / 真实首通 stage_1 显示两关名字且在卡内不挡主按钮+二次刷新稳定 / 重复通关无新解锁隐藏+RUN_OVER 隐藏 / 每日挑战隐藏且不写解锁表）；`scripts/capture_settle_stage_unlock.gd` 真渲染抽帧 zh/en（OCR 复核 zh y=385 单行、en 两行换行不压金币行）；只读展示不改 sim 规则 / run 快照 / 存档字段 | Tests 2301（2293+8，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（638 文件）· golden 6/6 零像素差异 · `[stage_schema] ok` · python tools 21 OK · 提交 15 文件无 `.import/.uid/.translation` · 平衡 fixtures 未改 | 纯表现新增行无静帧变化（golden settle 为中场结算不触发）；队列空 → 补 210 `settle-next-stage`（特色：结算卡「下一关」入口→选关页预选） |
| 2026-12-30 | settle-next-stage | `1dc85da` (+本 docs) | 特色：结算卡「下一关」入口（通关 stage_1 一键去选关页并预选 stage_2，衔接上一单已解锁提示）——新增 `view/settle_next_stage.gd`（`SettleNextStage`，全 static、host 为结算卡 VBoxContainer、不反向引用宿主类）：`build(panel, callbacks)` 建 `SettleNextStageRow`（CenterContainer）内 `SettleNextStageBtn`（`UiArt.style_button(btn, "paper")` + `UiArt.set_button_icon(btn, "go")`，默认 `visible=false`，pressed 接 callbacks["on_next_stage"]）；`compute(run, opts)` 返回 `{visible, next_id, text}`：可见四条件 = phase == RUN_CLEAR + `opts.daily_date == ""` + `next_id = StageService.next_stage_id(snap.stage_id)` 非空 + `StageService.is_unlocked(next_id, meta)`（meta 取 `opts.meta` 否则 `GameSave.new().load_meta()`）；文案 `I18n.t("settle.next_stage", {"name": 关卡名})`，关卡名走 `I18n.content_text("stages", next_id, "name", raw)`（与选关页 `stage_name` 同源）；`refresh(panel, run, opts)` 刷文案/显隐/失败回退写 meta；`current_next_id(panel)` 读 meta；接线：`RunDemoModals._build_settle_card` 在 `SettleCoinReward.build` 之后 / `SettlePrimaryBtn` 之前建，`RunDemoModals.on_next_stage_pressed(demo)` → `GameRouter.to_scene(GameRouter.ROUTE_STAGE_SELECT, {"stage_id": next_id})`（层级页压历史栈），`run_demo._on_next_stage_pressed` 薄委托 + `RunDemoUiBuild` callbacks 加 `on_next_stage`；`RunDemoPhase.show_settle` 在首次刷新时（早于 save_breakpoint）用 `_next_stage_meta_preview(new_stage_ids)` 预演 unlock（与 SettleStageUnlock 同口径），落盘后一致不跳；路由侧：`view/stage_select.gd:_on_route_enter(args)` 读 `args.get("stage_id", "")` 调 `select_stage`；`StageSelectScreen` 新增公开 `select_stage(stage_id) -> bool`（已解锁才选中并点亮 CTA，锁定/未知/空返回 false no-op）、`_preselect` 字段 + `_apply_preselect()`，`refresh` 重建后重新应用预选（切语言保留），`_select` / `clear_selection` 清预选；双表 +1 key `settle.next_stage`（zh「下一关：{name}」/ en「Next stage: {name}」，489→490），五处 i18n 计数同步（含 `test_settle_stage_unlock` 计数）；新 `tests/unit/test_settle_next_stage.gd` 10 条（源码契约与接线 / 节点样式无描边 / compute 规则与文案 / refresh 回退 / en_US 无中文+540 宽不溢出 / 双表 490 / 真实流程通关后可见且不挡主按钮 / 点击跳选关页预选 stage_2 / back 回 main / select_stage 预选与 refresh 保留、锁定 no-op、重复通关可见、每日与 RUN_OVER 隐藏）；`scripts/capture_settle_next_stage.gd` 真渲染抽帧 `/Users/work/loaf-line-artifacts/settle-next-stage/{settle_next_zh,settle_next_en}.png`（OCR 复核 zh y=487「→ 下一关：夕照河堤•第二站」/ en y=557「→ Next stage: Sunset Riverbank •Stop 2」单行不挡「再来一局」，无描边不重叠）；只改 view + data/i18n + 测试，不改 sim 规则 / run 快照 / 存档字段 / 平衡 | Tests 2311（2301+10，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（640 文件）· golden 6/6 零像素差异 · `[stage_schema] ok` · python tools 21 OK · 提交 17 文件无 `.import/.uid/.translation` · 平衡 fixtures 未改 | 纯表现新增按钮行无静帧变化（golden settle 为中场结算不触发）；结算→选关闭环打通；队列空 → 补 211 `stage-select-route-depart`（特色：选关路由页「出发」回主壳直奔带队人/开局，修「下一关→出发只回标题」断头） |
