extends SceneTree

## 视觉回归截屏（真渲染）：标题 / 带队人 / 商店 / 布阵 / 战斗 / 结算 六屏。
## 用法：
##   godot --path . -s scripts/visual_capture.gd -- --out=DIR [--only=title,shop]
## 必须真渲染（不能 --headless）；720×1560。
##
## 冻结动画相位：Engine.time_scale = 0 不够——实测 _process(delta) 的 delta 仍按真实时间走
## （9 帧累计 0.14s），星级光晕/待机帧会继续动，两次截图像素就不一样。
## 用 SceneTree.paused = true 把默认 PAUSABLE 的节点整个停掉（_process 不再被调），
## 渲染和布局照常，星晕停在 _age = 0；结算卡弹入 tween 也停住，再统一按终值定格。

const SCREENS := ["title", "leader", "shop", "lineup", "battle", "settle"]
## 标题页「今日挑战 · MM-DD」带系统日期：抽帧固定成这一天，golden 才能跨天稳定（改它 = 改 title golden）。
const VISUAL_CAPTURE_DATE := "2026-12-21"
const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")
const APP_SHELL_SCENE := preload("res://view/app_shell.tscn")

var _out_dir := ""
var _only: PackedStringArray = PackedStringArray()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	## 截图回归固定用内存存档：不读写真实 user://，也避免本机已有存档让标题页多出「继续上一局」。
	SaveStore.set_shared(MemorySaveStore.new())
	DailyChallenge.override_today(VISUAL_CAPTURE_DATE)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
		elif arg.begins_with("--only="):
			_only = arg.substr("--only=".length()).split(",")
	if _out_dir == "":
		push_error("缺少 --out=DIR")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	## 1080p 屏上普通窗口会被 macOS 夹到屏高（720×1560 → 441×956）：整个截屏期间保持无边框窗口。
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.size = Vector2i(720, 1560)
	Engine.time_scale = 0.0
	paused = true
	for screen in SCREENS:
		if _only.size() > 0 and not _only.has(screen):
			continue
		await _capture(screen)
	quit(0)


func _capture(screen: String) -> void:
	match screen:
		"title", "leader":
			await _capture_shell(screen)
		_:
			await _capture_run(screen)


func _shot(control: Control, screen: String) -> void:
	for _i in 8:
		await process_frame
	var img: Image = control.get_viewport().get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % screen)
		return
	var path := "%s/%s.png" % [_out_dir, screen]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _capture_shell(screen: String) -> void:
	var shell: Control = APP_SHELL_SCENE.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await process_frame
	if screen == "leader":
		shell._show_leader()
	await _shot(shell, screen)
	shell.queue_free()
	await process_frame


func _new_demo() -> Control:
	var demo: Control = RUN_DEMO_SCENE.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	return demo


func _skip_shop_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()


func _free_final_settle_frame(demo: Control) -> void:
	## 结算卡弹入 tween 的终值定格（与 capture_run_demo_phases.gd 同一套）。
	for tw in get_processed_tweens():
		tw.kill()
	var card: Control = demo._settle_card
	card.scale = Vector2.ONE
	card.modulate = Color(1, 1, 1, 1)
	var title: Control = demo._settle_title
	title.scale = Vector2.ONE
	## 掉心衰减动画也定格到最终显示（暂停树里 _process 不走，别拍到半拍的闪白抖动）。
	demo._hud_bar.finish_heart_decay()


func _capture_run(screen: String) -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	match screen:
		"shop":
			## 商店常规可操作态：事件已处理 + 空场但有备战棋 → 主 CTA 是「一键上阵」（实心焦糖橙）。
			_skip_shop_event(run)
			run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
			demo._refresh_phase()
		"lineup":
			## LINEUP 中间页已取消：这格继续覆盖「已上阵、等待开战」状态 ——
			## 商店页棋盘有棋子、主 CTA 变成「开始本回合」，而不是删掉这屏视觉覆盖。
			_skip_shop_event(run)
			run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
			run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 2})
			run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
			demo._refresh_phase()
		"battle":
			_skip_shop_event(run)
			run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
			run.debug("add_bench", {"unit_id": "snore_cotton", "star": 2})
			run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
			run.go_to_lineup()
			run.begin_battle()
			demo._refresh_phase()
		"settle":
			_skip_shop_event(run)
			var lineup := [
				["otter_towel", Board.Slot.FRONT_LEFT],
				["snore_cotton", Board.Slot.FRONT_RIGHT],
				["hamster_cheek", Board.Slot.BACK_MIDDLE],
				["sparrow_chorus", Board.Slot.BACK_RIGHT],
			]
			for entry in lineup:
				run.debug("add_bench", {"unit_id": str(entry[0]), "star": 1})
			for i in lineup.size():
				run.place_from_bench(0, int(lineup[i][1]))
			run.go_to_lineup()
			run.begin_battle()
			## 真打完这一场（固定对局，无随机），结算屏同时覆盖「本场之最」称号条。
			var guard := 0
			while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE and guard < 300:
				run.step_battle()
				guard += 1
			demo._refresh_phase()
			_free_final_settle_frame(demo)
	## 画面回归只拍稳态：局中叙事节拍短条是 2.8s 临时浮条，拍前收掉（它由 capture_story_beats.gd 单独抽帧）。
	if demo._story_beat_toast != null:
		demo._story_beat_toast.clear()
	await _shot(demo, screen)
	demo.queue_free()
	await process_frame
