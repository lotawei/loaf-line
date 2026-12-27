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
- 测试脚本解析失败不会让 GUT 退出非 0：必须核对 `Tests` 总数 ≥ 基线（当前 1863）+ 本次新增，并 `grep "Failed to load script\|Ignoring script"`。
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
| 142 | `battle-fx-transients-extract` | 技术债：view/battle_fx.gd（400 行）一次性特效/血条反馈时钟块拆到 view/battle_fx_transients.gd | 拆 view/battle_fx.gd（400 行）：新增 view/battle_fx_transients.gd（BattleFxTransients，全 static、host 为 BattleFx 实例动态读写 slot_anims/rigs/motions/squash_left/flash_left/flash_kind/spark_left/hit_flash_left/hp_states/decal_ids/pose_tag 并调 host.play，不反向引用 BattleFx 避免 class_name 循环）：一次性特效与血条反馈时钟 11 函数原样搬迁——flush_transients/advance/_tick_squash/_tick_flash/_tick_spark/_tick_hit_flash/_tick_hp/push_flash/push_spark/push_hit_flash/push_squash/push_decal/decal_id_of/push_pose（函数体逐字节一致；FRAME_SEC 真值迁 helper、宿主留 const 别名；hit_feedback_owner 命中通道单负责人门控与事件字段逐字不变）；view/battle_fx.gd 保留 clear/clear_all_cards/reset_card/bind_battle/play/play_skill/cancel/texture_for/apply_sprite_fx/decal_label/pose_label/reset_sprite + BattleFxCard 6 薄委托 + 同名 static 薄委托（含私有 _tick_* 直调路径），400 → ≤260 行（helper ≤240）；推进/收尾/推入行为与拆分前逐字节一致（用探针在拆前录多组 delta/speed 的 advance 返回值 + 各字典快照 sha256 基线锁 test）；新 tests/unit/test_battle_fx_transients.gd ≥5 条（薄委托逐条源码 + 行数锁 ≤260/≤240 + 全 static + helper 不反向引用 + 常量别名同源；advance 推进 slot_anims/rigs 与四时钟 changed 返回值基线；push_flash/push_spark/push_hit_flash 最大值合并与 hit_feedback_owner 门控；push_squash 取 FRAME_SEC 帧数 + push_decal 空串忽略 + push_pose faint 触发 host.play 与 pose_tag 基线；flush_transients 只清一次性字典保留动画状态机 + clear 清空全部）；test_battle_fx_card.gd/test_decal_art.gd/test_unit_rig.gd/test_unit_motion.gd 原断言不改；全量 ≥1863+5 无加载失败脚本、lint ok、golden 6/6 零像素差异、validate ok、python tools 21 过；AGENTS.md 与 docs/ARCHITECTURE.md 同步；不改 data/ 语义 | queued |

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
| 2026-12-27 | skill-info-panel-paint-extract | `7e7992c` (+本 docs) | 技术债：`view/skill_info_panel_view.gd`（398 行）paint 绘制 / 富文本块拆到 `view/skill_info_paint.gd`——新增 `SkillInfoPaint`（280 行，全 static、host 为 SkillInfoPanel 实例动态读写 `_body`/`_portrait`/`_title`/`_mode`，不反向引用 `SkillInfoPanelView`/`SkillInfoPanel`）：`paint(host, model, portrait)` 整段（tags chip + atk·hp·stat_ladder + 技能标题·触发·1★ 富文本 + 2★/3★ 块（待实装 `chip_paper` 淡色 / `chip_pink`）/ 习性行 + `HabitProgress_<id>` 进度行 + 饰品行/散件 summary + 代价行）与 `habit_progress_label`（已激活/差1/灰三态 + `habit_id` meta）/ `add_cost_label`（`CostLine` 玫瑰色）/ `rich_skill_body`（中文关键词着色 + 「当前伤害 」预处理不闭合的既有行为逐字保留）/ `color_current_damage` / `add_chip`（空串跳过 + 低 alpha 回落纸底）原样搬迁（函数体逐字节一致，同文件 static 直调无需包装）；`view/skill_info_panel_view.gd` 保留 `hint_for`/`build`/`frame_style` 与 6 个同名 static 薄委托（`paint`/`habit_progress_label`/`add_cost_label`/`rich_skill_body`/`color_current_damage`/`add_chip`）+ 常量 `COL_*`/`MASK_COLOR`，**398 → 147 行**（≤150）；`data/i18n/residual_whitelist.json` 中文关键词着色条目改指 `view/skill_info_paint.gd`（不新增 key）；新 `tests/unit/test_skill_info_paint.gd` 5 条（6 薄委托逐条源码 + 源码契约行数锁 ≤150/≤280 + 全 static + 非注释行不反向引用 + `hint_for`/`build`/`frame_style` 仍留宿主；paint unit 模型 chips/stats/1★/2★/3★/习性 `HabitProgress_fluffy` 节点与文案基线 + 重绘清旧块/无星不 ★/只读侧标签不出价格 chip；item 行 + `CostLine` 基线、散件 summary + 代价行、空代价不建 `CostLine`、空 model 只留空 tags；`rich_skill_body` 逐字输出基线（含不闭合 tag 既有行为）+ `color_current_damage` 逐例 + 各关键词段；`habit_progress_label` 三态 + 非法入参 null + `add_chip` 空串/低 alpha 回落/高 alpha/字号墨色 + 空代价不追加）；`test_skill_info_panel_view.gd` 6 条原断言不改；`test_i18n_residual_scan`/`test_i18n_residual_view_copy` 原断言不改；AGENTS.md 与 docs/ARCHITECTURE.md 同步；不改 sim/data | 1851/1851（1846+5，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（519 文件）· golden 6/6 零像素差异（未改 golden，技能面板不在 golden）· `[stage_schema] ok` · python tools 21 过 · 提交无 `.import/.uid/.translation` · `tests/fixtures/balance/*.csv` 未改 | 行为/画面零变化（纯搬迁）；已推 origin `7e7992c`；队列补 `i18n-coverage-collect-extract`（order 140）为下一项；main 工作树只剩 Cursor 3 个空白噪声文件（未触碰）；worktree / 分支 / 锁已清 |
| 2026-12-27 | star-aura-spec-extract | `ee08143` (+本 docs) | 技术债：`view/star_aura_table.gd`（417 行）结构校验/归一化/层表 19 函数拆到 `view/star_aura_spec.gd`（`StarAuraSpec`，356 行，全 static、入参只有字典/数值、不反向引用 `StarAuraTable`/`StarAura`、不碰节点）：`is_valid_table`/`is_valid_tier`/`_layers_ok`/`_pulse_ok`/`spec_in`/`_dict_of`/`soft_layers_of`/`ground_layers_of`/`ground_alpha_at`/`ground_peak_alpha`/`soft_alpha_at`/`soft_peak_alpha`/`_normalize_glow`/`_normalize_motes`/`_normalize_ground`/`_normalize_base_glow`/`_normalize_halo`/`_normalize_sparkles`/`_color_of` 原样搬迁（函数体逐字节一致，仅 `soft_alpha_at`/`ground_alpha_at` 内 `soft_level`/`pool_level` 改直调 `StarAuraTextures.*` 等价；14 个上限常量 `MAX_ALPHA`/`MIN_PULSE_SEC`/`MAX_PULSE_SEC`/`MAX_PARTICLES`/`MAX_RADIUS`/`MAX_SOFT_LAYERS`/`MAX_HALO_LOBES`/`MAX_SPARKLES`/`MAX_SPARKLE_PX`/`HALO_ROTATE_MIN`/`HALO_ROTATE_MAX`/`PEAK_STEP`/`MAX_GROUND_LAYERS`/`MAX_GROUND_OUTER_ALPHA` 真值迁 helper、宿主留 const 别名；`SOFT_STOPS`/`SOFT_LEVELS`/`POOL_STOPS`/`POOL_LEVELS` 仍指 `StarAuraTextures`）；`view/star_aura_table.gd` 留 `table`/`clear_cache`/`spec_for`（→ `StarAuraSpec.spec_in(table(), star)`）、纹理与剖面薄委托（`soft_texture`/`pool_texture`/`ring_texture`/`dot_texture`/`_radial`/`soft_level`/`pool_level`）+ 19 个同名 static 薄委托，**417 → 165 行**（≤200）；`spec_in` 真表 2★/3★、越界 0/9★、wild 越界样本、坏 tiers/空表归一化输出与 `soft_alpha_at`/`soft_peak_alpha`/`ground_alpha_at`/`ground_peak_alpha` 逐点采样 sha256（`a46662bb…`/`6da193a3…`/`21b8ed2a…`/`bdb039f9…`）拆分前后逐字节一致；新 `tests/unit/test_star_aura_spec.gd` 6 条（薄委托逐条源码 + 行数锁 ≤200/≤360 + 全 static + helper 不反向引用不读表不碰节点；14 常量别名同源与真值基线；is_valid_table/is_valid_tier 正反 24 样本；spec_in sha256 基线 + 坏/空档回落 {}；层表截断与最外层 alpha ≤0.04 + 逐点采样 sha256；19 薄委托同值） | 1863/1863（1857+6，无加载失败脚本，worktree 与合并后 main 各跑一次）· lint ok（523 文件）· golden 6/6 零像素差异 · `[stage_schema] ok` · python tools 21 过 · 提交无 `.import/.uid/.translation` · balance fixtures 未改 | 行为/画面零变化（纯搬迁）；已推 origin `ee08143`；`test_star_aura_table.gd`/`test_star_aura_textures.gd` 仅行数锁（>300→≤200/≤360）与「MAX_ALPHA 真值归属」断言改指 StarAuraSpec，其余原断言不改；`data/i18n/residual_whitelist.json` 的 `star_aura_table.gd` 条目保留（`table()` 的 `push_warning` 没搬）；队列补 `battle-fx-transients-extract`（order 142）为下一项 |
