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
- 测试脚本解析失败不会让 GUT 退出非 0：必须核对 `Tests` 总数 ≥ 基线（当前 1870）+ 本次新增，并 `grep "Failed to load script\|Ignoring script"`。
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
| 145 | `item-art-draw-extract` | 技术债：view/item_art.gd（341 行）12 件饰品绘制与像素原语拆到 view/item_art_draw.gd | 拆 view/item_art.gd（341 行）：新增 view/item_art_draw.gd（ItemArtDraw，全 static 纯函数、入参只有数值/数组/Color/Image、不碰节点树、不反向引用 ItemArt）：_blank/_put/_fill_ellipse/_fill_poly/_rect/_outline 6 个像素原语 + 12 个 _draw_*（dried_fish/old_box/yarn_ball/warm_pad/mini_boots/bandage/bell_collar/small_quilt/lemon_slice/bow/park_bench/morning_fan）原样搬迁（函数体逐字节一致）；view/item_art.gd 保留 INK/SIZE/IDS/icon_id_for_item/has_art/texture_for/image_for/_load_prototype + 18 个同名 static 薄委托，341 → ≤110 行（helper ≤260）；拆前录 12 件 image_for(item) 的 Image.get_data() sha256 基线锁 test；新增 tests/unit/test_item_art_draw.gd ≥5 条（薄委托逐条源码 + 行数锁 ≤110/≤260 + 全 static + helper 不反向引用 ItemArt；12 件像素 sha256 基线；未知 item 回落；has_art/icon_id_for_item 不改；64×64 尺寸与颜色抽样基线）；test_item_art*.gd 原断言不改；全量 ≥1883+5 无加载失败脚本、lint ok、golden 6/6 零像素差异、validate ok、python tools 过；AGENTS.md 与 docs/ARCHITECTURE.md 同步 | queued |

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
| 2026-12-27 | battle-loop-extract | `03f6afc` (+本 docs) | 技术债：`sim/battle.gd`（430 行，测锁 ≤430 零余量）开战/推进循环块拆到 `sim/battle_loop.gd`——新增 `BattleLoop`（139 行，全 static、host 为 Battle 实例动态读 _catalog/_board/_lines/_habits/_skills/_combos/_events/_action_queue/_queue_index/_beat/_finished/_winner/_started/_focus/_stats/_current_actor/_turn_attack/_faint_serial 并调 host._emit/host._resolve_actor_turn/host._check_finished/host._finish 等既有方法，不写 host: Battle 也不反向引用 Battle；独立 SIDE_PLAYER/SIDE_ENEMY 常量对齐 Battle.Side）：`start`/`step`/`run_until_end`/`beat_count`/`hp_total`/`force_finish`/`rebuild_queue` 7 函数原样搬迁（函数体逐字节一致，仅 `Side.PLAYER`→`SIDE_PLAYER`、裸 `_emit(...)`→`host._emit(...)` 等语法适配，`Callable(host, "_emit")` 接线不变）；`sim/battle.gd` 留 place/place_with_skill/habit_count/active_habit_tier/events/events_since/is_finished/winner/get_combatant 与 BattleTurn/BattleActions/BattleStats/BattleTargets/BattleDamage 薄委托 + 7 个同名薄委托（`_rebuild_queue` → `BattleLoop.rebuild_queue(self)`），**430 → 342 行**（≤360，helper 139 ≤240）；拆前拆后探针逐字节一致（A 阵容 start 事件 `8b3e4fc2…`、逐步 step `abcf2b0a…`×18 步、打完事件 `b5facd37…`、B run_until_end 100 事件 `8c9718ec…`×24 拍、G 9 只 `aa24687f…`×17 拍、上限 2 拍 draw `80b01d2c…`、force_finish timeout `7e73395e…`、队列 SHA `59cd25ad…`）；新 `tests/unit/test_battle_loop.gd` 7 条；`test_battle_actions.gd` 行数锁 431→361、`test_battle_turn.gd`「step 仍调 _resolve_actor_turn」断言改指 BattleLoop，其余原断言不改 | 1877/1877（1870+7，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（527 文件）· golden 6/6 零像素差异 · `[stage_schema] ok` · python tools 21 过 · 提交无 `.import/.uid/.translation` · balance fixtures 未改 | 行为/画面零变化（纯搬迁）；已推 origin `03f6afc`；队列补 `run-snapshot-sanitize-extract`（order 144）为下一项 |
| 2026-12-27 | run-snapshot-sanitize-extract | `e8d8fa3` (+本 docs) | 技术债：`sim/run_snapshot.gd`（324 行）11 个清洗纯函数拆到 `sim/run_snapshot_sanitize.gd`——新增 `RunSnapshotSanitize`（169 行，全 static 纯函数、入参只有 Variant/字典/数组、不碰节点树、不反向引用 `RunSnapshot`，`MAX_STAR := 3` 独立常量对齐 `RunLoop.MAX_STAR`）：`_sanitize_piece`/`_sanitize_pieces`/`_sanitize_field`/`_sanitize_offers`/`_sanitize_pairs`/`_sanitize_string_array`/`_sanitize_bool_array`/`_sanitize_dict`/`_sanitize_bool_dict`/`_safe_bool`/`_safe_int` 原样搬迁（函数体逐字节一致，仅 `RunLoop.MAX_STAR`→`MAX_STAR`）；`sim/run_snapshot.gd` 保留 capture/can_resume/resume_phase/restore/_restore_stage/_max_piece_uid + 11 个同名 static 薄委托（`const San := preload("res://sim/run_snapshot_sanitize.gd")` 转调；can_resume 相位判断合并为 `phase not in [...]` 等价、_next_piece_uid 提 `floor_uid` 一行与 `max_stage` 局部变量为等价重排），**324 → 199 行**（≤200，helper 169 ≤190）；拆前拆后探针逐字节一致（capture `ab50bbb5…`、restored_capture `479e8cdc…`、dirty_capture `bc264b81…`、11 个 sanitize 边界样本/safe_bool/safe_int/can_resume/resume_phase sha256 全同）；新 `tests/unit/test_run_snapshot_sanitize.gd` 6 条（源码契约/行数锁/全 static/不反向引用、薄委托与 helper 同源、清洗基线 sha、幂等、capture→restore 往返 sha、脏/坏快照回落）；`test_save_store.gd` 等原断言不改 | 1883/1883（1877+6，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（529 文件）· golden 6/6 零像素差异 · `[stage_schema] ok` · python tools 21 过 · 提交无 `.import/.uid/.translation` · balance fixtures 未改 | 行为/画面零变化（纯搬迁）；已推 origin `e8d8fa3`；队列补 `item-art-draw-extract`（order 145）为下一项 |
