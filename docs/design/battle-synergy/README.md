# 战斗画面双方羁绊条（2026-12-28 龙伟要求）

> 原话：「战斗画面 可以把双方的羁绊效果 体现出来 简洁点 不同羁绊 用图标 表示 然后个数，然后点击图标才出现 羁绊面板」
> 定位：**只做战斗相位（BATTLE）的简洁展示**；商店/布阵的我方羁绊顶条不动；不改 `sim/` 规则（敌方羁绊在 `HabitRuntime` 里本来就按 side 0/1 真实生效）。

## 1. 数据（只读，不改规则）

- `view/synergy_model.gd` 增 `static func analyze_side(catalog: UnitCatalog, run: RunLoop, side: int) -> Dictionary`：
  - 结构与现有 `analyze` 一致：`{"entries", "by_habit", "all"}`。
  - `Battle.Side.PLAYER` 读 `run.field_piece(slot)`；`Battle.Side.ENEMY` 读 `run.enemy_field_piece(slot)`（本回合预定敌阵，上阵阶段即可读，只读）。
  - 计数与档位继续复用 `Battle.habit_count(side, habit_id)` / `Battle.active_habit_tier(side, habit_id)`（不重复 `unit_id` 规则），view 不另写计数；携带棋子名单 `_units_by_habit` 按同一 side 取（名字用 `RunNames.unit` + `★星`）。
  - 现有 `analyze(catalog, run)` 改为委托 `analyze_side(catalog, run, Battle.Side.PLAYER)`，输出必须逐字段一致（既有 `test_synergy_*` 全绿、商店顶条 golden 零差异）。
- `static func active_entries(result: Dictionary) -> Array`：从 `entries` 过滤 `state == STATE_ACTIVE`（`active_tier ≥ 1`），沿用既有排序（激活优先、同档数量多优先、id 字典序）。战斗条**只列已激活**（有「效果」的）羁绊，简洁。
- i18n：双表各 +2 key：`synergy.side_enemy` = 「敌方」/「Enemy」、`synergy.side_player` = 「我方」/「Ally」；同步计数断言（`tests/unit/test_i18n_residual_view_copy.gd`、`tests/unit/test_i18n_residual_scan.gd` 的 440 → 442）。面板内其余文案复用既有 `synergy.tier_title/tier_active/tier_inactive/units_line/progress_*/close/list_sep`。

## 2. 组件（`view/battle_synergy_strip.gd`，`class_name BattleSynergyStrip`）

- 结构与 `SynergyBar` 同模式：`extends Control`，`setup(parent: Control, catalog: UnitCatalog)` 全屏锚点 + `mouse_filter = IGNORE` 的覆盖层，逻辑全在本文件（新脚本，不堆 `run_demo.gd`）。
- 条：`BattleSynergyPanel`（`PanelContainer`，`RunDemoLayout.BATTLE_SYNERGY_RECT := Rect2(12.0, 98.0, 696.0, 40.0)`——HUD 底 94 之下、战斗舞台顶 351 之上，不压 HUD / 棋盘 / 技能横幅），底样式对齐 `SynergyBarParts.bar_style()`，无描边。
- 两个侧组 `BattleSynergySide_enemy` / `BattleSynergySide_player`（左敌方、右我方；同一条内居中排；**只在有已激活羁绊时画**；两侧都没有 → 整条隐藏）：
  - 侧标签：`synergy.side_enemy` / `synergy.side_player`（小号、低调墨色）。
  - chips：只列 `SynergyModel.active_entries`；每枚为可点按钮 `BattleSynergyChip_<side>_<habit_id>` = `HabitBadge.make_dot(habit_id, 22~24, false)`（`data/ui/habit_badges.json` 的 glyph + 颜色，无描边）+ 数字 label（`str(entry["count"])`，粗体等宽感，数字 = 不重复 unit_id 数，同规则）；**每侧最多 4 枚**，超出在尾部显示不可点 `+N` 小标（不溢出 696 宽）。
- 详情面板（点 chip 才出现）：
  - 遮罩 `BattleSynergyMask`（全屏 `ColorRect`，默认 `visible = false`，点遮罩关闭；只在面板打开时显示，不拦战斗控制/暂停按钮）。
  - 卡 `BattleSynergyDetail`（`PanelContainer`，`UiArt.paper_style(16, 0.98)`，宽同 `SynergyBarParts.DETAIL_WIDTH`，落在条下方 8px，不越 720 安全区），内容**复用 `SynergyDetailCard.rebuild_detail(host, entry)`**：strip 提供同签名 `_detail_body` / `_wrap_label(text, token, color)`（走 `SynergyBarParts.wrap_label`）/ `_style_near_tag(tag)` / `close_detail()`；entry 额外带 `side_tag`（`synergy.side_enemy|side_player`）时，头部标题旁渲染小胶囊 `DetailSideTag`；既有 `SynergyBar` 调用不带 `side_tag` → 行为/节点零变化。
  - 面板内容：习性圆标 + 名字 + blurb + 进度横条（当前队伍 N 只 · 已激活 X 档）+ 两档效果（生效/未生效）+ 携带棋子（该侧的）。
- 交互：点 chip → `open_detail(side, habit_id)`；点遮罩/「关闭」→ 关闭；不推进战斗节奏（纯表现，不调 run/step）。

## 3. 生命周期与接线

- `view/run_demo.gd`：只加字段 `var _battle_synergy: BattleSynergyStrip` 一行 + 顶部注释；行数仍远低于 400。
- `view/run_demo_boot.gd`：`_build_ui()` 之后 `demo._battle_synergy = BattleSynergyStrip.new()` + `setup(demo._root, demo._catalog)`（同 `_synergy_bar` 位置）。
- `view/run_demo_phase.gd`：每次 `refresh()` 调 `_demo._battle_synergy.sync_phase(...)`；**进入 BATTLE 的那一次**（`entering_battle`）调 `snapshot(demo._run)` 计算双方条目并保存（整场战斗不变：战斗中途阵亡/创可贴换位不改变已生效档位）；非 BATTLE 相位隐藏并清掉打开的面板/遮罩。暂停（`_paused`）仍显示条，结算/回商店隐藏。
- `SynergyBar` 的商店/布阵顶条保持现状（BATTLE 隐藏），两套互不干扰。

## 4. 验收与视觉门槛

- 单测 `tests/unit/test_battle_synergy_strip.gd`（≥10 条）：
  1. `analyze_side` 我方/敌方计数与激活档正确（不重复 unit_id）、`analyze` 与 `analyze_side(PLAYER)` 等价；
  2. `active_entries` 只留已激活；
  3. 条只在 BATTLE 可见、离开 BATTLE 隐藏并清面板；
  4. 双方都无已激活 → 整条隐藏；
  5. chip 节点名 `BattleSynergyChip_<side>_<habit_id>`、数字 label 文本 = `count`、每侧 ≤4 + 溢出 `+N`；
  6. 点 chip 打开面板：有 `DetailSideTag`、习性名、两档 `TierDesc_*`、`DetailUnits` 是该侧携带棋子；
  7. 点遮罩关闭 / `close_detail()`；
  8. 条矩形 `BATTLE_SYNERGY_RECT` 不压 `HUD_RECT`、不与战斗舞台 `ArenaLayout.stage_rect(false)` 相交、不越 720 宽；
  9. en_US：侧标签英文、无中文残留（面板/条）；
  10. 无描边（条/chip/详情卡 StyleBoxFlat `border_width == 0`）。
- 真渲染抽帧 `scripts/capture_battle_synergy.gd`（非 headless、`CaptureWindow.configure(root, Vector2i(720, 1560))`、`root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED`、`MemorySaveStore` + 固定 seed 开局并推进到 BATTLE，挑一个**双方都有已激活羁绊**的局面）：
  `strip_zh.png` / `strip_panel_zh.png` / `strip_en.png` / `strip_panel_en.png` → `/Users/work/loaf-line-artifacts/battle-synergy/`；macOS Vision OCR（`ocr_boxes.swift`）+ 节点 rect/溢出扫描 + 像素采样复核（图标/数字/面板齐全、不压 HUD/舞台）。
- golden：battle 屏按实际画面合法 `--update --only=battle`（提交说明写明变哪屏），其余 5 屏零像素差异；若抽到战斗金局无已激活羁绊导致 battle 无变化，也要在收尾里说明。
- 全量测试 2001+新增全绿、无「Failed to load script/Ignoring script」、lint ok、validate ok、python tools 15 过、提交无 `.import/.uid/.translation`；docs + AGENTS 计数同步。

## 5. 队列（插在原 166 之前）

| order | id | 内容 |
| --- | --- | --- |
| 166 | `battle-synergy-data` | `SynergyModel.analyze_side/active_entries` + i18n 2 key + 单测（零 UI 改动，golden 不动） |
| 167 | `battle-synergy-strip` | `view/battle_synergy_strip.gd` + 接线 + 详情面板 + 测试 + golden battle + 真渲染抽帧 |
| 168 | `tutorial-overlay-lifecycle-split` | 原 166 顺延 |

## 6. 落地记录（`battle-synergy-strip`，f86bf4f）

- 已按 §2-§4 落地：`view/battle_synergy_strip.gd` + `RunDemoLayout.BATTLE_SYNERGY_RECT` + `SynergyDetailCard.make_side_tag/side_tag_style`（`DetailSideTag`）+ run_demo/boot/phase 接线。
- 与既有顶条的两处避让：① `BattleSynergyMask` 只盖到 `RunDemoLayout.BATTLE_DOCK_RECT.position.y`（1496），不拦战斗底栏按钮；② `SynergyBanner.place` 在 BATTLE 相位的「首次凑成」横幅从 y=104 下移到 `BATTLE_SYNERGY_RECT.end.y + 6`（144），不再与简洁条（98~138）重叠。
- en_US：`SynergyModel._build_entry` 的习性 name/blurb/档位 name·desc 走 `I18n.content_text("habits", …)`（zh 回落 data 原文逐字不变），条/面板英文无中文句（HabitBadge 圆标 glyph 是数据图标）。
- 抽帧 `scripts/capture_battle_synergy.gd` → `/Users/work/loaf-line-artifacts/battle-synergy/`；单测 `tests/unit/test_battle_synergy_strip.gd` 14 条；golden battle 未变（金局双方无已激活羁绊 → 条隐藏）。
