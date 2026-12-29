class_name RunDemoUiBuild
extends RefCounted

## run_demo 的 UI 构建（原样从 view/run_demo.gd:_build_ui 迁出，行为零变化）：
## 背景 / LogicalCanvas / 弹层 / HUD / 棋盘 / 商店木框 / 日志卡的顺序、节点名、
## 字段名与信号接线逐一保持原样，demo(Node) 直写既有字段。


static func build_ui(demo: Node) -> void:
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiArt.use_flat_filter(demo)
	UiArt.apply_theme_config(demo)
	## L0 背景层：森林底图铺满视口（cover，不拉伸变形），独立于战斗模块/画布缩放。
	var bg := UiArt.make_background()
	bg.name = "PaperBg"
	demo.add_child(bg)
	## L1 固定逻辑画布 720×1560：整体等比缩放并居中，内部全部逻辑像素定位。
	var canvas := LogicalCanvas.new()
	canvas.name = "LogicalCanvas"
	demo.add_child(canvas)
	demo._canvas = canvas
	var root := Control.new()
	root.name = "SafeRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.set_safe_insets(DisplayLayout.current_insets())
	demo._root = root

	## 结算/暂停弹层（压暗幕 + 居中弹卡）：实体在 view/run_demo_modals.gd
	(
		RunDemoModals
		. build(
			demo,
			canvas,
			{
				"on_settle": Callable(demo, "_on_settle_pressed"),
				"on_next_stage": Callable(demo, "_on_next_stage_pressed"),
				"on_back_to_title": Callable(demo, "_on_back_to_title"),
				"on_resume": RunDemoModals.resume_from_pause.bind(demo),
				"on_forfeit": RunDemoModals.forfeit_battle.bind(demo),
				"on_toast": Callable(demo, "_toast_show"),
			}
		)
	)

	## 顶部 HUD 单独一层：压在结算/暂停压暗层与弹卡之上，顶部信息在弹窗出现时也常驻可见、不被盖。
	var hud_layer := Control.new()
	hud_layer.name = "HudLayer"
	hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(hud_layer)
	hud_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	demo._hud_layer = hud_layer
	## 确认弹层放在 HUD 层最底下：遮罩盖住棋盘/商店，HUD 与顶部菜单按钮仍压在上面
	demo._battle_exit.build(hud_layer)
	demo._hud_bar = HudBar.new()
	demo._hud_bar.build(hud_layer)
	RunDemoLayout.place(demo._hud_bar, RunDemoLayout.HUD_RECT)
	demo._toast = ItemEquipToast.make()
	canvas.add_child(demo._toast)
	demo._story_beats = StoryBeats.new()
	demo._story_beat_toast = StoryBeatToast.make()
	canvas.add_child(demo._story_beat_toast)

	## —— 棋盘（商店 / 战斗共用）：自包含战斗模块，固定逻辑像素定位（见 ArenaBoard） ——
	var arena: Dictionary = (
		ArenaBoard
		. build(
			root,
			{
				"enemy_press": Callable(demo, "_on_enemy_slot_pressed"),
				"enemy_long_press": Callable(demo, "_on_enemy_slot_long_press"),
				"player_press": Callable(demo, "_on_player_board_pressed"),
				"player_long_press": Callable(demo, "_on_player_slot_long_press"),
			}
		)
	)
	demo._board_block = arena["root"]
	demo._enemy_slots = arena["enemy_slots"]
	demo._player_slots = arena["player_slots"]
	demo._enemy_wrap = arena["enemy_wrap"]
	demo._enemy_side_label = arena["enemy_label"]
	demo._player_side_label = arena["player_label"]
	## 技能横幅常驻在竞技场中缝：空场时显示 VS 回合胶囊，施放时炸开技能名
	demo._skill_stage = arena["skill_stage"]
	demo._skill_banner = SkillBanner.new()
	demo._skill_banner.build(demo._skill_stage, demo.SKILL_HOLD_SEC)

	## 商店整屏木框
	demo._shop_sheet = ShopSheet.new()
	(
		demo
		. _shop_sheet
		. build(
			root,
			{
				"on_reroll": Callable(demo, "_on_reroll"),
				"on_auto": Callable(demo, "_on_auto_place"),
				"on_sell": Callable(demo, "_on_sell"),
				"on_cta": Callable(demo, "_on_shop_cta"),
				"on_accept": Callable(demo, "_on_accept_event"),
				"on_skip": Callable(demo, "_on_skip_event"),
			}
		)
	)
	demo._shop_card = demo._shop_sheet.card
	demo._shop_panel = demo._shop_sheet.body
	demo._shop_row = demo._shop_sheet.offers_row
	demo._shop_actions = demo._shop_sheet.action_row
	demo._btn_sell = demo._shop_sheet.sell
	demo._btn_shop_cta = demo._shop_sheet.go
	demo._shop_bench_row = demo._shop_sheet.bench_row
	demo._event_card = demo._shop_sheet.event_panel
	demo._event_row = demo._shop_sheet.event_row
	demo._event_label = demo._shop_sheet.event_label
	demo._btn_accept_event = demo._shop_sheet.accept
	demo._btn_skip_event = demo._shop_sheet.skip
	RunDemoLayout.place(demo._shop_card, RunDemoLayout.SHOP_RECT)

	## 战斗日志卡 + 战斗底栏（暂停/倍速/日志）：实体在 view/run_demo_log_card.gd
	RunDemoLogCard.build(demo, root)

	## 结算卡 / 暂停卡已迁到 view/run_demo_modals.gd（RunDemoModals.build）
	demo._board_wrap = demo._board_block
