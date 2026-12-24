# 架构说明

本文是 [AGENTS.md](../AGENTS.md) 的目录与边界细则。给人和 AI 共同遵守，短、可执行。项目概览、环境与测试命令见 [README.md](../README.md)。

加功能前先走 [AGENTS.md](../AGENTS.md) 的检查清单：先定层，再定文件与接口，再写失败测试。不要只在局部打补丁。

## 分层边界

层次图：`data/ → core/ → sim/ → platform/ → view/`（依赖只能向右；细则与组件清单见 [docs/design/architecture-foundations.md](design/architecture-foundations.md)）。

- **`core/`**：通用底座，不依赖 `view/`、`sim/`。`GameAssets` 统一资源读取/缓存（JSON/贴图/场景/音频）、`GameScheduler` 可暂停倍速调度、`GameEvents` 事件总线、`RngStreams` 确定性命名随机流、`StageService` 关卡/选关/解锁服务、`DailyChallenge` 每日挑战日期 seed/当日最佳纯函数、`I18n` 界面文案 key 表读取/回退/占位符（`data/i18n/`）、`StallCoins` 局外金币产出纯函数（`data/stall/coins.json`，摊位外观收集用，与局内金币无关）、`StallOffers` 摊位商品/拥有/佩戴纯函数（`data/stall/offers.json`，meta 字段 stall_owned/stall_equipped，坏表降级空表）。新 JSON 走 `GameAssets`，新随机机制走 `RngStreams` 命名流，新定时走 `GameScheduler`（生产客户：`view/run_demo_battle_playback.gd` 施法前摇）。
- **`sim/`**：战斗拍子、棋盘、商店与冒险环、技能与系伤结算。必须确定性、可单测。不引用 `Node`、场景树、音效、输入设备或平台 UI。
- **`view/`**：只消费 `RunLoop` / `Battle` 等模拟状态并播放。动画绑定只用 `tick` / `hit` / `cancel`（见 `view/anim_hooks.gd`），不要调用不存在的钩子，不要在表现层算规则。
- **`platform/`**：`save_store.gd` 存档接口、`ios_shell.gd` iOS 壳（含触觉接口）。本次不做签名与出包。禁止把玩法写进平台层。
- **`data/`**：内容数据，不写死在系统里。
  - `data/units` 棋子
  - `data/skills` 技能
  - `data/habits` 系伤
  - `data/combos` 组合
  - `data/events` 商店事件
  - `data/stages` 组合测试关；`data/stages/runs/` 正式关卡（`stage_1.json` / `stage_2.json` + `index.json`）
  - `data/roster` 池子表（`pool_24.json` / `reserve.json`）
  - `data/balance` 系数层：经济常量与全局乘区（`sim/balance.gd` 是唯一公式入口，见该目录 README）
  - `data/i18n` 界面文案表（`index.json` + `<locale>.json`，经 `core/i18n.gd` 读取，见 `docs/design/i18n.md`）
  - `data/stall` 摊位：局外金币表 `coins.json` + 商品表 `offers.json`（3 件称号，英文覆写 `data/i18n/en_US/content.json` 的 `stall.*`；摊位页面 `stall` 路由 `view/stall.tscn` + `view/stall_screen.gd`（Header/摊主/气泡/货架/CTA/toast/tab 栏构建块拆 `view/stall_screen_build.gd` 的 `StallScreenBuild`，`stall-screen-build-extract`；商品卡构建/刷新与样式块拆 `view/stall_screen_parts.gd` 的 `StallScreenParts`，`stall-screen-extract`），HomeTabBar store tab 直连；我的页 `view/profile_screen.gd`（卡片/数值块构建与静态样式块拆 `view/profile_screen_parts.gd` 的 `ProfileScreenParts`，`profile-screen-parts-extract`）Header 显示当前佩戴称号胶囊 `ProfileTitleBadge`（`StallOffers.equipped_title` 明文、未佩戴不占位），见 `docs/design/stall/README.md`）
- **`tests/`**：GUT 单测；规则以模拟层测试为第一证明，不要只靠手玩。
- **`art/`**：调色板与单位精灵契约；`scripts/` 提供 `run_tests.sh` 与 `lint.sh`。

禁止 `view` 写规则，禁止 `sim` 依赖 Godot 节点树。技能与系伤按数据里的通用效果解释，不为单只棋子在规则层打补丁。

## 官方入口与遗留演示

| 场景 | 地位 | 用法 |
| --- | --- | --- |
| `view/app_shell.tscn` | **官方启动入口**（`project.godot` 的 `main_scene`） | 标题 / 设置 / 继续上一局 / 带队人 / 进入一趟（`run_demo`）。 |
| `view/run_demo.tscn` | **一趟四屏**（由外壳挂入） | 界面契约四屏：商店 → 上阵 → 战场 → 结算。一趟内新界面优先拆独立脚本。 |

旧的最小战斗演示 `view/main.gd` / `view/main.tscn` 已删除（git 历史可找回），不要再造第二个入口或副本。

表现层目录说明见 [view/README.md](../view/README.md)，平台层见 [platform/README.md](../platform/README.md)。

## 文件组织

按层分目录，保持现有结构，不要平铺到仓库根，也不要为单次修补另起平行树。

表现层风险：

- 首页（标题）组件：`view/title_screen.gd`（189 行，720×1560 `LogicalCanvas` 绝对排版 + 切页入场 + `refresh_home`/`format_count`/`hooks_callback` + 12 个同名薄委托与 `DESIGN_SIZE`/`CTA_POS`/`CTA_SIZE` 常量别名）+ `view/title_screen_parts.gd`（`TitleScreenParts`：TopBar `build_top_bar`/`fit_settings_row`、木牌 `build_title_plaque`、老板娘 `build_boss`、气泡 `build_bubble`、主 CTA `build_cta`、次按钮 `secondary_visual`/`build_secondary`、三格数据条 `build_stats` + 静态样式 `flat`/`transparent_button_style`/`place`，全 static、host 为 TitleScreen 实例、不反向引用宿主类）+ `view/home_tab_bar.gd`（`HomeTabBar`，首页/图鉴后续共用底部 tab 栏） + `view/boss_lady.gd`（`BossLady` 纯自绘）+ `view/ui_gradient_rect.gd`（圆角纵向渐变块）；首页数据由 `app_shell._home_data()/refresh_home()` 从 meta 注入，`core/daily_challenge.gd:streak_days/previous_date_key` 为连签纯函数。设计稿与规格见 `docs/design/ui-redesign/home-codex-redesign.md`。
- 启动外壳：`view/app_shell.gd`（586 行，路由/静态页构建/进入 run/语言重建/`_home_data` + 4 个同名薄委托）+ `view/app_shell_prewarm.gd`（`AppShellPrewarm`：预热带 `prewarm_run_assets`/`prewarm_run_steps`/`prewarm_alive`/`prepare_run_node`，全 static、host 为 app_shell 实例动态读写 `_run_demo`/`_run_host`/`prewarm_done` 并调 `is_in_run`/`_on_exit_to_title`/`_on_replay_requested`，不写 `host: AppShell` 也不反向引用；离树/进 run 停手、headless 直 done、只建一次 + 信号接线不变）
- `view/run_demo.gd` 是四屏外壳（商店 / 上阵 / 战场 / 结算），只做接线，红线 1000 行（`.gdlintrc` 的 `max-file-lines`）。相位切换、商店视图、提示条文案、战场事件播放、结算/暂停弹窗层已拆到 `run_demo_phase.gd`、`run_demo_shop_view.gd`、`run_demo_copy.gd`、`run_demo_battle_playback.gd`（+ `battle_playback_cast.gd` 施法前摇/cast staging 块 `BattlePlaybackCast`，`battle-playback-cast-extract`）、`run_demo_modals.gd`（弹卡节点 + 暂停/继续/放弃本场 handler）、`run_demo_log_card.gd`（战斗日志卡 + 战斗底栏：暂停/倍速/日志按钮 + 日志开关/追加）、`run_demo_shop_actions.gd`（商店/事件/买卖/备战席动作 + 选中/toast/提示条 helper）、`run_demo_tap_actions.gd`（棋盘/备战席点击长按入口 + 开战入口 `start_fight`）、`run_demo_ui_build.gd`（`_build_ui` 原样迁出：背景/画布/弹层/HUD/棋盘/商店木框/日志卡构建）、`run_demo_frame_glue.gd`（帧循环/键盘/安全区/HUD 置顶/`_refresh_phase`/叙事节拍与解锁短条/倍速接线，`LineupCards.refresh_cards` 与 `idle_texture_cache` 同步承接棋盘卡刷新与待机立绘缓存）、`run_demo_boot.gd`（`_ready` 初始化接线：catalog/run/save_bridge/sfx/copy/shop_view/playback/phase/battle_exit/vfx/idle_textures/_build_ui/synergy_bar/skill_info/top_menu/tutorial 的构建顺序 + viewport/canvas 信号接线）；新 UI 继续拆独立脚本或场景，扩展这些文件与前一批（`run_demo_gestures.gd`、`run_demo_battle_feed.gd`、`run_phase_chrome.gd`），不要把同类逻辑再拷回主脚本。
- 棋子卡：`view/unit_card.gd`（名单卡 + 竞技场 / 货架 / 备战席公有薄委托与常量别名，323 行）+ `view/unit_card_shop.gd`（`UnitCardShop`：货架卡 `shop_offer_button`/`mark_sold`/`shop_card_tier|height`/`shop_tier_band|price_color` + 备战席卡 `bench_slot_button`/`_attach_bench_name_tag` + `_shop_style`/`_bench_style` + 货架常量 `SHOP_CARD_*`/`SHOP_SPRITE_SIZE`/`SHOP_TIER_*`，全 static、不反向引用 `UnitCard`；`UnitCard` 保留同名薄委托与常量别名）+ `view/unit_card_arena.gd`（`UnitCardArena`：竞技场棋盘卡块 `build_arena`/`apply_arena_scale`/`set_arena_ring`/`arena_*_rect` + 内嵌 `ArenaRing`，原样迁出；无壳透明面板、椭圆圈、血条/星级部件随 k 等比缩放；`UnitCard` 保留同名薄委托与 `ARENA_META`/`ARENA_SPRITE`/`STAR_SIZE`/`STAR_INSET` 常量别名）
- 分件签名动作：`view/unit_rig.gd`（331 行，节点生命周期 / 状态机 `play`/`advance`/`reset` / `attach`·`of`·`release` / `_draw` 自绘 + 18 个同名 static 薄委托与常量别名）+ `view/unit_rig_anim.gd`（`UnitRigAnim`：`data/anim/*.json` 校验 `is_valid_anim`/`state_valid`/`vec2_valid` + 编译缓存 `compiled_for`/`compile_data`/`compile_track` + 求值 `ease_value`/`evaluate`/`eval_compiled`/`sample_track`/`eval_float`/`eval_vec2`/`time_in_state`/`resolve_part`/`local_xform`/`is_rest_local`，全 static 纯函数、不反向引用 `UnitRig`；`UnitRig` 保留同名薄委托与 `ANIM_DIR`/`SCHEMA`/`STATES`/`CHANNELS`/`EASE_NAMES`/`EPS` 常量别名，真值在 helper）
- 羁绊顶条：`view/synergy_bar.gd`（456 行，相位布局/首次横幅节拍/详情与展开卡开合）+ `view/synergy_bar_parts.gd`（`SynergyBarParts`：chip 构建 `make_chip`/`make_more_button`/`fill_chips`/`chips_available_width`/`rebuild_bar`/`clear_chips`、全览卡与横幅构建 `build_all_card`/`rebuild_all`/`build_banner` + 静态样式 `bar_style`/`chip_style`/`near_tag_style`/`more_style`/`banner_style`/`small_label`/`wrap_label`/`style_near_tag`，全 static、host 为 SynergyBar 实例，不反向引用 `SynergyBar`；`SynergyBar` 保留同名薄委托与常量别名 `MAX_CHIPS`/`CHIP_HEIGHT`/`CHIP_DOT`/`ALL_CARD_WIDTH`/`BANNER_LABEL_WIDTH`/`DETAIL_WIDTH`）+ `view/synergy_detail_card.gd`（`SynergyDetailCard`：详情卡构建块 `rebuild_detail`/`make_status_box`/`make_tier_row`/`progress_line`，全 static、host 为 SynergyBar 实例；`SynergyBar` 保留同名薄委托与 `_wrap_label`/`_style_near_tag`/`close_detail`）
- 星级光环：`view/star_aura.gd`（521 行，节点生命周期 + `_draw_*` 渲染 + `sync/clear/of/apply`）+ `view/star_aura_table.gd`（`StarAuraTable`：`data/vfx/star_aura.json` 读表/校验/归一化/叠层与峰值函数/径向贴图生成 `soft_texture`/`pool_texture`/`ring_texture`/`dot_texture`，全 static、不反向引用 `StarAura`；`StarAura` 保留同名 static 薄委托与 `MAX_ALPHA`/`MAX_RADIUS` 等常量别名，真值在 helper）
- 图鉴棋子页：`view/codex_units_view.gd`（381 行，轮播/箭头/圆点/轮播侧卡/中卡/chips/圆点刷新与详情卡/图鉴墙薄委托 + 下方 24 只网格）+ `view/codex_carousel.gd`（`CodexCarousel`：`build_carousel`/`build_arrows`/`step`/`refresh_carousel`/`make_side_card`/`on_side_card_pressed`/`make_center_card`/`make_chip`/`refresh_dots` + `PAGE_W`/`CAROUSEL_TOP`/`CENTER_*`/`SIDE_*`/`ARROW_*`/`DOTS_Y` 常量，全 static、host 为 `CodexUnitsView` 实例、不反向引用；`CodexUnitsView` 保留同名薄委托与常量别名）+ `view/codex_units_parts.gd`（`CodexUnitsParts`：详情卡 `build_detail` + 图鉴墙 `build_wall`/`make_wall_card` + `on_wall_card_pressed`/`on_show_all_pressed`/`on_skill_detail_pressed` + `flat`/`transparent_style`，全 static、host 为 `CodexUnitsView` 实例；`CodexUnitsView` 保留同名薄委托）
- 图鉴分段卡：`view/collection_screen.gd`（430 行，Header/分段标签/滚动/HomeTabBar + 4 个同名薄委托）+ `view/collection_cards.gd`（`CollectionCards`：`make_journal_card`/`make_item_card`/`body_label`/`make_habit_card`，全 static、host 为 `CollectionScreen` 实例（读 `_catalog`/`_meta`/`_items`）、不反向引用；`CollectionScreen` 保留同名薄委托）
- 新手引导：`view/tutorial_overlay.gd`（426 行，状态机 `setup`/`show_step`/`advance`/`skip`/`sync_now`/`_process`/`_sync`/`_apply_step`/`_tick_progress`/`_finish`/`_on_catcher_input` + 24 个同名薄委托与常量别名）+ `view/tutorial_copy_data.gd`（`TutorialCopyData`：`data/ui/tutorial.json` 读表 + 内置兜底步骤 + `default_data`/`merged_step`/`index_of`/`last_step_id` + `localized_copy`/`format_copy` 文案覆写与 `{rounds}`，全 static、host 为 `TutorialOverlay` 实例）+ `view/tutorial_targets.gd`（`TutorialTargets`：`resolve_target_rect`/`resolve_target_ctrl`/`resolve_named_target`/`first_offer_button`/`deploy_button`/`canvas_rect`/`has_field_unit`/`any_sold_offer`，全 static、不反向引用 `TutorialOverlay`）+ `view/tutorial_overlay_view.gd`（`TutorialOverlayView`：UI 构建 `build_ui`（遮罩/气泡/三行 Label/跳过按钮）+ `make_ring_box` + 显隐 `set_visible_state` + 气泡定位 `refresh_bubble`/`place_bubble_rect` + 绘制 `paint`/`hole_rect`/`draw_pulse`/`draw_tail` + 常量 `CANVAS_W`/`CANVAS_H`/`HOLE_PAD`/`BUBBLE_GAP`/`RING_RADIUS`/`SKIP_RECT`，全 static、host 为 `TutorialOverlay` 实例、不反向引用）
- 元素系语义粒子画法：`view/vfx_shapes.gd`（147 行，`is_element_kind` 名单 / `draw_kind` 分派 / `GOLDEN`·`SEGS`·`ELEMENT_KINDS` 常量别名 + 同名 static 薄委托）+ `view/vfx_shape_draw.gd`（619 行，`VfxShapeDraw`：11 种元素形状绘制 `draw_flame/ember/shard/frost_ring/ripple/splash/smoke/miasma/bubble/dizzy/mist` + 9 个 `_ribbon_points/_puff/_splash_pos/_tongue_points/_ellipse_points/_blob_points/_star_points/_fpos/_ease` 薄委托，全 static、纯函数式画布调用、不反向引用 `VfxShapes`；确定性同参数同命令）+ `view/vfx_shape_geom.gd`（`VfxShapeGeom`：`ribbon_points`/`puff_draws`（纯命令表 `[点集, 颜色]`）/`splash_pos`/`tongue_points`/`ellipse_points`/`blob_points`/`star_points`/`fpos`/`ease`，全 static 纯几何、不碰 canvas、不反向引用 `VfxShapeDraw`，`vfx-shape-geom-extract`）
- 旧 kind 特效绘制：`view/vfx_layer.gd`（355 行，`_draw` 分派 / `KIND_*` 常量 / `setup`·`set_progress`·`_shape_params`·`peak_alpha`·`_eased` 生命周期 + 16 个同名薄委托）+ `view/vfx_legacy_draw.gd`（`VfxLegacyDraw`：16 种旧 kind 绘制块 `draw_sweep/flash/burst/mote/ring/pool/link/mark/note/cloud/droplet/plus/bolt/dome/wedge` + `_slice`，全 static、host 为 VfxLayer 实例动态读配方字段并调 `host._eased`，不反向引用 `VfxLayer`；确定性同参数同命令）
- 技能说明浮层：`view/skill_info_panel.gd`（166 行，`is_open`/`get_card`/`get_mask`/`get_title_text`/`has_buy_button`/`set_dock`/`get_dock`/`show_model`/`close_panel`/`_apply_dock`/`_on_mask_input` + 9 个同名薄委托与常量别名）+ `view/skill_info_panel_view.gd`（`SkillInfoPanelView`：卡片构建 `build`（`InfoMask`/`InfoCard`/`Title`/`Body`/`BuyBtn`）+ 绘制 `paint`（tags/stats/技能/星阶/习性/饰品/代价行）+ `hint_for`/`habit_progress_label`/`add_cost_label`/`rich_skill_body`/`color_current_damage`/`add_chip`/`frame_style` + 常量 `COL_*`/`MASK_COLOR`，全 static、host 为 `SkillInfoPanel` 实例、不反向引用；行为/画面不变）
- 图标形状库：`view/ui_icons.gd`（112 行，`names`/`has_icon`/`texture` 缓存与光栅化 + `_shape`/8 个 SDF 图元同名薄委托 + `SIZE`/`STROKE`/`THIN` 常量别名）+ `view/ui_icon_shapes.gd`（`UiIconShapes`：SDF 图元、`shape` 分派与 31 个图标形状，全 static 纯函数、不反向引用 `UiIcons`；31 图标 alpha 蒙版逐字节一致）
- UI 皮肤表：`view/ui_art.gd`（525 行，`COL_*` 24 色板 + 兼容旧名 / 背景/贴图/样式缓存 / `flat_style`·`_build_flat`·`_with_alpha`·全部 `*_style` / 五张表同名 const 别名 + `_flat_spec` 薄委托）+ `view/ui_art_flat_table.gd`（`UiArtFlatTable`：五张扁平样式表 `FLAT_FILLS`/`FLAT_ALPHA`/`FLAT_RADIUS`/`FLAT_SHADOW`/`FLAT_PADS` 真值 + `flat_spec(name)` 纯解析（`*_hover` 提亮、未知回退 `panel_paper` + push_warning、`*_pressed`），全 static 纯函数、只读常量表返回字典、不碰样式对象/节点/缓存、不反向引用 `UiArt`，`ui-art-flat-table-extract`）
- 叙事浮层：`view/story_overlay.gd`（209 行，`open`/`open_lines`/`is_open`/`line_count`/`current_index`/`current_line`/`speaker_name`/`advance`/`skip`/`_finish`/`_apply_safe_insets`/`_gui_input`/`_input` + 7 个同名薄委托）+ `view/story_overlay_view.gd`（`StoryOverlayView`：`ensure_built`/`build_skip_bar`/`build_card`/`build_art_window`/`apply_art`/`render`/`render_dots`，全 static、host 为 `StoryOverlay` 实例动态读写节点与字段，不反向引用 `StoryOverlay`；节点名/文案 key/配色/字号/布局/信号接线不变）
- 启动外壳：`view/app_shell.gd`（350 行，`_ready` 建 `RunHost` + 静态页/cli 路由/预热接线 + `is_on_*`/`is_in_run`/流程跳转 `_show_*`/`_on_open_settings` 等 + 同名薄委托与 `RUN_DEMO_SCENE` 常量别名）+ `view/app_shell_pages.gd`（`AppShellPages`：`build_static_pages`/`on_locale_changed`/`rebuild_static_pages`/`detach_control`，全 static、host 为外壳实例动态读写静态页节点与字段，不反向引用 AppShell；四页节点名/信号接线/重建顺序与「切 locale 保持当前可见页、局内 run 不重建」不变）+ `view/app_shell_run_wiring.gd`（`AppShellRunWiring`：运行/会话接线 `home_data`/`refresh_continue_entries`/`refresh_daily_entry`/`daily_button_text`/`current_daily_date`/`on_continue_run`/`on_open_daily_challenge`/`start_daily_run`/`enter_run`（`_enter_prebuilt_run` + `_enter_fresh_run`）/`on_exit_to_title`/`on_replay_requested`/`play_story_intro`/`on_story_intro_finished`/`dismiss_story`/`leader_accent`，全 static、host 为外壳实例动态读写字段并调 host 既有方法，不反向引用 AppShell；主线/每日行为差异不变）
- 技能说明文案：`view/skill_info_copy.gd`（310 行，`trigger_label/star_multiplier/scaled_stat/rarity_label/row_label/build/item_*/cost_line/build_item/habit_tier2_text` 等入口 + 常量别名 `LEAN_SKILL`/`ITEM_SUMMARY_COPY`/`TRIGGER_KEY`（真值在 `SkillInfoCopyData`）+ `_effect_phrase`/`leader_stage_line/rows/tooltip` 同名薄委托）+ `view/skill_info_copy_data.gd`（`SkillInfoCopyData`：三张静态表常量原样迁出，不反向引用）+ `view/skill_info_copy_parts.gd`（`SkillInfoCopyParts`：`effect_phrase(eff, atk)` + `leader_stage_line/rows/tooltip(leader_def)`，全 static、入参 dict、不反向引用；文案逐字不变）
- 棋盘卡绘制：`view/battle_fx.gd`（400 行，槽位动画状态机 / tick / `play`·`push_*` + 7 个同名薄委托 + `POSE_KEYS` 别名）+ `view/battle_fx_card.gd`（`BattleFxCard`：`paint_battle_card`·`clear_card_fx`·`hp_state_for`·`apply_hp_pop`·`reset_hp_card`·`hide_card_overlays`·`apply_decal_node` + `POSE_KEYS`，全 static、host 为 BattleFx 实例动态读字段并调既有 helper，不反向引用 `BattleFx`；行为/画面不变）
- 设置页：`view/settings_screen.gd`（273 行，首页同风格设置页 `build`/`refresh`/安全区 + 16 个同名薄委托与 5 个常量别名）+ `view/settings_screen_parts.gd`（`SettingsScreenParts`：静态样式 `card_style`/`pill_style`/`style_pill`/`style_slider`/`grabber_texture`/`transparent_style` + 行构建 `toggle_button`/`toggle_row`/`build_bgm_volume_row`/`build_language_row`/`build_back_cta`/`refresh_pair`/`refresh_toggle`/`refresh_locale_buttons`/`refresh_bgm_value`/`refresh_haptic`，全 static、host 为 SettingsScreen 实例、不反向引用宿主类）
- 战场事件播放：`view/run_demo_battle_playback.gd`（344 行，`step_once`/`drain_events`/`present_event`/`card_key`/`star_of`/`side_slot_panel`/`lunge_attack`/`lunge_skill`/`recoil_hit`/`show_skill_banner`/`refresh_cards` + 9 个同名 public 薄委托与 `CAST_TAG` 别名）+ `view/battle_playback_cast.gd`（`BattlePlaybackCast`：`should_stage_cast`/`begin_cast`/`present_cast_start`/`play_cast_charge`/`recipe_for_skill`/`advance`/`fire_pending`/`flush_cast`/`cancel_cast`/`cast_pending`/`pending_windup_ms`/`pending_elapsed_ms`/`scheduler_pending_count`/`beat_hold_sec`/`beat_ready` + strike 批次 `present_batch`/`play_vfx_tells`，全 static、host 为宿主播放层实例动态读写 `_demo`/`_scheduler`/`_pending`/`_cast_started_at`/`_beat_hold_sec`，不反向引用 `RunDemoBattlePlayback`；前摇时间轴仍走 `GameScheduler` tag=`cast`）
- 环形功能菜单：`view/top_menu.gd`（460 行，环菜单/遮罩/选项/环形展开动效 + 11 个同名薄委托）+ `view/top_menu_settings.gd`（`TopMenuSettings`：设置卡节点构建 / 音量滑条行 / 开关文案 / 打开回填 / 四个开关与音量回调，全 static、host 为 TopMenu 实例，不反向引用 `TopMenu`；行为/画面不变）

模拟层须保持表驱动、通用效果，禁止按角色加 `if unit_id == ...` 分支：

- `sim/skill_runtime.gd` 技能通用效果解释器（453 行；状态 / 姿态类 effect handler 拆 `sim/skill_status_effects.gd` 的 `SkillStatusEffects`：`miss_prone/miss_prone_row/raincoat/mark_focus/lure/hug/bath/hide/mail(b, …)` + `nearest_ally`，`_apply_effect` 的 match 分支直接调它，不碰伤害 / 治疗 / 目标选择 helper，不改 RNG；通用效果 handler 块拆 `sim/skill_effect_handlers.gd` 的 `SkillEffectHandlers`：`effect_damage/effect_puddle/effect_yawn/effect_heal_lowest/effect_heal_habits/effect_throw_yarn/effect_sunbathe/effect_lend/effect_slide/effect_roll/effect_wet/pounce_with_squeezers/select_by_key/amount/heal_unit/lowest_ally/invite_lively/needy_adjacent/effect_heal_count` + 命中·交互 `on_attacker_missed/reduce_incoming/maybe_hang_play_dead/apply_lemon_on_lick/apply_drowsy_with_items/friendly_interact`(host, …)，全 static、host 为 SkillRuntime 实例、调 `host._battle`/`host._emit_skill`/`host.friendly_interact`，runtime 保留 25 个同名薄委托，不改规则语义 / RNG 顺序）
- `sim/philosophy_runtime.gd` 处世哲学技能线的通用效果 helper（和光同尘 / 无为而治 / 德不配位 / 知行合一 / 习得性无助，见 `docs/design/philosophy-skills.md`；由 `SkillRuntime._apply_effect` 转交，不另开入口；过犹不及账本拆 `sim/philosophy_ledger.gd` 的 `PhilosophyLedger`：`active/param/ensure_ledger/recompute_over_statuses/unique_top/toggle_over_status/clear_over_statuses/clear_dead_ledger/valid_slot/settle_damage/unit_dead(b, …)`，runtime 保留 `on_damage_settled`/`on_unit_dead` 同名薄委托、`modify_incoming` 直接读 `param`；端水大师链接块 + 治疗平摊拆 `sim/philosophy_link.gd` 的 `PhilosophyLink`：`effect_link_water`/`create_link`/`reset_battle_state`/`link_partner`/`validate_link`/`break_link`/`heal_unit`(host, …)，全 static、host 为 PhilosophyRuntime 实例、独立声明 `SIDE_PLAYER`/`SIDE_ENEMY`，runtime 保留 `_effect_link_water`/`link_partner`/`validate_link`/`heal_unit` 同名薄委托；主动效果 handler 块拆 `sim/philosophy_effects.gd` 的 `PhilosophyEffects`：`effect_blend`/`effect_lay_flat`/`effect_curse`/`select_curse_target`/`effect_sacrifice`/`fallback_shield`/`nearest_ally`/`effect_head_in_sand`/`effect_extra_step`/`select_front_or_attack`(host, …)，全 static、host 为 PhilosophyRuntime 实例、调 `host._emit_shield_gain`/`host._emit_bonus_habit`，runtime 保留同名薄委托，不改规则语义 / RNG 顺序；被动触发 / 伤害修正块拆 `sim/philosophy_passives.gd` 的 `PhilosophyPassives`：`modify_incoming`/`account_damage`/`on_beat_tick`/`note_karma_debt`/`on_ally_faint_after`/`resolve_enlighten_end`/`roll_dodge`/`roll_whiff`/`on_own_action`/`on_skip_tick`/`attack_bonus`/`note_attack_resolved`/`on_wuwei_lay_turn`/`buff_misstep_swing`/`emit_bonus_habit`/`find_skill_effect`/`skill_effect_param`(host, …)，全 static、host 为 PhilosophyRuntime 实例、调 `host._emit_shield_gain`/`host.on_damage_settled`，runtime 保留 22 个同名薄委托（只留 setup/apply_effect/账本与链接·效果委托）；232 行）
- `sim/habit_runtime.gd` 习性系伤运行时（473 行；开战计数 / 钩子委托 / `_share_treat_on_faint`/`_grant_play_dead`/`_team_nap_blanket`/`_mark_stretch`/`_steal_snack`/`_shake_dry_spray`/`_nap_yawn` 开战与行动钩子；水洼·毛团·token 场上物拆 `sim/habit_field_objects.gd` 的 `HabitFieldObjects`：`register_puddle`/`leave_puddle`/`cell_has_puddle`/`any_soggy_synergy`/`try_puddle_slip_on_actor`/`apply_slip`/`slip_attacker`/`drop_fur`/`try_fur_block`/`wool_wall_share`/`register_token`/`has_token`/`token_max_size`/`grow_token`/`consume_tokens`(host, …)，runtime 保留同名薄委托与 `FUR_BLOCK_CAP`/`MAX_FUR_BALLS` 常量别名，不改规则语义 / RNG 顺序；受击 / 跳过 / 连携触发块（`on_hit_resolved`/`before_damage`/`on_faint`/`try_cheat_death`/`on_unit_skipped`/`try_pass_buck`/`try_join_attack`/`side_has_item`/`note_target_hit`）拆 `sim/habit_effects.gd` 的 `HabitEffects`（全 static、host 为 HabitRuntime 实例动态读 `_lines`/`_target_hits`/`_blessing_used`/`_deal_damage`/`_emit` 并调既有薄委托，不反向引用；`LAY_FLAT_SKIP_REASONS` 常量别名真值在 `HabitEffects`），runtime 保留同名薄委托，不改规则语义 / RNG 顺序；饰品发放/自动穿戴/佩戴块拆 `sim/run_items.gd` 的 `RunItems`：`make_item_offer`/`receive_item`/`_make_loose_item`/`_equip_result`/`item_slots_used`/`has_free_item_slot`/`auto_equip_item`/`_best_field_item_target`/`_best_bench_item_target`/`_has_any_item_candidate`/`_is_loose_item`/`equip_loose_item_on_field`/`equip_loose_item_on_bench`/`place_forced_item_offer`(host, …)，全 static、host 为 RunMemory 实例，run_memory 保留同名薄委托）
- `sim/battle.gd` 战斗推进（598 行；回合解析块拆 `sim/battle_turn.gd` 的 `BattleTurn`（`resolve_actor_turn`/`resolve_actor_turn_inner`/`resolve_play_dead_turn`/`resolve_skip_turn`/`skip`/`tick_envy_curse`/`envy_hesitate_on`/`apply_envy_hesitate`/`tick_turn_end_statuses`(host, …)，全 static、host 为 Battle 实例动态读 `_skills`/`_habits`/`_beat`/`_faint_serial`/`_current_actor`/`_turn_attack` 并调 `host._emit`/`host._deal_direct`/`host._perform_action`/`host._notify_wets`，不反向引用 Battle，battle 保留 `_resolve_actor_turn`/`_resolve_actor_turn_inner`/`_resolve_play_dead_turn`/`_resolve_skip_turn`/`_skip` 同名薄委托，`step` 与测试直调路径不变；统计记账拆 `sim/battle_stats.gd` 的 `BattleStats` 纯函数、目标选择拆 `sim/battle_targets.gd` 的 `BattleTargets`、伤害结算管线拆 `sim/battle_damage.gd` 的 `BattleDamage`（`apply_damage`/`prepare_incoming`/`deal_direct(host, …)`，host 为 Battle 实例动态读 `_skills`/`_habits`/`_combos`/`_stats`/`_beat`/`_faint_serial`/`_link_round_up` 并调 `host._emit`/`host._is_front`/`host._find_tail_guard`/`host._tail_guard_absorb_times`/`host._notify_wets`/`host._spill_bath`/`host._on_ally_hurt`，不反向引用 Battle），battle 保留同名薄委托 `_apply_damage` / `_prepare_incoming` / `_deal_direct`（`Callable(self, "_deal_direct")` 接线不变）与 `_select_*` / `_set_focus` / `_is_front` / `_other_side` / `combatant_stats`，外部调用路径与 RNG 顺序不变）
- `sim/run_memory.gd` 一局记忆（446 行；创可贴 / 小情绪 / 并肩绒球 / 商店事件带到下场的效果；开场饰品·事件道具激活块拆 `sim/item_activations.gd` 的 `ItemActivations`：`activate_opening_item`/`activate_dried_fish`/`activate_park_bench`/`activate_morning_fan`/`activate_yarn_ball`/`_yarn_forward_target`/`activate_warm_pad`/`_adjacent_slots_for`(host, …)，全 static、host 为 RunMemory 实例，runtime 保留同名薄委托，不改规则语义 / RNG 顺序）
- `sim/run_loop.gd` 冒险环（商店 / 上阵 / 战斗 / 结算；866 行；升星合成块拆 `sim/run_merge.gd` 的 `RunMerge.merge_once(host)`（全 static、host 为 RunLoop 实例、`MAX_STAR := 3` 独立声明、保留 `_merge_once` 同名薄委托）；商店 / 买卖 / 上阵 / 召回 / 挪位 / 交换 / 合成入口块拆 `sim/run_shop_actions.gd` 的 `RunShopActions`：`buy_shop_slot`/`reroll_shop`/`place_from_bench`/`auto_place_best`/`sell_field`/`sell_bench`/`sell_price_for`/`refund_for`/`recall_field_to_bench`/`move_field`/`swap_field`/`editable_distinct_slots`/`try_merge`/`equip_bench_loose_item`/`is_loose_item`(host, …)，全 static、host 为 RunLoop 实例、独立声明 `PHASE_SHOP`/`PHASE_LINEUP` 枚举值，runtime 保留同名薄委托，不新增 public 方法，不改规则语义 / RNG 顺序）
- `sim/stage_tables.gd` 关卡数值表（按回合敌阵 / 权重 / 关长度 / 经济覆盖）
- `sim/stage_schema.gd` 关卡数据唯一校验器（stage / leader / roster / combo 引用）
- `sim/roster_catalog.gd` 池子表（`data/roster/*.json`）读取（走 `GameAssets.json`，改盘后显式 `GameAssets.clear_cache()`）

目录内已有文件（catalog、economy、board、combatant 等）继续承担对应职责；新规则优先扩展这些公开接口与 `data/`，不要复制一套并行实现。

## 已锁定契约

不要自行改范围。换引擎或改下列规则，需用户拍板或策划先改约定。

- **引擎**：Godot 4（仓库与 CI 按 4.7+ / 4.7.2）。换引擎需用户拍板。
- **棋盘**：五格前 2 后 3；出手顺序前左 → 前右 → 后左 → 后中 → 后右；布阵敌上玩下。
- **中排**：数据里 `preferred_row` 的 `mid` 表示策划「中」位职能，棋盘仍是前 2 后 3，不是第三排。
- **商店事件门槛**：有待处理事件时，须先接受或跳过才能「开始本回合」开战（商店主 CTA 空场时是一键上阵，有棋后变开始本回合；旧 LINEUP 中间页已取消，view 落到 LINEUP 会收回商店）。
- **开战**：场上至少 1 只。
- **回商店保留阵型**：从上阵回商店，已摆阵容保留。
- **手势**：上阵统一「先点再点」（备战→空位上阵、场上移动/换位/撤回、顶替）。
- **美术**：扁平矢量、**无描边**、纯平色；棋子 512 合成 + 部件拆件（`art/units_flat/`，`parts.json`），UI 规范 `docs/design/flat-ui-spec.md` + `data/ui/theme.json`；棋子精灵不透明、卡片/格位/图标不描边。旧像素 64×64（`art/units/`）只作无扁平图时的兜底，不是当前契约。
- **正式名**（旧 6 只，勿改）：呼噜棉棉、负鼠翻车、仓鼠腮帮、柯基摇摇、水獭毛巾、麻雀合唱；哲学首批 6 只：柴犬叹气、乌鳢护崽、水豚随波、狐狸眼红、猫头鹰歪头、鲸鱼浮浮。
- **商店池 24 只**（`data/roster/pool_24.json`，`RunLoop.lean_unit_ids()` 读表）：旧 6 只 + 处世哲学三批各 6 只（首批 柴犬叹气、乌鳢护崽、水豚随波、狐狸眼红、猫头鹰歪头、鲸鱼浮浮；第二批 河狸卷王、浣熊端水、黄鼠狼讨债、福气猪、海豚渡水、鼹鼠迷糊；第三批 松鼠攒攒、小马失蹄、鸵鸟埋头、獾獾硬撑、画蛇添足、蜗牛慢慢），稀有度 12/8/4；其余 18 只旧数据没立绘、技能未实装，连同第三批未入池 6 只名单进 `data/roster/reserve.json`，不进池。价格按 `data/balance/economy.json` 的 `rarity_price`（1/2/3 金），稀有度权重逐回合在 `data/stages/runs/stage_1.json` 的 `rounds[].shop_weights`；关卡 6 回合 / 6 胜：敌阵 R1 只用旧 6 只，R2~R3 用旧 6 + 首批 6 只，R4~R6 混入二/三批，24 只池内棋子全部在敌阵出现；`stage_1` 覆盖 5 心。升星 2 合 1（`data/balance/economy.json` 的 `merge_copies: 2`，卖价倍率 `sell_refund_multiplier` 按成本重定）。
- **合入 `main`**：须用户本人明确同意。禁止直推 `main`。

已落地：存档与设置（`platform/save_store.gd` / `game_save.gd`）、新手引导、BGM、饰品 1 槽、事件 5 条全部启用（`stage_1` 每回合从 5 条里抽 1 条）、羁绊可见性（顶条/小标/详情/首次提示）。一局记忆（创可贴 / 小情绪 / 并肩绒球 / 货架冻结）已落 sim，不要再把创可贴当成只有文案。24 只商店池、关卡数据化与带队人「阶段」均已落地：见 `docs/design/m2-roster-stages-leaders.md`。

## 设计文档

- `docs/design/architecture-foundations.md`：底座分层与依赖规则、组件清单（GameAssets / GameScheduler / GameEvents / RngStreams / StageService / GameRouter+BaseScene）、复用规范、迁移清单与扩展点
- `docs/design/commercial-plan.md`：商业模式与 M1~M4
- `docs/design/philosophy-skills.md`：处世哲学技能线（3 羁绊 / 12 技能 / 三批 24 只）
- `docs/design/flat-ui-spec.md`：扁平矢量 UI 规范
- `docs/design/m2-roster-stages-leaders.md`：24 只稀有度比例、关卡数据化与批量复制、带队人阶段规划（已落地）

## 开发流程

1. 从 `main`（或任务指定基底）开功能分支，不要在 `main` 上直接提交。
2. 先写失败测试，确认失败原因正确，再写最小实现。
3. 跑目标测试，再跑全量 GUT 与 `scripts/lint.sh`。红的先修，再加范围。
4. 一个 PR 一件事。说明改了哪一层、测试如何证明、是否触及锁定契约或美术表。
5. 测试或 lint 失败不要合入。合 `main` 须用户本人明确同意。

权威玩法以策划页为准（见 README 参考），不要在实现里发明规则。与美术时序争议先走已验收动画表；需要改范围时先问总调度，不要自行改契约。

## 文案与字体

- 玩家可见的正式中文必须走项目 Theme 已打包的 CJK 字体（Noto Sans SC 等），经 `view/ui_theme.tres` 挂到项目（`gui/theme/custom`）。
- 字体文件放 `fonts/`。不要依赖操作系统字体回退来「看起来有字」。
- 不要用容易缺字形的特殊标点凑合（例如中点或生僻符号）。标签与按钮用完整可读的普通中文。
