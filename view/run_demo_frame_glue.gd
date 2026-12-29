class_name RunDemoFrameGlue
extends RefCounted

## run_demo 的帧循环 / 键盘 / 安全区 / HUD 置顶 / 叙事节拍接线
## （原样从 view/run_demo.gd 迁出，行为零变化）：
##   process（原 _process）/ unhandled_input（原 _unhandled_input）
##   apply_safe_insets（原 _apply_safe_insets）
##   queue_keep_hud_on_top / keep_hud_on_top
##   sync_story_beats / queue_unlock_toasts / story_beat_top_y
##   on_speed_pressed / set_speed（原 _on_speed_pressed / _set_speed）
## 全部以 demo(Node) 直写既有字段并调 demo 既有方法；run_demo.gd 对应方法只留一行委托，
## 生命周期回调（_process / _unhandled_input）与测试直调路径不变。


static func process(demo: Node, delta: float) -> void:
	## 屏震：幅度递减曲线在 VfxImpact 里，这里只推进一次计时
	demo._vfx.tick_shake(delta)
	demo._skill_banner.tick(delta)
	demo._toast.tick(delta)
	demo._story_beat_toast.tick(delta)
	RunDemoBattleFeed.tick_bubbles(demo._bubble_text, demo._bubble_ttl, delta)
	RunDemoBattleFeed.tick_bubbles(demo._float_text, demo._float_ttl, delta)
	var phase := int(demo._run.snapshot()["phase"])
	if phase == RunLoop.Phase.BATTLE and demo._fx.advance(delta, demo._speed):
		demo._refresh_battle_cards()
	if phase != RunLoop.Phase.BATTLE:
		return
	if not demo._playing or demo._paused:
		return
	var dt: float = delta * demo._speed
	## 施法前摇 → strike：只推进表现层计时（sim 已经在拍首结算完，不在这里步进）。
	demo._playback.advance(dt, 1.0)
	demo._beat_timer += dt
	if not demo._playback.beat_ready(demo._beat_timer, demo.BEAT_INTERVAL_SEC):
		return
	demo._beat_timer = 0.0
	demo._playback.step_once()


static func unhandled_input(demo: Node, event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				set_speed(demo, 1.0)
			KEY_2:
				set_speed(demo, 2.0)
			KEY_3:
				set_speed(demo, 3.0)
			KEY_P:
				if int(demo._run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
					RunDemoModals.toggle_pause(demo)
			KEY_F1:
				demo._toggle_log()
			KEY_M:
				demo._save_bridge.toggle_sfx_muted()


static func on_speed_pressed(demo: Node) -> void:
	if demo._speed < 1.5:
		set_speed(demo, 2.0)
	elif demo._speed < 2.5:
		set_speed(demo, 3.0)
	else:
		set_speed(demo, 1.0)


static func set_speed(demo: Node, v: float) -> void:
	demo._speed = v
	## 五态代码动效跟战斗倍速同拍（×1/×2/×3 时呼吸/挤压/摊平一起加快）
	UnitMotion.speed_scale = v
	demo._btn_speed.text = "×%.0f" % demo._speed


static func apply_safe_insets(demo: Node, insets_override: Dictionary = {}) -> void:
	## 安全区只交给逻辑画布整体缩放/平移：画布内固定逻辑坐标（720×1560）一律不变。
	## 绝不 offset _root —— 那会把整屏内容推下刘海高度、底部操作栏被推出视口（真机整块消失）。
	if demo._canvas == null:
		return
	demo._canvas.set_safe_insets(
		insets_override if not insets_override.is_empty() else DisplayLayout.current_insets()
	)


static func queue_keep_hud_on_top(demo: Node) -> void:
	## child_order_changed 可能在父节点正在整理子节点时发出（技能说明 move_to_front），
	## 此时同步 move_child 会报「parent busy」，所以延迟到空闲再挪。
	if demo._hud_raise_queued:
		return
	demo._hud_raise_queued = true
	demo.call_deferred("_keep_hud_on_top")


static func keep_hud_on_top(demo: Node) -> void:
	## 顶部常驻：技能说明等浮层会 move_to_front，HUD 层每次都重新回到画布最上层。
	demo._hud_raise_queued = false
	if (
		demo._canvas == null
		or demo._hud_layer == null
		or demo._hud_layer.get_parent() != demo._canvas
	):
		return
	var last: int = demo._canvas.get_child_count() - 1
	if demo._hud_layer.get_index() != last:
		demo._canvas.move_child(demo._hud_layer, last)


static func refresh_phase(demo: Node) -> void:
	## run_demo._refresh_phase 原样迁出：四屏切换实体在 run_demo_phase.gd。
	demo._phase.refresh()
	demo._sync_story_beats()
	demo._save_bridge.save_breakpoint()


static func sync_story_beats(demo: Node) -> void:
	## 局中叙事节拍：只读 run 快照，播不挡操作的短条（文案在 data/story/beats.json）。
	## 放在 _phase.refresh() 之后，这样首次凑成羁绊横幅已在播时短条能自动避让。
	if demo._story_beats == null or demo._story_beat_toast == null:
		return
	var phase := int(demo._run.snapshot()["phase"])
	var won := bool(demo._run.settle_info().get("won", false))
	for beat in demo._story_beats.on_phase(demo._run, phase, demo._catalog, won):
		demo._story_beat_toast.show_beat(beat, story_beat_top_y(demo))


static func queue_unlock_toasts(demo: Node, ids: Array) -> void:
	## 局外解锁（图鉴「手记」彩蛋）新解锁提示：复用叙事节拍短条（非阻塞、2.8s 淡出、可点掉）。
	## 只在 RUN_CLEAR / RUN_OVER 结算相位由 RunSaveBridge 触发；文案只读 UnlockTable 数据。
	if demo._story_beat_toast == null:
		return
	for raw_id in ids:
		var entry := UnlockTable.entry(str(raw_id))
		if entry.is_empty():
			continue
		(
			demo
			. _story_beat_toast
			. show_beat(
				{
					"key": "unlock:%s" % str(entry.get("id", "")),
					"speaker": I18n.t("story.unlock_speaker"),
					"line": I18n.t("story.unlock_line", {"title": str(entry.get("title", ""))}),
				},
				story_beat_top_y(demo)
			)
		)


static func queue_seen_toasts(demo: Node, ids: Array) -> void:
	## 图鉴收集目标：首次遇见新棋子提示，复用叙事节拍短条（非阻塞、2.8s 淡出、可点掉）。
	## 一次 breakpoint 只弹一条：1 只报名字、多只报数量；名字只读数据内容文本，不改规则。
	if demo._story_beat_toast == null or ids.is_empty():
		return
	var line := ""
	if ids.size() == 1:
		line = I18n.t("story.seen_line", {"name": _seen_unit_name(demo, str(ids[0]))})
	else:
		line = I18n.t("story.seen_line_many", {"count": ids.size()})
	var key_ids := ", ".join(PackedStringArray(ids))
	(
		demo
		. _story_beat_toast
		. show_beat(
			{
				"key": "seen:%s" % key_ids,
				"speaker": I18n.t("story.seen_speaker"),
				"line": line,
			},
			story_beat_top_y(demo)
		)
	)


static func queue_item_seen_toasts(demo: Node, ids: Array) -> void:
	## 图鉴饰品收集：首次遇见新饰品提示（与 queue_seen_toasts 对称，复用叙事节拍短条）。
	## 一次 breakpoint 只弹一条：1 件报名字、多件报数量；名字只读数据内容文本，不改规则。
	if demo._story_beat_toast == null or ids.is_empty():
		return
	var line := ""
	if ids.size() == 1:
		line = I18n.t("story.item_seen_line", {"name": _seen_item_name(str(ids[0]))})
	else:
		line = I18n.t("story.item_seen_line_many", {"count": ids.size()})
	var key_ids := ", ".join(PackedStringArray(ids))
	(
		demo
		. _story_beat_toast
		. show_beat(
			{
				"key": "item_seen:%s" % key_ids,
				"speaker": I18n.t("story.item_seen_speaker"),
				"line": line,
			},
			story_beat_top_y(demo)
		)
	)


static func _seen_item_name(item_id: String) -> String:
	## 饰品显示名：data/items/<id>.json 原文作 fallback，内容文本覆盖（与图鉴饰品卡同源）。
	var raw := item_id
	var path := "res://data/items/%s.json" % item_id
	if GameAssets.exists(path):
		raw = str(GameAssets.json(path).get("name", item_id))
	return I18n.content_text("items", item_id, "name", raw)


static func _seen_unit_name(demo: Node, unit_id: String) -> String:
	var catalog: Variant = demo.get("_catalog")
	if catalog != null and catalog is UnitCatalog:
		return RunNames.unit(catalog as UnitCatalog, unit_id)
	return I18n.content_text("units", unit_id, "name", unit_id)


static func story_beat_top_y(demo: Node) -> float:
	## 短条压在羁绊条下沿与棋盘上沿之间的空白带；羁绊横幅同时在播就下移一格避让。
	var phase := int(demo._run.snapshot()["phase"])
	var bar_bottom := SynergyBar.SHOP_RECT.end.y
	if phase != RunLoop.Phase.SHOP:
		bar_bottom = SynergyBar.LINEUP_RECT.end.y
	var top := bar_bottom + 2.0
	if demo._synergy_bar != null and demo._synergy_bar.is_banner_active():
		top += 72.0
	return top
