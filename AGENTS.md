# 趴趴战线 · 人与 AI 共用契约

引入或修改功能前先读本文件。先想清落在哪一层、文件放哪，不要只在局部打补丁。

分层与目录细则见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)。项目概览见 [README.md](README.md)。设计方案见 `docs/design/`。权威玩法以数据与设计文档为准，不要发明规则。

## 新功能检查清单

加功能或修 bug 之前必须先回答；答不上就不要动手。

1. **这是规则、表现还是平台？** 规则只进 `sim/`，表现只进 `view/`，存档与 iOS 壳只进 `platform/`。禁止 `view` 写规则，禁止 `sim` 依赖 Godot 节点树，禁止把渲染、音频、平台 UI 塞进模拟层。
2. **数据能否进 `data/`，而不是写进代码？** 棋子、技能、习性、饰品、事件、关卡、文案、平衡系数放数据文件，系统按表解释。
3. **改哪个目录、哪个公开接口？** 沿用现有目录与接口，不要另开一套入口，不要私下改接口语义。
4. **会不会把逻辑塞进已经很大的脚本？** 不要继续往 `view/run_demo.gd`（自限 1000 行）里堆；`sim/run_loop.gd` 已到 gdlint 1200 行上限，改动前先拆。新 UI / 新规则拆独立脚本。
5. **要不要先写失败测试？** 涉及规则或可测行为：先写失败测试，再最小实现。纯表现微调也要跑现有测试与 lint。
6. **有没有碰到已锁定契约？** 碰到就按契约做，不要自行改范围或换引擎。
7. **不准为单只棋子在规则层打补丁。** 技能与习性用通用 `trigger` / `effects` 解释，不为单个角色在 `sim/` 加分支。
8. **探针跑完删掉**；不提交 `*.import` / `*.uid` 噪声与本地构建产物。

## 分层

| 层 | 目录 | 允许 | 禁止 |
| --- | --- | --- | --- |
| 模拟 | `sim/` | 确定性规则，可单测 | 渲染、音频、平台 UI、依赖节点树 |
| 表现 | `view/` | 播放模拟状态；动画只用 `tick` / `hit` / `cancel` 钩子 | 决定胜负、伤害、商店规则 |
| 平台 | `platform/` | 存档（SaveStore / GameSave / MemorySaveStore）、iOS 壳与触觉 | 把玩法写进壳里 |
| 数据 | `data/` | 棋子 / 技能 / 习性 / 饰品 / 事件 / 关卡 / 平衡 / UI / VFX / 文案 | 把内容写死在系统代码里 |

## 官方入口

- 官方启动外壳：`view/app_shell.tscn`（`project.godot` 的 `main_scene`）。标题 → 设置 / 图鉴（`collection`，`CollectionScreen` 四标签：24 棋子 / 12 饰品 / 9 羁绊 / 5 手记）/ 今日挑战（`BtnDailyChallenge`，当日 seed 直接开局）/ 继续上一局 / 开始冒险 → 带队人 → 选关（`StageSelectScreen`，新路由 `stage_select`）→ `view/run_demo.tscn` 四屏（商店 → 上阵 → 战场 → 结算）。一趟玩法以 `run_demo` 为准；新壳层 UI 拆独立脚本，不要继续往 `run_demo.gd` 堆。
- 旧 `view/main.gd` / `view/main.tscn` 已删除，不要再造第二个入口或副本。

## 已锁定，不要自行改

- 引擎：**Godot 4**（4.7+，当前 4.7.2）。换引擎需用户拍板。
- 棋盘：五格前 2 后 3，敌上玩下；`preferred_row` 的 `mid` 是职能，不是第三排；出手顺序前左 → 前右 → 后左 → 后中 → 后右。
- 流程：商店同屏布阵（空场主按钮「一键上阵」→ 有棋后变「开始本回合」直接开战；旧 LINEUP 中间页已取消）；商店事件须先接受或跳过才能开战；开战至少 1 只；回商店保留阵型；先点再点手势；一局 **5 心、6 胜通关**（`stage_1` 覆盖 `starting_hearts: 5`，`rounds.length` = 6；2 合 1 升星 `economy.json: merge_copies = 2`，卖价低于重攒成本）。**三关**：`stage_1` 午睡公园·第一站（5 事件）/ `stage_2` 夕照河堤·第二站（4 事件、敌阵/权重更硬，order 2，通关 `stage_1` 解锁下一关写入 meta `unlocked_stages`）/ `stage_1_hard` 午睡公园·加练场（可选困难关：`order: 3`、`hard: true`、`unlock_after: "stage_1"`、6 回合 / 5 心 / 3 事件、敌阵星数 5→7→8→8→8→9 与权重 92/7/1 → 58/30/12 更硬；不在线性链上，通关 `stage_1` 时 `StageService.stages_unlocked_by` 与 `stage_2` 一起解锁；`hard`/`unlock_after` 由 `sim/stage_schema.gd` 校验；选关页摘要「困难 · 6 回合 · 5 心 · 事件 3 条」）。断点快照带 `stage_id`。旧快照无 `stage_id` 回落 `stage_1`。
- **美术**：扁平矢量、**无描边**、纯平色；棋子 512 合成 + 部件拆件（`art/units_flat/`，说明 `art/units_flat/README.md`）；UI 皮肤 `docs/design/flat-ui-spec.md` + `data/ui/theme.json`。棋子精灵不透明（不许染色/压暗），**卡片/格位/光环/图标不许描边**。旧像素 64×64（`art/units/`）只作兜底，不属于当前美术契约。
- **商店池 24 只**（`data/roster/pool_24.json`，`RunLoop.lean_unit_ids()` 读表）：旧 6（呼噜棉棉、负鼠翻车、仓鼠腮帮、柯基摇摇、水獭毛巾、麻雀合唱）+ 处世哲学 B1/B2/B3 各 6 只 = 24 只（12 common / 8 uncommon / 4 rare）；价格按 `rarity_price` 1/2/3 金，稀有度权重逐回合在 `data/stages/runs/stage_1.json`（6 档：R1 88/10/2 → R6 54/31/15）。`data/roster/reserve.json` 是不进池的备用名单（18 只旧无图数据 + 6 只未选 B3 名字）。
- **技能星阶**：`data/skills/*.json` 的 `by_star`（2★ 只做表现升级；3★ 用 `by_star["3"].effects` 字段覆盖，池内 24 只均已实装；「（3★ 升级待实装）」前缀仅作新增角色兜底，补上 `by_star["3"]` 自动摘掉）；`UnitCatalog.get_skill_for_star(skill_id, star)` 是唯一入口。
- **羁绊/习性 9 条**（`data/habits/`）：按**不重复 `unit_id`** 计数；每只 1 旧习性，新 6 只再加 1 哲学羁绊；显示文案读 data，不写死在 view。
- **饰品** 12 件（含 `park_bench` 公园长椅 / `morning_fan` 晨练扇），每只最多 1 件（`MAX_ITEMS_PER_UNIT = 1`）。事件 5 条全开（box_delivery / nap_bell / catnip_tea / shower / treat_sale；`stage_1.json` events.enabled 由 StageTables 收窄抽取池）。
- **每日挑战（`core/daily_challenge.gd` + `data/daily/daily.json`）**：`DailyChallenge.seed_for_date("YYYY-MM-DD")` = `RngStreams.derive_seed(20261221, "daily/" + date)`（同日期同 seed，主线仍 `start_run(1)`）；本地日期按系统时区（`today_date_key()`，`date_key_for_unix` 可测跨日边界）；当日最佳写 `meta.daily_best{date: {cleared, rounds, stars, leader, score}}`（`GameSave.daily_best/record_daily_result`，只升不降、最多留 30 天）；**每日挑战不写/不清主线 `run` 槽、不记 `runs_*`、不解锁关卡**，回标题/再来一局也不清主线断点；标题「今日挑战」先选带队人再直接按日期 seed 开固定关卡（`stage_1`），不走选关页；抽帧脚本 `scripts/capture_daily_title.gd`；详见 `data/daily/README.md`。
- **带队人局内阶段**（`data/leaders/*.json` 的 `stages[]`，`at_round` 1/3/5，`sim/leader_runtime.gd`）：每阶段是完整效果快照，后阶段覆盖前阶段；`battle_start_shield` 支持 `scope`（缺省 `all` / `back_all` / `back_support`）+ `skills` 白名单 + `extra_slots`（统一走 `LeaderRuntime._matching_units`，不写 `if unit_id`）。`park_ranger` 阶段 2/3 已从空转的 `back_support_ready`（`_charged` 只被 `act_interval>1` 的技能消费，24 池没有）改为 `battle_start_shield`（阶段 2 `scope=back_support` +1 护盾、阶段 3 `scope=back_all` +1 护盾）；阶段 1 仍是 `back_support_ready`（零行为变化，未改）。
- **局中叙事节拍（`data/story/beats.json` + `view/story_beats.gd` + `view/story_beat_toast.gd`）**：回合开始（`round_open` 1/3/final，末段 `round_index >= wins_to_clear` 用 final）/ 赛点（`match_point`，差一胜通关）/ 连败（`losing_streak` 2/3 档，赢一场清零）/ 3★ 达成（`star3:<unit_id>`，`{name}` 替换显示名）我方视角短句（<=32 字）；短条压在羁绊条下沿与棋盘上沿之间、2.8s 自动淡出、可点掉、不挡操作、不进战斗日志；每个 key 每局只出一次，`RunSaveBridge` 把 `story_beats{seen,loss_streak}` 并入 run 断点快照、恢复 `suppress_for_resume` 不重播（老快照亦然）；不改 `RunLoop` 规则；抽帧 `scripts/capture_story_beats.gd`；`visual_capture.gd` 拍稳态前清掉临时短条（golden 6/6 不变）。
- **局外解锁（`data/meta/unlocks.json` + `core/unlock_table.gd` + `GameSave.meta.unlocks`）**：按 meta 累计计数（`runs_cleared` / `runs_lost` / `runs_started` / `daily_cleared`）解锁图鉴「手记」彩蛋（5 条，纯内容 / 不给金币掉落属性，3 位带队人与 24 只棋子始终默认可用）；真值来源 = 计数派生（`UnlockTable.is_satisfied`，老存档缺 `unlocks` 字段也认），`meta.unlocks` 只记已登记（已提示）id；`GameSave.finish_run()` 返回本次新解锁、`sync_unlocks()` 给每日挑战补登记；`RunSaveBridge` → `run_demo.queue_unlock_toasts()` 复用 `StoryBeatToast` 短条「新解锁 手记 · <标题>」；图鉴第四标签「手记 N/M」（锁定卡不透明纸底「未解锁 · 还差 N 次…」/ 解锁卡立绘+正文）；抽帧 `scripts/capture_unlock_meta.gd`；详见 `data/meta/README.md`。
- **架构底座**：`core/`（GameAssets / RngStreams / GameScheduler / GameEvents / StageService / DailyChallenge / I18n，不依赖 view/sim）；货架抽卡归 `sim/shop_roller.gd`（1110 行 run_loop）；随机机制扩展点 `sim/roll_modifier.gd` + `data/roll_modifiers/`（默认空 modifiers 零影响），设计见 `docs/design/architecture-foundations.md` 与 `docs/design/random-strategy-hooks.md`；`GameScheduler` 已有生产客户：`view/run_demo_battle_playback.gd` 的施法前摇（`tag="cast"`，可暂停/倍速/测试步进），新延迟照它接，别再手写 `elapsed_ms`。
- **合入 `main` 须用户本人明确同意。** 禁止直推 `main`。

## 开发流程

- 从 `main` 开 `feat/` / `fix/` / `test/` / `art/` / `docs/` 分支 → PR，禁止直推 `main`。
- 先写失败测试再实现；测试与 lint 都通过才算完。
- **国际化（`data/i18n/index.json` + `data/i18n/zh_CN.json` + `core/i18n.gd`）**：界面文案走 `I18n.t("key", {"name": ...})`（点分 key、`{name}` 占位符、缺 key 回退默认 `zh_CN` 再原样返回 key 并记 `missing_keys()`），表经 `GameAssets.json` 读、不依赖 view/sim；盘上界面文案表 `zh_CN.json` + `en_US.json` 各 329 key（`index.json.locales = ["zh_CN", "en_US"]`，默认仍 `zh_CN`）、默认中文输出逐字不变（golden 6/6）、en_US 值/占位符与 zh_CN 对齐（无中文残留）；已试点标题页/标题动态文案/带队人页/结算叙事（`settle.*`）/整趟结束「回标题」/设置页/商店货架与事件条（`ShopSheet.cta_auto()/cta_start()/shelf_tip()` 静态函数 + `RunDemoCopy`）/图鉴 `CollectionScreen.tab_label()`/引导跳过按钮/选关页（`stage.*`）/顶栏环形菜单与离开确认（`top_menu.*`/`battle_exit.*`）/HUD/技能说明面板静态标签（`skill_info.*`）/结算标题/战斗控制按钮（`battle.*`）；`set_locale/install_table` 运行时切换（语言偏好已持久化：`platform/locale_prefs.gd` 的 `LocalePrefs` 统一「校验有表→切 `I18n`→写 `GameSave` settings.locale→语言变化时发 `GameEvents` `locale_changed`」，`view/app_shell.gd` 启动 `apply_saved()` 应用、坏/缺表/老存档无字段回退默认 `zh_CN`；设置页「语言」行 >1 语言才显示、现在默认出现，中英互切）；战斗日志模板与状态/原因/习性名（`battle.feed.*`/`battle.status|reason|habit.*`）、卡片气泡（`battle.bubble.*`/`battle.skip_bubble.*`）、操作流水（`battle.oplog.*`）、结算称号与理由（`award.title|line.*`，`sim/battle_awards.gd` 只依赖 core `I18n`）、`FeedbackScheduler.status_label()` 同源状态表、`sim/run_loop.gd` 结算标题/动作（`settle.title.*`/`settle.action.*`，`BANDAGE_COPY_KEY` 创可贴提示，`view/run_demo_phase.gd:settle_action_icon(phase)` 按相位取结算按钮图标不猜文案）也已 key 化；**数据内容文本（棋子/技能/事件/故事等）已有覆写底座**：`I18n.content_text(kind, id, field, fallback, args = {})` 查 `data/i18n/<locale>/content.json`（`{schema_version, locale, content: {<kind>: {<id>: {<field>: "…"}}}}`，field 单层扁平；缺译/空串/非字符串/表坏原样返回 fallback、不记 `missing_keys()`），`has_content/install_content/content_path` 配套，已接线（八期 `i18n-content-wire`：`view/skill_info_copy.gd` / `collection_screen.gd` / `story_copy.gd` / `run_demo_copy.gd` / `run_names.gd` / `bench_row_view.gd` / `unit_card.gd` / `app_shell.gd` 的显示口走 `content_text(kind, id, field, 原数据文本)`：units.name / skills.name|trigger|body|star2|star3（`{atk}` 数值由调用方传）/ items.name|summary|benefit|cost / habits.name|blurb|tier<count>_name|desc / events.name|summary|flavor_accept|flavor_skip / story.<unit_id>.roster_line / meta.<entry_id>.title|body / daily.<id>.title；`RunNames.for_battle` 缓存按 `I18n.locale()` 失效；星级行/习性档位外框/「代价：」等模板走 `collection.skill_named|skill_plain` / `skill_info.habit_tier2` / `collection.cost`；zh_CN 逐字回退原文；九期 `i18n-content-wire-story`：叙事 `story.*`（`ending_<outcome>_<leader_id>.main|sub` / `lesson_<outcome>.text` / `habit_card_<habit_id>.title|line` / `bond_bonus_<habit_id>.text` / `intro_<leader_id>.line_<i>` / `beat_round_open_<key>|beat_match_point|beat_losing_streak_<losses>|beat_star3.speaker|line`）、带队人阶段 `leaders.<leader_id>.stage<N>_name|text`（行模板 `leader.stage_line*`）、引导步骤 `tutorial.<step_id>|battle.<stage_key>.kicker|text|hint`、枚举标签 `enum.rarity|row|trigger.*` 走 `I18n.t`（`SkillInfoCopy.trigger_label` 替代 `TRIGGER_LABEL`，zh 逐字不变）；缺译扫描 `core/i18n_coverage.gd`（`I18nCoverage.expected_fields/missing_for_current/summary_for_current`，406 条期望字段）+ `scripts/i18n_content_scan.gd` CLI（`--locale=en_US [--json] [--strict]`）；十期 `i18n-content-wire-combos`：组合名 `combos.<id>.name`（`RunNames.for_battle` → 战斗日志组合行）、`leaders.<leader_id>.name|passive`（`LeaderScreen` / `app_shell` 开场白 speaker）、`leaders.<leader_id>.stage<N>_name|text` 阶段横幅（`LeaderRuntime.stage_notice` 带 `leader_id`，`run_demo_phase` 读 `content_text`）、`stages.<stage_id>.name`（`StageSelectScreen` 卡名/锁定提示）与 `units.<id>.name` 起始棋子名；`I18nCoverage` 补 combos/leaders.name|passive/stages）；十一期 `i18n-language-switch-ui`：设置页「语言」行仅 `I18n.available_locales().size() > 1` 时显示（`view/settings_screen.gd`：`LanguageRow`/`BtnLocale_<id>`，选项名 `I18n.locale_name`（盘上表 `name`/注入表 `locale.name`/回退 id），选中 `LocalePrefs.set_locale`），`view/app_shell.gd` 与 `view/collection.gd` 订阅 `GameEvents` `locale_changed` 重建静态页（标题/设置/带队人/选关，保持当前可见页）与图鉴（保持当前标签），局内 `run_demo` 不重建（回标题即新语言）；十二期 `i18n-en-us-ui`：`data/i18n/en_US.json` 297 key 全量英文 + `index.json` 注册 en_US（语言行真实可用、`I18n.override_available_locales_for_tests` 供单语言测试），十三期 `i18n-content-en-us-1`：新增 `data/i18n/en_US/content.json` 切片 1（units 24 `name` + items 12×4 + habits 9×6 = 126 字段，其余 kind 留空回退中文原文不记 missing；`I18nCoverage` 403 = covered 126 / missing 277）、十四期 `i18n-content-en-us-2`：切片 2 追加 skills（池内 24 技能 × `name|trigger|body|star2|star3` = 120 字段，`{atk}` 占位符保留、术语对齐 `enum.trigger.*`/`battle.status.*`；`I18nCoverage` 403 = covered 246 / missing 157，余 story 80/leaders 24/events 20/tutorial 11/meta 10/combos 8/stages 3/daily 1 仍回退中文）、十五期 `i18n-content-en-us-3`：切片 3 追加 story 全量 80 字段（55 个 id：roster_line 24 + endings 12 + lesson 2 + bond_bonus 4 + habit_card 18 + intro 6 + beats 14，`beat_star3.line` 的 `{name}` 保留；`I18nCoverage` 406 = covered 326 / missing 77）、十六期 `i18n-content-en-us-4`：切片 4 收尾余 77 字段（leaders 24 / events 20 / tutorial 11 / meta 10 / combos 8 / stages 3 / daily 1；`tutorial/explain.text` 保留 `{rounds}`；`I18nCoverage` 406 = covered 406 / missing 0，CLI `--strict` 退出码 0，英文数据内容全量完成）；设计与风险见 `docs/design/i18n.md`、表说明 `data/i18n/README.md`；十七期 `i18n-en-us-layout`：英文界面真渲染抽帧 `scripts/capture_i18n_en_us.gd`（12 屏 + `_scan_overflow` 溢出扫描，`--out=DIR [--locale=en_US]`，不能 `--headless`）+ 货架卡长英文名省略号修复（`view/unit_card.gd` 名字标签 `clip_text+OVERRUN_TRIM_ELLIPSIS+tooltip`，zh_CN golden 零差异）+ `tests/unit/test_i18n_en_us_layout.gd` 5 条（节拍短条/设置·带队人·选关按钮与关卡卡/商店事件条·24 棋 12 饰品名·技能横幅/备战名字签/StoryOverlay 长句）；残留硬编码中文列队列 `i18n-residual-view-copy`；十八期 `i18n-residual-view-copy`：英文界面残留硬编码中文收口（`synergy.*`/`shop.price|sold`/`battle.hp_bar.*`/`story_overlay.*`/`unlock.progress.*`/`battle.event_notice` 共 32 key，界面表 329 key；`RunBattleAwards` 称号棋名走 `units.name` 覆写；事件 `battle_notice` 进 `content.json` + `I18nCoverage` 403 → 406（events 20 → 23）；`UnlockTable.progress_text` 按 metric key；`tests/unit/test_i18n_residual_view_copy.gd` 8 条，全量 1126）。
- 测试：`./scripts/run_tests.sh`（GUT headless，当前 1126 条）。迭代时可用 `-gselect=test_x`（脚本名，不是路径）只跑相关脚本；合并前/合后跑全量，CI 也会跑。
- Lint：`./scripts/lint.sh`（`gdformat --check` + `gdlint`）；视觉回归 `./scripts/visual_check.sh --check`；数值 `scripts/balance_probe.gd`。
- 动画时序以已验收的动画表为契约；模拟层只提供钩子，表现层绑定，不为单只角色改规则来迁就坏表。
- 文案必须与实现一致：不做假回血/假反馈；显示效果原文，不做「强/弱」主观评分。

## 文案与字体

正式中文走项目 Theme 已打包的字体（Noto Sans SC 等），不要依赖系统字体回退，不要用容易缺字形的特殊标点凑合。字体与 Theme 的落地位置是 `fonts/` 与 `view/ui_theme.tres`。
