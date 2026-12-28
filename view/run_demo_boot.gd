class_name RunDemoBoot
extends RefCounted

## run_demo 的 `_ready` 初始化接线（原样从 view/run_demo.gd 迁出，行为零变化）：
##   catalog → run → save_bridge.setup → hooks/feedback/shell → apply_settings
##   → sfx → copy/shop_view/playback/phase/battle_exit → vfx → idle_textures
##   → _build_ui → synergy_bar → viewport.size_changed → skill_info → top_menu
##   → tutorial → canvas.child_order_changed → _keep_hud_on_top
##   → daily_date → save_bridge.start_or_resume
## 全部以 demo(Node) 直写既有字段并调 demo 既有方法；run_demo._ready 只留一行委托，
## 生命周期回调与测试/抽帧直调路径不变。

## 战斗相位「退出战斗」入口与确认弹层；逻辑在 view/battle_exit.gd
const BATTLE_EXIT_SCRIPT := preload("res://view/battle_exit.gd")


static func boot(demo: Node) -> void:
	demo._catalog = UnitCatalog.new()
	demo._catalog.load_all()
	demo._run = RunLoop.new(demo._catalog)
	demo._save_bridge = RunSaveBridge.new()
	demo._save_bridge.setup(demo)
	demo._hooks = AnimHooks.new()
	demo._feedback = FeedbackScheduler.new()
	demo._shell = IosShell.new()
	demo._save_bridge.apply_settings()
	demo._sfx = Sfx.new()
	demo.add_child(demo._sfx)
	demo._copy = RunDemoCopy.new()
	demo._copy.setup(demo)
	demo._shop_view = RunDemoShopView.new()
	demo._shop_view.setup(demo)
	demo._playback = RunDemoBattlePlayback.new()
	demo._playback.setup(demo)
	demo._phase = RunDemoPhase.new()
	demo._phase.setup(demo)
	demo._battle_exit = BATTLE_EXIT_SCRIPT.new()
	demo._battle_exit.setup(demo)
	demo._vfx.panel_provider = Callable(demo._playback, "side_slot_panel")
	demo.add_child(demo._vfx)
	demo._idle_textures = LineupCards.idle_texture_cache()
	demo._build_ui()
	demo._synergy_bar = SynergyBar.new()
	demo._synergy_bar.setup(demo._root, demo._catalog)
	demo._battle_synergy = BattleSynergyStrip.new()
	demo._battle_synergy.setup(demo._root, demo._catalog)
	## 旋转 / 分屏 / 外接屏变化时，按新的真实安全区重算内缩。
	demo.get_viewport().size_changed.connect(demo._apply_safe_insets)
	demo._skill_info = RunDemoSkillInfo.new()
	demo._skill_info.setup(demo._canvas, demo)  ## 技能说明浮层，勿再堆进 run_demo.gd
	## 顶部菜单：圆形主按钮 + 环形散开的圆钮，整层压在 HUD / 弹层 / 技能说明之上；
	## 任何相位（商店/布阵/战斗/结算）都常驻可见。
	demo._top_menu = TopMenu.new()
	demo._top_menu.setup(demo)
	demo._top_menu.build(demo._hud_layer)
	demo._tutorial = TutorialOverlay.new()
	demo._tutorial.setup(demo)
	demo._hud_layer.add_child(demo._tutorial)
	demo._canvas.child_order_changed.connect(demo._queue_keep_hud_on_top)
	demo._keep_hud_on_top()
	demo._daily_date = demo.pending_daily_date
	demo._save_bridge.start_or_resume(demo.pending_resume_snapshot, demo.pending_leader_id)
