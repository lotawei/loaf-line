extends SceneTree

## 多语言界面真渲染抽帧 + 文本溢出扫描（队列 `i18n-en-us-layout`）。
## 用法：
##   godot --path . -s scripts/capture_i18n_en_us.gd -- --out=DIR [--locale=en_US]
## 必须真渲染（不能 --headless）；720×1560 1:1（content_scale_mode = DISABLED）。
## 覆盖屏：title / settings / leader / stage_select / collection_{units,items,habits,journal}
##        / profile / shop / shop_skill_info / battle / settle。
## 每屏同时跑一次 `_scan_overflow()`：可见控件实际尺寸小于最小尺寸、或文本宽度超出自身矩形、
## 或控件越出 720×1560 视口，打印 `[overflow] screen | node | ...`。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const APP_SHELL := preload("res://view/app_shell.tscn")
const COLLECTION_SCENE := "res://view/collection.tscn"
const PROFILE_SCENE := preload("res://view/profile.tscn")
const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")
const CAPTURE_DATE := "2026-12-21"

var _out_dir := ""
var _locale := "en_US"
var _overflow_total := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	DailyChallenge.override_today(CAPTURE_DATE)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
		elif arg.begins_with("--locale="):
			_locale = arg.substr("--locale=".length())
	if _out_dir == "":
		push_error("缺少 --out=DIR")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	CaptureWindow.configure(root, Vector2i(720, 1560))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	Engine.time_scale = 0.0
	paused = true
	GameSave.new().set_locale(_locale)
	if not I18n.set_locale(_locale):
		push_error("locale 不可用: %s" % _locale)
		quit(1)
		return
	await _capture_shell_screens()
	await _capture_collection()
	await _capture_profile()
	await _capture_shop()
	await _capture_battle()
	await _capture_settle()
	print("[i18n-capture] locale=", _locale, " overflow_total=", _overflow_total)
	quit(0)


func _shot(node_name: String, screen: String) -> void:
	for _i in 10:
		await process_frame
	_scan_overflow(screen, root)
	var img: Image = root.get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % screen)
		return
	var path := "%s/%s_%s.png" % [_out_dir, _locale, screen]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _capture_shell_screens() -> void:
	var shell: Control = APP_SHELL.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await process_frame
	await _shot("shell", "title")
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await process_frame
	await _shot("shell", "settings")
	(shell.find_child("BtnSettingsBack", true, false) as Button).pressed.emit()
	await process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await process_frame
	await _shot("shell", "leader")
	(shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	await _shot("shell", "stage_select")
	shell.queue_free()
	await process_frame


func _capture_collection() -> void:
	var page: Control = (load(COLLECTION_SCENE) as PackedScene).instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	await process_frame
	await _shot("collection", "collection_units")
	for tab in ["items", "habits", "journal"]:
		var btn := page.find_child("BtnTab_%s" % tab, true, false) as Button
		if btn != null:
			btn.pressed.emit()
			await _shot("collection", "collection_%s" % tab)
	page.queue_free()
	await process_frame


func _capture_profile() -> void:
	## 示例 meta：让三张纸卡显示真实数值（两位数），同时扫 en_US 标签宽度。
	GameSave.new().save_meta(
		{
			"runs_cleared": 4,
			"runs_lost": 2,
			"runs_started": 7,
			"best_round": 5,
			"daily_best":
			{
				CAPTURE_DATE: {"cleared": true, "rounds": 6},
			},
			"unlocks": [],
		}
	)
	var page: Control = PROFILE_SCENE.instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	await process_frame
	await _shot("profile", "profile")
	page.queue_free()
	await process_frame


func _new_demo() -> Control:
	var demo: Control = RUN_DEMO_SCENE.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	return demo


func _capture_shop() -> void:
	var demo: Control = await _new_demo()
	var run: RunLoop = demo._run
	## 第 1 回合带事件：保留事件带（Event · name: summary + Accept 1G / Skip）看英文事件条。
	demo._refresh_phase()
	await _shot("demo", "shop")
	var idx := _ensure_offer(demo, "hamster_cheek")
	await process_frame
	var live := _live_shop(demo)
	if idx >= 0 and idx < live.size():
		var chip := (live[idx] as Button).get_node_or_null("InfoChip") as Button
		if chip != null:
			chip.pressed.emit()
			await _shot("demo", "shop_skill_info")
	demo.queue_free()
	await process_frame


func _capture_battle() -> void:
	var demo: Control = await _new_demo()
	demo._log_enabled = true
	var run: RunLoop = demo._run
	_skip_shop_event(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 2})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.go_to_lineup()
	run.begin_battle()
	demo._playing = false
	## 只走两拍：保持 BATTLE 相（打满会进 SETTLE，战斗日志卡在结算相隐藏）。
	for _i in 2:
		if int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
			run.step_battle()
	demo._refresh_phase()
	## 战斗日志（战斗相可见）：填几条真实模板的英文日志，验证 704×62 日志卡内排版。
	_append_feed_for_capture(demo)
	await _shot("demo", "battle")
	demo.queue_free()
	await process_frame


func _append_feed_for_capture(demo: Control) -> void:
	demo._append_log(I18n.t("battle.oplog.battle_start"))
	var otter := I18n.content_text("units", "otter_towel", "name", "Otter Towel")
	var wet := I18n.content_text("skills", "wet_towel", "name", "Wet Towel")
	demo._append_log(I18n.t("battle.feed.skill", {"name": otter, "skill": wet}))
	demo._append_log(I18n.t("battle.feed.hit", {"name": "Mole Blur", "amount": 3}))
	demo._append_log(
		I18n.t(
			"battle.feed.status_applied",
			{"name": "Mole Blur", "status": I18n.t("battle.status.wet")}
		)
	)


func _capture_settle() -> void:
	var demo: Control = await _new_demo()
	var run: RunLoop = demo._run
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
	var guard := 0
	while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE and guard < 300:
		run.step_battle()
		guard += 1
	demo._refresh_phase()
	for tw in get_processed_tweens():
		tw.kill()
	var card: Control = demo._settle_card
	card.scale = Vector2.ONE
	card.modulate = Color(1, 1, 1, 1)
	var title: Control = demo._settle_title
	title.scale = Vector2.ONE
	demo._hud_bar.finish_heart_decay()
	if demo._story_beat_toast != null:
		demo._story_beat_toast.clear()
	await _shot("demo", "settle")
	demo.queue_free()
	await process_frame


func _skip_shop_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()


func _live_shop(demo: Control) -> Array:
	var out: Array = []
	for c in demo._shop_row.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _ensure_offer(demo: Control, unit_id: String) -> int:
	var run: RunLoop = demo._run
	var offers: Array = run.shop_offers()
	for i in offers.size():
		var o: Dictionary = offers[i]
		if str(o.get("unit_id", "")) == unit_id and not bool(o.get("sold", false)):
			return i
	run._shop[0] = {
		"unit_id": unit_id,
		"item_id": "",
		"name": str(demo._catalog.get_unit(unit_id).get("name", unit_id)),
		"price": 1,
		"sold": false,
		"frozen": false,
	}
	demo._refresh_phase()
	return 0


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev


func _scan_overflow(screen: String, node: Node) -> void:
	if node is Control:
		var c := node as Control
		if not c.is_visible_in_tree():
			return
		var label := _node_label(c)
		var min_size := c.get_combined_minimum_size()
		if min_size.x > c.size.x + 1.5 or min_size.y > c.size.y + 1.5:
			_report(
				screen,
				label,
				"min %.1fx%.1f > size %.1fx%.1f" % [min_size.x, min_size.y, c.size.x, c.size.y]
			)
		if not _inside_scroll(c):
			var rect := c.get_global_rect()
			if (
				rect.position.x < -1.0
				or rect.position.y < -1.0
				or rect.end.x > 721.0
				or rect.end.y > 1561.0
			):
				_report(screen, label, "out of viewport rect=%s" % str(rect))
		if c is Label:
			var l := c as Label
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.text != "" and not l.clip_text:
				var font := l.get_theme_font("font")
				var fs := l.get_theme_font_size("font_size")
				if font != null and not _inside_scroll(c):
					var tw := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
					if tw > l.size.x + 1.5:
						_report(
							screen,
							label,
							"label text %.1f > rect %.1f (%s)" % [tw, l.size.x, l.text.left(48)]
						)
	for child in node.get_children():
		_scan_overflow(screen, child)


func _inside_scroll(c: Control) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _node_label(c: Control) -> String:
	var parent_path := ""
	if c.get_parent() != null:
		parent_path = str(c.get_parent().name)
	return "%s(%s)@%s" % [c.name, c.get_class(), parent_path]


func _report(screen: String, label: String, detail: String) -> void:
	_overflow_total += 1
	print("[overflow] %s | %s | %s" % [screen, label, detail])
