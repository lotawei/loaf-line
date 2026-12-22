extends GutTest

## 帧循环 / 键盘 / 安全区 / HUD 置顶 / 叙事节拍接线拆到 view/run_demo_frame_glue.gd 后的契约：
## 手动调 demo._process(dt) 在 BATTLE 相位步进 / 暂停冻结；键盘 1/2/3 倍速同步 UnitMotion、
## P 仅 BATTLE 切暂停、F1 日志、M 静音；安全区覆写进 canvas；HUD 置顶重排；叙事节拍短条
## 与解锁短条行为同迁出前；run_demo 委托与外部字段契约不变。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	Sfx.muted = false
	StoryCopy.reset()
	UnitMotion.speed_scale = 1.0


func after_each() -> void:
	Sfx.muted = false
	UnitMotion.speed_scale = 1.0


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	return demo


func _skip_event(demo: Node) -> void:
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	demo._refresh_phase()


func _enter_battle() -> Node:
	var demo := await _demo()
	demo.set_process(false)
	_skip_event(demo)
	var run: RunLoop = demo._run
	assert_true(
		bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true}))
	)
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	demo._refresh_phase()
	demo._on_fight()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "应进 BATTLE")
	await get_tree().process_frame
	return demo


func _key(keycode: Key, echo: bool = false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	ev.echo = echo
	return ev


func test_process_advances_battle_beat_and_pause_freezes() -> void:
	var demo := await _enter_battle()
	demo._speed = 1.0
	demo._beat_timer = 0.0
	demo._playing = true
	demo._paused = true
	demo._process(0.5)
	assert_eq(demo._beat_timer, 0.0, "暂停时帧循环不推进拍计时")
	demo._paused = false
	demo._process(0.2)
	assert_almost_eq(demo._beat_timer, 0.2, 0.0001, "恢复后按 ×1 推进拍计时")
	## 浮字 ttl 也由帧循环 tick（RunDemoBattleFeed.tick_bubbles）
	demo._float_text["0:0"] = "9"
	demo._float_ttl["0:0"] = 0.1
	demo._process(0.2)
	assert_false(demo._float_text.has("0:0"), "帧循环推进浮字 ttl 到点清除")
	## 静态入口与 demo._process 等价
	var before: float = demo._beat_timer
	RunDemoFrameGlue.process(demo, 0.1)
	assert_almost_eq(demo._beat_timer, before + 0.1, 0.0001, "RunDemoFrameGlue.process 直调等价")
	demo._set_speed(1.0)


func test_keyboard_speed_pause_log_and_mute() -> void:
	var demo := await _enter_battle()
	demo._unhandled_input(_key(KEY_2))
	assert_eq(demo._speed, 2.0, "KEY_2 → ×2")
	assert_eq(UnitMotion.speed_scale, 2.0, "UnitMotion 同步倍速")
	assert_eq(demo._btn_speed.text, "×2")
	demo._unhandled_input(_key(KEY_3))
	assert_eq(demo._speed, 3.0, "KEY_3 → ×3")
	assert_eq(UnitMotion.speed_scale, 3.0)
	demo._unhandled_input(_key(KEY_3, true))
	assert_eq(demo._speed, 3.0, "echo 事件忽略")
	demo._unhandled_input(_key(KEY_1))
	assert_eq(demo._speed, 1.0, "KEY_1 → ×1")
	assert_eq(UnitMotion.speed_scale, 1.0)
	## F1 切日志开关
	var log_before: bool = demo._log_enabled
	demo._unhandled_input(_key(KEY_F1))
	assert_ne(demo._log_enabled, log_before, "F1 切日志开关")
	demo._unhandled_input(_key(KEY_F1))
	assert_eq(demo._log_enabled, log_before, "再按 F1 切回")
	## M 切静音
	var muted_before: bool = Sfx.muted
	demo._unhandled_input(_key(KEY_M))
	assert_ne(Sfx.muted, muted_before, "M 切静音")
	## P 仅 BATTLE 相位切暂停
	assert_false(demo._paused, "前提：未暂停")
	demo._unhandled_input(_key(KEY_P))
	assert_true(demo._paused, "BATTLE 相位 P 切暂停")
	assert_true(demo._pause_card.visible, "暂停弹卡出现")
	## 商店相位 P 不进入暂停
	var shop_demo := await _demo()
	shop_demo.set_process(false)
	shop_demo._unhandled_input(_key(KEY_P))
	assert_false(shop_demo._paused, "商店相位 P 无操作")
	assert_false(shop_demo._pause_card.visible, "商店相位不弹暂停卡")
	## 按钮入口 _on_speed_pressed 仍按 ×1→×2→×3→×1 循环
	shop_demo._set_speed(1.0)
	shop_demo._on_speed_pressed()
	assert_eq(shop_demo._speed, 2.0, "倍速按钮 1→2")
	shop_demo._on_speed_pressed()
	assert_eq(shop_demo._speed, 3.0, "倍速按钮 2→3")
	shop_demo._on_speed_pressed()
	assert_eq(shop_demo._speed, 1.0, "倍速按钮 3→1")


func test_apply_safe_insets_override_and_default() -> void:
	var demo := await _demo()
	var insets := {"top": 44.0, "bottom": 34.0, "left": 12.0, "right": 8.0}
	demo._apply_safe_insets(insets)
	var got: Dictionary = demo._canvas.safe_insets()
	assert_almost_eq(float(got["top"]), 44.0, 0.001, "覆写 top 进 canvas")
	assert_almost_eq(float(got["bottom"]), 34.0, 0.001, "覆写 bottom 进 canvas")
	assert_almost_eq(float(got["left"]), 12.0, 0.001, "覆写 left 进 canvas")
	assert_almost_eq(float(got["right"]), 8.0, 0.001, "覆写 right 进 canvas")
	RunDemoFrameGlue.apply_safe_insets(demo, {"top": 10.0})
	got = demo._canvas.safe_insets()
	assert_almost_eq(float(got["top"]), 10.0, 0.001, "静态入口直调等价")
	assert_almost_eq(float(got["bottom"]), 0.0, 0.001, "缺键按 0")
	## 不传覆写时走当前真实安全区
	demo._apply_safe_insets()
	got = demo._canvas.safe_insets()
	var current: Dictionary = DisplayLayout.current_insets()
	assert_almost_eq(
		float(got["top"]), maxf(float(current.get("top", 0.0)), 0.0), 0.001, "缺省走 DisplayLayout"
	)


func test_hud_kept_on_top_and_queue_deferred() -> void:
	var demo := await _demo()
	var canvas: Control = demo._canvas
	var hud: Control = demo._hud_layer
	var last: int = canvas.get_child_count() - 1
	assert_eq(hud.get_index(), last, "初始 HUD 在画布最上层")
	canvas.move_child(hud, 0)
	assert_ne(hud.get_index(), last, "前提：HUD 被挪走后不在最上层")
	demo._keep_hud_on_top()
	assert_eq(hud.get_index(), last, "keep_hud_on_top 把 HUD 挪回最上层")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(demo._hud_raise_queued, "空闲帧执行后标记复位")
	## 延迟入口：child_order_changed 入队置标记，重复调用不重复排队，空闲帧后 HUD 回顶层
	canvas.move_child(hud, 0)
	assert_true(demo._hud_raise_queued, "画布子节点顺序变化触发入队")
	demo._queue_keep_hud_on_top()
	assert_true(demo._hud_raise_queued, "重复入队不报错")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(demo._hud_raise_queued, "空闲帧执行后标记复位")
	assert_eq(hud.get_index(), last, "画布子节点顺序变化后 HUD 自动置顶")


func test_story_beats_sync_and_top_y_match_previous_behavior() -> void:
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	assert_not_null(toast, "叙事节拍短条仍在")
	assert_true(toast.is_active(), "新开一局第 1 回合出节拍")
	var want := str(StoryCopy.beats()["round_open"]["1"]["line"])
	assert_eq(toast.current_text(), want, "第 1 回合节拍文案")
	## 顶部 y：商店相位压在羁绊条下沿 + 2，羁绊横幅在播再下移 72
	var synth_rect_end: float = SynergyBar.SHOP_RECT.end.y
	var raw_top: float = demo._story_beat_top_y()
	var want_top: float = synth_rect_end + 2.0
	if demo._synergy_bar.is_banner_active():
		want_top += 72.0
	assert_almost_eq(raw_top, want_top, 0.01, "商店相位短条 y")
	assert_almost_eq(RunDemoFrameGlue.story_beat_top_y(demo), raw_top, 0.001, "静态入口直调等价")
	toast.clear()
	demo._refresh_phase()
	assert_false(toast.is_active(), "同回合再刷新不重播")
	RunDemoFrameGlue.sync_story_beats(demo)
	assert_false(toast.is_active(), "直调 _sync_story_beats 同样不重播")
	## 非商店相位（BATTLE）改用 LINEUP 羁绊条下沿
	var run: RunLoop = demo._run
	_skip_event(demo)
	assert_true(
		bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true}))
	)
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	demo._on_fight()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "应进 BATTLE")
	want_top = SynergyBar.LINEUP_RECT.end.y + 2.0
	if demo._synergy_bar.is_banner_active():
		want_top += 72.0
	assert_almost_eq(demo._story_beat_top_y(), want_top, 0.01, "非商店相位短条 y 走 LINEUP_RECT")


func test_queue_unlock_toasts_shows_entry_and_skips_unknown() -> void:
	var demo := await _demo()
	var toast: StoryBeatToast = demo._story_beat_toast
	toast.clear()
	var entry := UnlockTable.entry("first_clear")
	assert_false(entry.is_empty(), "前提：手记条目 first_clear 存在")
	demo.queue_unlock_toasts(["first_clear", "no_such_unlock"])
	assert_true(toast.is_active(), "解锁短条出现")
	assert_eq(toast.current_key(), "unlock:first_clear", "短条 key 带解锁条目 id")
	assert_eq(toast.current_speaker(), I18n.t("story.unlock_speaker"), "说话人走文案表")
	assert_true(
		toast.current_text().contains(str(entry.get("title", ""))),
		"含条目标题：%s" % toast.current_text()
	)
	assert_eq(toast.pending_count(), 0, "未知 id 被跳过不进队列")
	toast.clear()
	RunDemoFrameGlue.queue_unlock_toasts(demo, ["first_clear"])
	assert_true(toast.is_active(), "静态入口直调同样出短条")
	assert_eq(toast.current_key(), "unlock:first_clear")
	toast.clear()


func test_run_demo_delegates_and_external_field_contract() -> void:
	var demo := await _demo()
	for method in [
		"_process",
		"_unhandled_input",
		"_apply_safe_insets",
		"_queue_keep_hud_on_top",
		"_keep_hud_on_top",
		"_refresh_phase",
		"_sync_story_beats",
		"queue_unlock_toasts",
		"_story_beat_top_y",
		"_on_speed_pressed",
		"_set_speed",
	]:
		assert_true(demo.has_method(method), "run_demo 委托入口仍在：%s" % method)
	for field in [
		"_canvas",
		"_hud_layer",
		"_hud_raise_queued",
		"_synergy_bar",
		"_story_beats",
		"_story_beat_toast",
		"_speed",
		"_beat_timer",
		"_playing",
		"_paused",
		"_float_text",
		"_float_ttl",
		"_bubble_text",
		"_bubble_ttl",
	]:
		assert_true(field in demo, "外部字段契约仍在：%s" % field)
	assert_true(demo._idle_textures.size() > 0, "待机卡立绘缓存仍由 LineupCards.idle_texture_cache 建立")
	assert_true(demo._story_beats != null and demo._story_beat_toast != null)
	## 静态类 5 个接线入口全在
	var scr: Script = load("res://view/run_demo_frame_glue.gd")
	var names: Array = []
	for m in scr.get_script_method_list():
		names.append(str(m.get("name", "")))
	for fn in [
		"process",
		"unhandled_input",
		"apply_safe_insets",
		"queue_keep_hud_on_top",
		"keep_hud_on_top",
		"refresh_phase",
		"sync_story_beats",
		"queue_unlock_toasts",
		"story_beat_top_y",
		"on_speed_pressed",
		"set_speed",
	]:
		assert_true(names.has(fn), "RunDemoFrameGlue.%s 存在" % fn)
