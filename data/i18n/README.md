# 国际化文案表（`data/i18n/`）

界面文案按 key 外置在这里；代码只写 `I18n.t("key")`，不把中文写死在 `view/*.gd`。当前有简体中文 `zh_CN.json`（默认/回退语言）与英文 `en_US.json` 两份界面文案表（各 380 key），其它语言按同结构再补。

## 文件

| 文件 | 作用 |
| --- | --- |
| `index.json` | `default`（默认/回退语言，`zh_CN`）+ `locales`（可切换语言列表，对应 `<locale>.json`）。加新语言 = 加一份 `<locale>.json` + 这里加一项。 |
| `zh_CN.json` | 简体中文文案表：`schema_version: 1` / `locale` / `name` / `strings: {key: 文案}`。 |
| `en_US.json` | 英文界面文案表（380 key 全量）：结构同 `zh_CN.json`，`name: "English"`；key 集合与占位符集合须与 `zh_CN.json` 一致（`tests/unit/test_i18n_en_us.gd` 守着）。 |
| `residual_whitelist.json` | 视图层硬编码中文扫描（`core/i18n_residual_scan.gd`）的白名单：文件级 `{kind, reason}`；诊断日志/调试页/元信息/数据默认文案 fallback/字体测试清单/zh 着色关键词才可进，真会显示给玩家的静态中文必须进双表（`tests/unit/test_i18n_residual_scan.gd` 守着理由、文件存在且仍命中）。 |
| `<locale>/content.json` | 某语言的**数据内容文本**覆写表（可选）：`schema_version: 1` / `locale` / `content: {<kind>: {<id>: {<field>: "文本"}}}`；`zh_CN` 原文在 `data/*.json` 不建此表；现有 `en_US/content.json` 为 12 个 kind 全量（units 24 `name` + items 12×4 + habits 9×6 + skills 24×5 + story 80 + leaders 24 + events 23（含 3 条 `battle_notice`）+ tutorial 11 + meta 10 + combos 8 + stages 3 + daily 1 = 406 字段；`I18nCoverage` covered 406 / missing 0），未知字段仍按约定回退中文原文。 |

## 数据内容文本覆写（`<locale>/content.json`，2026-12-21 底座）

棋子名/技能文案/饰品/事件/故事等**数据内容**不并进 `zh_CN.json` 的 `strings`，而是单独一份覆写表，按数据条目嵌套，查表走 `core/i18n.gd` 的 `I18n.content_text`：

```json
{
  "schema_version": 1,
  "locale": "en_US",
  "content": {
    "units":  { "capybara_soothe": { "name": "Capybara Soothe", "blurb": "…" } },
    "skills": { "soothe_rain": { "name": "Soothe Rain", "desc": "Grants {amount} shield to {target}." } },
    "items":  { "<item_id>": { "name": "…", "benefit": "…", "cost": "…" } },
    "habits": { "<habit_id>": { "name": "…", "desc": "…", "tier2_name": "…", "tier2_desc": "…" } },
    "events": { "<event_id>": { "title": "…", "desc": "…" } },
    "story":  { "<id>": { "<field>": "…" } }
  }
}
```

- `kind` = 数据类目（`data/<kind>/` 目录名）；`id` = 条目 id；`field` = 单层文本字段名（不解析点路径，嵌套字段拍平成 `tier2_name` 这类键）。
- `I18n.content_text(kind, id, field, fallback, args = {})`：当前语言有**非空字符串**覆写 → 用覆写（`{name}` 占位符替换，规则同界面文案）；缺表 / 缺条目 / 缺字段 / 空串 / 非字符串 / 表坏 → **原样返回 `fallback`**（调用方给的原数据文本），**不记 `missing_keys()`、不 warn、不吞字**。
- `I18n.has_content(kind, id, field)` 判断当前语言有没有该字段覆写（发布前缺译扫描用）；`I18n.install_content(locale, dict)` 运行时注入（测试/热更语言包，优先于盘上文件）；`I18n.content_path(locale)` = `res://data/i18n/<locale>/content.json`，读盘走 `GameAssets.exists` + `GameAssets.json` 并按语言缓存（`I18n.reset()` 清）。
- **只翻文本不翻数字**：`{amount}` / `{target}` 等由 sim/调用方传入，模板里别写死数字。

### 接线字段约定（八期 `i18n-content-wire`，2026-12-22）

| kind | id | field | 显示口 |
| --- | --- | --- | --- |
| `units` | `unit_id` | `name` | 图鉴棋子名、技能说明面板、货架卡名、`RunNames.unit` / `for_battle` |
| `skills` | `skill_id` | `name` / `trigger` / `body` / `star2` / `star3` | `SkillInfoCopy.build`、`RunNames.for_battle` 技能名；`body` 的 `{atk}` 由调用方传入 |
| `items` | `item_id` | `name` / `summary` / `benefit` / `cost` | 图鉴饰品卡、技能面板饰品模型、货架饰品卡、备战席 `BenchRowView.item_label` |
| `habits` | `habit_id` | `name` / `blurb` / `tier<count>_name` / `tier<count>_desc` | 图鉴羁绊卡/棋子卡羁绊名、`SkillInfoCopy` 习性行与 `habit_tier2_text`（最低档 desc） |
| `events` | `event_id` | `name` / `summary` / `flavor_accept` / `flavor_skip` | 商店事件条与接受流水（`RunDemoCopy.event_name/event_summary`）、`StoryCopy.event_flavor` |
| `story` | `unit_id` | `roster_line` | 图鉴台词、结算赛后一句（`StoryCopy.roster_line`） |
| `story` | `ending_<outcome>_<leader_id>` | `main` / `sub` | 整趟结局主副句（`StoryCopy.ending`，`outcome` = `run_clear`/`run_over`） |
| `story` | `lesson_<outcome>` | `text` | 这一站学会了（`StoryCopy.lesson`） |
| `story` | `habit_card_<habit_id>` | `title` / `line` | 感悟卡（`StoryCopy.habit_card`/`pick_habit_card`；`color` 不翻） |
| `story` | `bond_bonus_<habit_id>` | `text` | 羁绊彩蛋句（`StoryCopy.pick_bond_bonus`） |
| `story` | `intro_<leader_id>` | `line_0`… | 带队人开场白（`StoryCopy.intro_lines`，下标从 0 起） |
| `story` | `beat_round_open_<key>` / `beat_match_point` / `beat_losing_streak_<losses>` / `beat_star3` | `speaker` / `line` | 局中叙事节拍（`StoryCopy.beats`；`star3.line` 的 `{name}` 原样保留） |
| `leaders` | `leader_id` | `stage<N>_name` / `stage<N>_text` | 带队人阶段（`SkillInfoCopy.leader_stage_line/tooltip`，N = 阶段 `index`） |
| `tutorial` | `<step_id>` / `battle.<stage_key>` | `kicker` / `text` / `hint` | 新手引导步骤正文（`TutorialOverlay`；子舞台 `battle.event_pending` / `battle.shop_go` 优先） |
| `meta` | `entry_id` | `title` / `body` | 图鉴「手记」卡（`data/meta/unlocks.json`） |
| `daily` | `daily_challenge` | `title` | 标题页「今日挑战」（`app_shell.daily_button_text`） |
| `combos` | `combo_id` | `name` | 战斗日志组合行（`RunNames.for_battle` → `RunDemoBattleFeed.format_event("combo")`） |
| `leaders` | `leader_id` | `name` / `passive` | 带队人页名字/被动、开场白 speaker（`LeaderScreen`、`app_shell._play_story_intro`） |
| `leaders` | `leader_id` | `stage<N>_name` / `stage<N>_text` | 带队人阶段行/tooltip（`SkillInfoCopy`）与阶段横幅（`run_demo_phase._consume_leader_stage_notice`，N = 阶段 `index`） |
| `stages` | `stage_id` | `name` | 选关页卡名与锁定提示里的前置关名（`StageSelectScreen._stage_name`） |

- 只读显示处套 `content_text`；原字段与规则仍在 `data/*.json`。`zh_CN` 无 `content.json` → 全部 `fallback`，界面逐字不变。
- 界面模板（`N★ {name}：{body}` / 最低档习性外框 / 「代价：{cost}」）走 `I18n.t`：`collection.skill_named` / `collection.skill_plain` / `skill_info.habit_tier2` / `collection.cost`；`item.kind_*` 用于饰品/零食标签。
- `RunNames.for_battle` 的名字缓存按 `I18n.locale()` 失效（切语言后重建）。
- 九期（`i18n-content-wire-story`）追加：叙事/带队人阶段/引导步骤 见上表后 7 行；枚举标签走界面文案表 `enum.rarity.*` / `enum.row.*` / `enum.trigger.*`（`SkillInfoCopy.rarity_label/row_label/trigger_label`，未知触发 id 原样返回）；带队人阶段行模板 `leader.stage_line|stage_line_join|stage_line_item|stage_tooltip_item`。
- 十期（`i18n-content-wire-combos`）追加：组合名 `combos.<id>.name`、`leaders.<id>.name|passive` 与阶段横幅复用 `stage<N>_name|text`、`stages.<id>.name`；`LeaderScreen` 起始棋子名复用 `units.<starter_unit_id>.name`（再套 `leader.starter` 模板）。
- **缺译扫描**：`I18nCoverage.expected_fields()` / `missing_for_current()` / `summary_for_current()`（`core/i18n_coverage.gd`，按上表遍历 data 得出 406 条期望字段）；CLI `Godot --headless --path . -s scripts/i18n_content_scan.gd -- --locale=en_US [--json] [--strict] [--limit=N]`。zh_CN 原文在 `data/*.json` 不需要 `content.json`，扫描面向其它语言；`en_US` 当前 covered 406 / missing 0（`--strict` 退出码 0）。

## 语言切换 UI（十一期 `i18n-language-switch-ui`，2026-12-22）

- 设置页「语言」行（`view/settings_screen.gd`）只在 `I18n.available_locales().size() > 1` 时出现（当前仅 `zh_CN` → 不占位、画面逐像素不变）；选项名读 `I18n.locale_name(locale_id)`（盘上表顶层 `name`，例如 `zh_CN` = 「简体中文」；`install_table` 注入表用字符串条目 `"locale.name"`，都没有回退 locale id）。
- 选中走 `LocalePrefs.set_locale(id)`（校验有表 → 切 `I18n` → 写 `GameSave` settings.locale → 语言变化时 emit `GameEvents` `locale_changed`）。
- `view/app_shell.gd` 与 `view/collection.gd` 订阅 `locale_changed`：重建静态页（标题/设置/带队人/选关，保持当前可见页）与图鉴组件（保持当前标签），离开场景树退订；局内 `run_demo` 不重建（回标题后即新语言）。
- 必须为第二种语言同时补 `data/i18n/<locale>.json`（含 `name`）+ `index.json.locales` 加项 + `data/i18n/<locale>/content.json` 内容覆写，否则界面会出现半中半英（缺译回退原文）。

## 语言切换 UI 与英文界面文案（十一/十二期）

- 设置页「语言」行（`view/settings_screen.gd`）只在 `I18n.available_locales().size() > 1` 时出现；现在 `index.json.locales = ["zh_CN", "en_US"]` → 默认出现，选项名读 `I18n.locale_name(locale_id)`（`简体中文` / `English`）。选中走 `LocalePrefs.set_locale(id)`（校验有表 → 切 `I18n` → 写 `GameSave` settings.locale → 变化时 emit `locale_changed`）；`app_shell` / `view/collection.gd` 订阅并重建静态页（标题/设置/带队人/选关）与图鉴（保持当前标签），局内 `run_demo` 不重建（回标题即新语言）。
- 单语言 `>1` 条件回归用 `I18n.override_available_locales_for_tests(["zh_CN"])` 模拟（仅测试用，`I18n.reset()` 清）。
- **`en_US.json` 边界**：只翻界面文案表 `I18n.t` 的 329 key（占位符 `{name}` 与 zh_CN 一致、富文本 `[color]` 标签保留、值里不残留中文）；**数据内容**（棋子/饰品/羁绊/技能/叙事/事件/带队人/引导/手记/组合名/关卡名/每日标题）由 `data/i18n/en_US/content.json` 全量覆写（12 个 kind / 406 字段，covered 406 / missing 0）；缺译按约定回退中文原文（`I18n.content_text` 不记 `missing_keys()`）。
- 加新语言必须同时补 `data/i18n/<locale>.json`（含 `name`）+ `index.json.locales` 加项；`data/i18n/<locale>/content.json` 内容覆写另算，否则界面会出现半中半英（缺译回退原文）。

## 规则

- key 用点分命名（`title.start` / `leader.title` / `settle.quote`），按「区域.用途」分组；值必须是**非空字符串**。
- 插值统一写 `{name}`，调用 `I18n.t("settle.quote", {"text": "睡饱了"})` → `「睡饱了」`；不要写 `%d` / `%s`（语序和类型交给调用方传字符串/数字）。
- 中文标点、括号、空格**原样保留在模板里**（例如 `"title.daily_best_round": "{title} · {date} · 今日最佳 第{round}回合"`），改模板会改画面 → 要同步 `visual_check --update`。
- 缺 key：回退默认语言 → 仍缺则原样返回 key（界面可见缺口）并记入 `I18n.missing_keys()`，同一 key 只 `push_warning` 一次。
- 读取层是 `core/i18n.gd`（`I18n`，走 `GameAssets.json` 缓存）；设计/边界/风险见 `docs/design/i18n.md`。

## 当前覆盖（2026-12-21）

- 一期 `i18n-foundation`：标题页（`view/title_screen.gd`）、标题动态文案（`app_shell.gd` 继续上一局摘要 / 今日挑战日期与最佳）、带队人页（`view/leader_screen.gd` 静态标题与按钮/起始行）、结算叙事层（`view/story_settle_panel.gd` 的「赛后一句」「感悟卡」「羁绊彩蛋」）与整趟结束「回标题」（`view/run_end_chrome.gd`）。
- 二期 `i18n-pages`：设置页（`settings.*`，`view/settings_screen.gd`）、商店货架/事件条/按钮提示（`shop.*` + `item.kind_*`；`ShopSheet.cta_auto()/cta_start()/shelf_tip()` 静态函数、`view/run_demo_shop_view.gd`、`view/run_demo_copy.gd`）、图鉴静态标签（`collection.*`，`CollectionScreen.tab_label()`）、引导「跳过」按钮（`tutorial.*`）、结算统计行 `settle.stats`。
- 三期 `i18n-battle-pages`：选关页（`stage.*`，`view/stage_select_screen.gd`）、顶栏环形菜单与设置卡（`top_menu.*`，`OPTIONS` 改 `label_key`、`top_menu.toggle`）、离开确认（`battle_exit.*`，`view/battle_exit.gd`）、HUD（`hud.*`，`view/hud_bar.gd`）、技能说明面板静态标签与敌我（`skill_info.*`，`skill_info_panel.gd`/`run_demo_skill_info.gd`）、结算标题 `settle.kicker/awards_title/fallback_action`、战斗控制（`battle.*`）与带队人阶段前缀 `leader.stage_*`。
- 四期 `i18n-battle-log`：战斗日志模板 `battle.feed.<type>` 与状态/原因/习性名 `battle.status/reason/habit.*`（`view/run_demo_battle_feed.gd`，`FeedbackScheduler.status_label()` 复用同表）、卡片气泡 `battle.bubble.*` / `battle.skip_bubble.*`（`view/feedback_scheduler.gd`）、操作流水 `battle.oplog.*`（`view/run_demo.gd` / `run_demo_copy.gd` / `run_end_chrome.gd` / `run_save_bridge.gd`）、结算称号与理由 `award.title|line.*`（`sim/battle_awards.gd`）。
- 五期 `i18n-settle-actions`：`sim/run_loop.gd` 结算标题 `settle.title.*`（本场胜利/本场落败/本趟通关/冒险失败）与动作 `settle.action.*`（回商店/再来一局）、创可贴提示 `settle.bandage_copy`（`RunLoop.BANDAGE_COPY_KEY`，`sim/run_memory.gd` + `view/ui_formal_copy.gd` 读）；`view/run_demo_phase.gd` 结算主按钮图标改按相位取（`settle_action_icon(phase)`，不再猜文案「再」字）。
- 六期 `i18n-locale-persist`：语言偏好存 `GameSave` settings.locale（默认 `zh_CN`，老存档缺字段/垃圾值归一化为默认）；`platform/locale_prefs.gd`（`LocalePrefs`）统一入口——启动 `apply_saved()` 应用（坏/缺表回退默认不崩），切换 `set_locale(id)` 校验有表 → 切 `I18n` → 写盘 → 语言变化时发 `GameEvents` `locale_changed`；`view/app_shell.gd` 启动时应用；只有 `zh_CN` 时界面零变化。
- 七期 `i18n-content-text`：数据内容文本覆写底座 `I18n.content_text(kind, id, field, fallback, args)` / `has_content` / `install_content` / `content_path`，约定 `data/i18n/<locale>/content.json`（不改界面显示、无消费方）。
- 八期 `i18n-content-wire`：数据内容文本接线——图鉴（棋子名/台词/技能文案/饰品/羁绊/手记）、技能说明面板（`SkillInfoCopy.build/build_item/item_*`）、商店货架（货架卡名/代价、事件条/接受流水/事件风味、`RunNames`/`BenchRowView` 共用名字口）、每日挑战标题；字段约定见上表。
- 九期 `i18n-content-wire-story`：叙事（结局/总结/感悟卡/开场白/节拍/羁绊彩蛋，`StoryCopy`）、带队人阶段 `name/text`（`SkillInfoCopy.leader_stage_line/tooltip`）、引导步骤正文（`TutorialOverlay` 含 `battle.event_pending`/`shop_go` 子舞台）、枚举标签改 `I18n.t`（`enum.rarity|row|trigger.*`，zh_CN 逐字不变）、缺译扫描 `I18nCoverage` + `scripts/i18n_content_scan.gd`。

- 十期 `i18n-content-wire-combos`：组合名（`RunNames.for_battle` → 战斗日志组合行）、带队人名字/被动/起始棋子名（`LeaderScreen`、`app_shell` 开场白 speaker）、阶段横幅（`LeaderRuntime.stage_notice` 带 `leader_id`，`run_demo_phase` 读 `content_text`）、关卡名（`StageSelectScreen` 卡名/锁定提示）；`I18nCoverage` 补 combos/stages/leaders.name|passive（386 → 403）。

- 十一期 `i18n-language-switch-ui`：`I18n.locale_name`（盘上表 `name`/注入表 `locale.name`/回退 id）、设置页语言行（>1 语言才显示，`BtnLocale_<id>`）、`app_shell`/`collection` 订阅 `locale_changed` 重建静态页/图鉴；`tests/unit/test_i18n_locale_switch_ui.gd` 8 条。
- 十二期 `i18n-en-us-ui`：新增 `data/i18n/en_US.json`（297 key 全量英文）+ `index.json.locales` 注册 `en_US`（默认仍 `zh_CN`）→ 语言行真实出现、可中英互切；en_US 暂无 `content.json`，数据内容按约定回退中文原文（不记 missing），`I18nCoverage` 仍 403 条；`tests/unit/test_i18n_en_us.gd` 7 条。
- 十三期 `i18n-content-en-us-1`：新增 `data/i18n/en_US/content.json` 切片 1（units 24 `name` + items 48 字段 + habits 54 字段 = 126），其余 kind 留空回退中文（`missing_keys()` 空）；`I18nCoverage` 403 = covered 126 / missing 277（skills 120、story 80、leaders 24、events 20、tutorial 11、meta 10、combos 8、stages 3、daily 1）；`tests/unit/test_i18n_content_en_us.gd` 5 条。
- 十四期 `i18n-content-en-us-2`：`en_US/content.json` 追加 `skills` 切片 2（池内 24 技能 × `name|trigger|body|star2|star3` = 120 字段，`{atk}` 占位符保留、术语对齐 `enum.trigger.*` / `battle.status.*`），其余 kind 仍回退中文（`missing_keys()` 空）；`I18nCoverage` 403 = covered 246 / missing 157（story 80、leaders 24、events 20、tutorial 11、meta 10、combos 8、stages 3、daily 1）；`tests/unit/test_i18n_content_en_us_skills.gd` 5 条。
- 十五期 `i18n-content-en-us-3`：`en_US/content.json` 追加 `story` 切片 3（全量 80 字段 / 55 个 id：roster_line 24 + 结局 12 + 总结 2 + 羁绊彩蛋 4 + 感悟卡 18 + 开场白 6 + 局中节拍 14，`beat_star3.line` 的 `{name}` 保留），其余 kind 仍回退中文（`missing_keys()` 空）；`I18nCoverage` 403 = covered 326 / missing 77（leaders 24、events 20、tutorial 11、meta 10、combos 8、stages 3、daily 1）；`tests/unit/test_i18n_content_en_us_story.gd` 5 条。
- 十六期 `i18n-content-en-us-4`：`en_US/content.json` 补切片 4 收尾（leaders 24 / events 20 / tutorial 11 / meta 10 / combos 8 / stages 3 / daily 1 = 77 字段；`tutorial/explain.text` 保留 `{rounds}`；`I18nCoverage` 403 = covered 403 / missing 0，CLI `--strict` 退出码 0）；`tests/unit/test_i18n_content_en_us_rest.gd` 4 条。

- 十九期 `i18n-residual-scan`：视图层硬编码中文只读扫描 `core/i18n_residual_scan.gd`（`I18nResidualScan`，`scripts/i18n_residual_scan.gd` CLI `--json|--all|--strict`；当前 `hits=331 / whitelisted=331 / hardcoded=0`）+ 白名单 `residual_whitelist.json`；零散静态文案 329 → **366 key**（+37：`battle.deploying`、`battle.side.enemy|player`、`battle.turn_mark`、`battle.pose.*` 10、`battle.item_signal.*` 10、`lineup.settle_auto_note|settle_auto_rest|ghost_hint|ghost_pill`、`shop.freeze_*` 6 + `shop.info_tooltip`、`bench.loose_tooltip|waiting_badge`；站位标记复用 `enum.row.*`）；`tests/unit/test_i18n_residual_scan.gd` 7 条，全量 1133。
- 二十期 `i18n-daily-title-source`：今日挑战标题单一来源——`title.daily` 从 `zh_CN.json`/`en_US.json` 删除（各 366 → **365 key**），`DailyChallenge.title()` = `I18n.content_text("daily", daily_id(), "title", data/daily/daily.json 原文)`（en 覆写走 `en_US/content.json` 的 `daily.daily_challenge.title`）；`TitleScreen` 初始文案与 `app_shell.daily_button_text` 同入口，`title.daily_with_date|daily_best_*` 模板不变；`tests/unit/test_i18n_daily_title_source.gd` 5 条。
- 十八期 `i18n-residual-view-copy`：残留硬编码中文收口（界面文案表 297 → 329 key：`synergy.*` 17 / `shop.price|sold` / `battle.hp_bar.*` / `story_overlay.*` 5 / `unlock.progress.*` 5 / `battle.event_notice`；`UnlockTable.progress_text` 按 metric 出 key；`RunBattleAwards` 棋名走 `units.name` 覆写；`events.*.battle_notice` 进 `content.json` 覆写 + `I18nCoverage` 403 → 406，events 20 → 23；`sim/run_memory` 开战提示模板 + 事件名/notice 均走 `content_text`）；`tests/unit/test_i18n_residual_view_copy.gd` 8 条。
- 十七期 `i18n-en-us-layout`：英文界面真渲染抽帧 `scripts/capture_i18n_en_us.gd`（12 屏 + 溢出扫描，`--out=DIR [--locale=en_US]`）`overflow_total=0`；`view/unit_card.gd` 货架卡名超长（en_US `Old Cardboard Box` 115px > 108px 内宽）改 `clip_text + OVERRUN_TRIM_ELLIPSIS + tooltip_text`（zh_CN 零变化）；`tests/unit/test_i18n_en_us_layout.gd` 5 条（节拍短条 / 设置·带队人·选关按钮与关卡卡 / 商店事件条+24 棋 12 饰品名+技能横幅 / 备战名字签 / StoryOverlay 长句）；残留硬编码中文见队列 `i18n-residual-view-copy`。

- 二十一期 `ui-home-redesign`：首页重设计新增 13 个 `home.*` key（`home.bubble`/`home.boss_name`/`home.level`/`home.stage_tag`/`home.stat.wins|codex|deepest|deepest_value`/`home.tab.home|collection|store|me`/`home.streak_days`），zh_CN 与 en_US 同步补齐（各 365 → **378 key**，key 集合/占位符一致，en 无中文残留）。

**未覆盖**：`data/*` 其余非主流程展示文本（`data/roster/reserve.json`、`data/stages/combo_*.json` 等）；`en_US/content.json` 主流程数据内容已 406/406 全覆盖。视图层残留硬编码中文已在十八期 `i18n-residual-view-copy` 与十九期 `i18n-residual-scan` 收口（界面 366 → 二十期去重 `title.daily` 后 365 key；扫描 `hardcoded=0`，白名单文件均有理由）。