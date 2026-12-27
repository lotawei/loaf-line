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
| 133 | `title-screen-parts-halves-extract` | 技术债：view/title_screen_parts.gd（386 行）按 顶栏/主体块 二分 | 拆 view/title_screen_parts.gd（386 行）：新增 view/title_screen_bar.gd（TitleScreenBar，全 static、host 为 title_screen.gd 实例动态读写 _level_label/_coins_label/_stage_tag_label/_wins_label/_codex_label/_deepest_label/_streak_badge/_streak_label/_bubble_label/_bubble_anim/_coins_roller/_wins_roller/_codex_roller/_deepest_roller/_codex_total/_boss 并调 host.hooks_callback/host._on_boss_tapped，不反向引用 TitleScreen/TitleScreenParts）：flat/transparent_button_style/place/build_top_bar/fit_settings_row/build_title_plaque/build_boss/build_bubble 原样搬迁（节点名 BtnSettings/TopCoinPill/LevelBadge/TitlePlaque/BossLady/Bubble 等、坐标、文案 key、配色、字号、信号接线逐字不变）；新增 view/title_screen_main.gd（TitleScreenMain，全 static、host 同上，单向复用 TitleScreenBar.flat/place，不反向引用 TitleScreen/TitleScreenParts）：build_cta/secondary_visual/build_secondary/build_stats 原样搬迁；DESIGN_SIZE/CTA_POS/CTA_SIZE 常量真值迁 helper、view/title_screen_parts.gd 保留 const 别名（保持 TitleScreenParts.DESIGN_SIZE/CTA_POS/CTA_SIZE 可读且值不变）；view/title_screen_parts.gd 只留 12 个同名 static 薄委托 + 常量别名，386→≤90 行；新 tests/unit/test_title_screen_parts_halves.gd ≥5 条（顶栏/木牌/老板娘/气泡/CTA/次按钮/三格数据条节点名·坐标·文案基线、refresh_home 数值滚动与 en_US 设置钮越界拟合、薄委托同源、helper 全 static 不反向引用宿主、源码契约含行数锁 ≤90/不反向引用/单向依赖）；test_title_screen_parts.gd/test_home_redesign/test_ui_motion_pass/test_ui_motion_coin/test_home_bubble_rotate/test_i18n_en_us_layout 原断言不改；golden 6/6 零像素差异（title 零差异）；全量无加载失败脚本、lint ok、validate ok、python tools 过；AGENTS.md 与 docs/ARCHITECTURE.md 同步 | queued |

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
| 2026-12-27 | combatant-resources-extract | `71ccc00` (+本 docs) | 技术债：`sim/combatant.gd`（464 行，红线 ≤470）护盾/攻击加成/减伤/伸缩/记账计量块拆到 `sim/combatant_resources.gd`（`CombatantResources`，149 行，全 static、host 为 Combatant 实例动态读写 `_shield`/`_shield_gained`/`_stretch_ready`/`_acted`/`_attack_bonus`/`_temp_damage_reduce`/`_bathing`/`_bath_damage_reduce`/`_lay_damage_reduce` 等并调 host 薄委托 `is_alive`/`has_status`/`clear_status`，不写 `host: Combatant` 不反向引用）：`heal`/`_add_shield`/`_shield_value`/`shield_gained`/`_absorb_with_shield`/`_mark_stretch_ready`/`consume_stretch_bonus`/`_add_attack_bonus`/`_attack_bonus_value`/`consume_attack_bonus`/`_damage_reduce`/`set_temp_damage_reduce`/`_mark_acted`/`_tick_towel_cover`/`_mark_just_yawned`/`_has_just_yawned`/`_set_last_attacker`/`last_attacker_cell` 18 个 + `reset_battle_state` + 创可贴三件套（`enable_bandage_first_skill`/`has_bandage_first_skill`/`consume_bandage_first_skill`）原样搬迁（函数体逐字节一致，动态 host 取值显式 `int(host.x)` 等价）；`sim/combatant.gd` 留 21 个同名薄委托，**464 → 357 行**（≤360）；setup() 的每场状态初值拆 `CombatantStates.reset_battle_state`/`reset_immunities`、状态谓词 `is_untargetable`/`can_act`/`has_fool_immunity` 与 `_mark_squeezed` 委托 `CombatantStates`（`sim/combatant_states.gd` 196 → 291 行）；**坑：Godot 4.7 的 GDScript 资源自带内建 `reset_state()`（0 参），`CombatantStates.reset_state(self)` 会被静默解析到内建报 Expected 0 argument(s) → 改名 `reset_battle_state`**；新 `tests/unit/test_combatant_resources.gd` 9 条；`test_combatant_states` 行数断言同步 ≤360，其余原断言不改 | 1801/1801（+9，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（497 文件）· golden 6/6 零像素差异（未改 golden）· `[stage_schema] ok` · python tools 21 过 · 提交无 `.import/.uid/.translation` · `tests/fixtures/balance/*.csv` 未改 | 行为零变化（纯搬迁）；`sim/combatant.gd` 357 行；队列空，补 order 131 `stage-schema-checks-extract` |
| 2026-12-27 | game-save-parts-extract | `8567969` (+本 docs) | 技术债：`platform/game_save.gd`（401 行）设置块与规范化 helper 拆分——新增 `platform/game_save_settings.gd`（`GameSaveSettings`，103 行，全 static、host 为 GameSave 实例动态读 `host.store`/`host.load_settings` 等、不反向引用 `GameSave`）：`load_settings`/`save_settings`/`sfx_muted`/`set_sfx_muted`/`haptics_enabled`/`set_haptics`/`bgm_enabled`/`set_bgm_enabled`/`bgm_volume`/`set_bgm_volume`/`locale`/`set_locale` 12 个原样搬迁；`SLOT_SETTINGS`/`DEFAULT_SETTINGS`/`DEFAULT_BGM_VOLUME`/`DEFAULT_LOCALE` 真值迁 helper，宿主留 const 别名（`test_bgm` 读 `GameSave.DEFAULT_BGM_VOLUME` 原断言不改）；新增 `platform/game_save_normalize.gd`（`GameSaveNormalize`，52 行，全 static 纯函数，不碰存档槽/节点）：`as_id_list`/`as_bool`/`as_locale`/`as_volume`/`as_int` 原样搬迁，宿主留 5 个同名 `_as_*` static 薄委托；`platform/game_save.gd` 留 12 个同名薄委托 + meta/run/stall/daily/finish_run 等其余方法，**401 → 340 行**（≤340，`test_game_save_parts.gd` 行数锁）；新 `tests/unit/test_game_save_parts.gd` 5 条（常量别名同源、规范化边界基线、宿主 `_as_*` 薄委托同源、设置读写经 MemorySaveStore 与宿主委托同源、源码契约 ≤340/全 static/不反向引用） | 1812/1812（+5，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（502 文件）· golden 6/6 零像素差异 · `[stage_schema] ok` · python tools 21 过 · 提交无 `.import/.uid/.translation` · `tests/fixtures/balance/*.csv` 未改 | 行为零变化（纯搬迁）；`platform/game_save.gd` 340 行；队列空，补 order 133 `title-screen-parts-halves-extract` |
