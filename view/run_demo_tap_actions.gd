class_name RunDemoTapActions
extends RefCounted

## 棋盘 / 备战席 点击、长按入口与开战入口（原样从 view/run_demo.gd 迁出，行为零变化）：
##   enemy_slot_pressed / player_board_pressed / board_slot_pressed
##   enemy_slot_long_press / player_slot_long_press / board_slot_long_press
##   start_fight（原 _on_fight）
## 全部以 demo(Node) 直写既有字段并调 demo 的既有方法（_clear_selection / _refresh_phase /
## _append_log / _toast_show / _skill_info …）；run_demo.gd 里的 `_on_*`/`_on_fight` 只留一行委托。
## 信号接线与测试直调路径（demo._on_fight() / demo._on_board_slot_long_press(…) 等）不变。


static func enemy_slot_pressed(_demo: Node, _slot: int) -> void:
	## 短按敌方棋子：不能选中也不能动布阵，什么都不做（只读详情走长按）。
	pass


static func player_board_pressed(demo: Node, slot: int) -> void:
	RunDemoShopActions.player_slot_pressed(demo, slot)


static func board_slot_pressed(demo: Node, is_player: bool, slot: int) -> void:
	## 短按语义入口（测试与截图脚本可直接调）；正式点击走上面两个入口。
	if is_player:
		player_board_pressed(demo, slot)
	else:
		enemy_slot_pressed(demo, slot)


static func enemy_slot_long_press(demo: Node, slot: int) -> void:
	board_slot_long_press(demo, false, slot)


static func player_slot_long_press(demo: Node, slot: int) -> void:
	board_slot_long_press(demo, true, slot)


static func board_slot_long_press(demo: Node, is_player: bool, slot: int) -> void:
	## 长按棋盘格 = 开只读详情，不改选中、不落子。
	if demo._skill_info != null:
		demo._skill_info.open_slot_detail(is_player, slot)


static func start_fight(demo: Node) -> void:
	## 商店 / 测试入口的开战：不再停 LINEUP 页，一步进 BATTLE。
	if int(demo._run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
		if not RunDemoShopView.has_field_unit(demo._run):
			demo._toast_show(RunPhaseChrome.empty_field_fight_hint())
			return
		if not demo._run.go_to_lineup():
			return
	if not demo._run.can_begin_battle():
		demo._toast_show(RunPhaseChrome.empty_field_fight_hint())
		return
	if not demo._run.begin_battle():
		demo._toast_show(RunPhaseChrome.empty_field_fight_hint())
		return
	demo._pre_battle_field = LineupCards.snapshot_field(demo._run)
	demo._clear_selection()
	demo._event_cursor = 0
	demo._highlight.clear()
	demo._status_overlay.clear()
	demo._bubble_text.clear()
	demo._float_text.clear()
	demo._fx.clear()
	demo._playback.cancel_cast()
	demo._vfx.stop_shake()
	demo._fx.bind_battle(demo._run.battle())
	demo._refresh_phase()
	demo._append_log(I18n.t("battle.oplog.battle_start"))
