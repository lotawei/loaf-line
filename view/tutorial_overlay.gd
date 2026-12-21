class_name TutorialOverlay
extends Control

## 新手引导（第一局）：半透明遮罩挖洞 + 脉冲光圈 + 提示气泡。
## 只在 meta.tutorial_done=false 且真正进入一趟（已选带队人 / 已恢复断点）时出现；
## 进度由 RunLoop 快照驱动（买到棋 → 一键上阵 → 开战 → 战斗说明），完成或跳过才写盘。
## 不挡目标控件点击：遮罩 / 光圈 / 气泡都是 MOUSE_FILTER_IGNORE；
## 只有右上角「跳过」按钮与第 4 步的「点任意处」接收点击。

const DATA_PATH := "res://data/ui/tutorial.json"
const CANVAS_W := 720.0
const CANVAS_H := 1560.0
const HOLE_PAD := 10.0
const BUBBLE_GAP := 18.0
const RING_RADIUS := 20
const SKIP_RECT := Rect2(604.0, 100.0, 104.0, 42.0)

var _demo: Node
var _steps: Array = []
var _step_by_id: Dictionary = {}
var _step_index: int = -1
var _step_id: String = ""
var _active: bool = false
var _done_checked: bool = false
var _done_cached: bool = false
var _dim_alpha: float = 0.5
var _bubble_min_width: float = 420.0
var _time: float = 0.0
var _target_rect: Rect2 = Rect2()
var _has_target: bool = false
var _explicit_rect: Rect2 = Rect2()
var _bubble_rect: Rect2 = Rect2()
var _kicker: String = ""
var _text: String = ""
var _hint: String = ""
var _placement: String = "above"
var _bubble_y: float = -1.0
var _stage_key: String = ""
var _catcher: Control
var _bubble: PanelContainer
var _kicker_label: Label
var _text_label: Label
var _hint_label: Label
var _skip_btn: Button
var _ring_box: StyleBoxFlat
var _glow_box: StyleBoxFlat


func setup(demo: Node) -> void:
	_demo = demo
	_load_data()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func is_active() -> bool:
	return _active


func current_step_id() -> String:
	return _step_id


func show_step(step_id: String, target_rect: Rect2 = Rect2()) -> void:
	## 宿主 / 测试入口：显示指定步骤；target_rect 为空时按当前控件自动取目标。
	if not _step_by_id.has(step_id):
		return
	_active = true
	_step_id = step_id
	_step_index = _index_of(step_id)
	_time = 0.0
	_explicit_rect = target_rect
	_stage_key = ""
	_apply_step(_step_by_id[step_id])
	_set_visible_state(true)


func advance() -> void:
	## 进入下一步；最后一步之后再前进一步 = 引导完成（写 tutorial_done）。
	if not _active:
		return
	if _step_index + 1 >= _steps.size():
		_finish()
		return
	show_step(str((_steps[_step_index + 1] as Dictionary).get("id", "")), Rect2())


func skip() -> void:
	## 右上角「跳过」：立即写 tutorial_done 并收起，之后不再出现。
	if not _active:
		return
	_finish()


func sync_now() -> void:
	## 截图 / 测试入口：暂停树里手动推进一次（与 _process 同一套逻辑）。
	if _demo == null:
		return
	if not _active:
		if _should_start():
			_start_from_state()
		return
	_sync()
	_tick_progress()
	queue_redraw()


func _process(delta: float) -> void:
	if _demo == null:
		return
	if not _active:
		if _should_start():
			_start_from_state()
		return
	_time += delta
	_sync()
	_tick_progress()
	queue_redraw()


# —— 构建 ——


func _build_ui() -> void:
	_catcher = Control.new()
	_catcher.name = "TutorialCatcher"
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.visible = false
	add_child(_catcher)
	_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catcher.gui_input.connect(_on_catcher_input)

	_bubble = PanelContainer.new()
	_bubble.name = "TutorialBubble"
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_theme_stylebox_override("panel", UiArt.paper_style(18, 0.98))
	_bubble.visible = false
	add_child(_bubble)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	_bubble.add_child(col)
	_kicker_label = Label.new()
	_kicker_label.name = "TutorialKicker"
	_kicker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kicker_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	_kicker_label.add_theme_color_override("font_color", UiArt.COL_ACCENT_DK)
	col.add_child(_kicker_label)
	_text_label = Label.new()
	_text_label.name = "TutorialText"
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	_text_label.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(_text_label)
	_hint_label = Label.new()
	_hint_label.name = "TutorialHint"
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	_hint_label.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	col.add_child(_hint_label)

	_skip_btn = Button.new()
	_skip_btn.name = "BtnTutorialSkip"
	_skip_btn.text = I18n.t("tutorial.skip")
	_skip_btn.tooltip_text = I18n.t("tutorial.skip_tooltip")
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	UiArt.style_button(_skip_btn, "paper")
	_skip_btn.position = SKIP_RECT.position
	_skip_btn.size = SKIP_RECT.size
	_skip_btn.visible = false
	_skip_btn.pressed.connect(skip)
	add_child(_skip_btn)

	_ring_box = _make_ring_box(RING_RADIUS)
	_glow_box = _make_ring_box(RING_RADIUS)


func _make_ring_box(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.draw_center = false
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb


func _set_visible_state(on: bool) -> void:
	_bubble.visible = on
	_skip_btn.visible = on
	_catcher.visible = on and _step_id == "explain"
	queue_redraw()


# —— 数据 ——


func _load_data() -> void:
	var data := _default_data()
	if FileAccess.file_exists(DATA_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			data = parsed
		else:
			push_warning("TutorialOverlay: %s 不是合法 JSON，使用内置引导步骤" % DATA_PATH)
	else:
		push_warning("TutorialOverlay: 缺少 %s，使用内置引导步骤" % DATA_PATH)
	var dim: Variant = data.get("dim_alpha", 0.5)
	if dim is int or dim is float:
		_dim_alpha = clampf(float(dim), 0.0, 0.9)
	var min_w: Variant = data.get("bubble_min_width", 420.0)
	if min_w is int or min_w is float:
		_bubble_min_width = maxf(float(min_w), 120.0)
	_steps.clear()
	_step_by_id.clear()
	var raw_steps: Variant = data.get("steps", [])
	if not (raw_steps is Array):
		return
	for entry in raw_steps:
		if not (entry is Dictionary):
			continue
		var step: Dictionary = entry
		var id := str(step.get("id", ""))
		if id == "" or _step_by_id.has(id):
			continue
		_steps.append(step)
		_step_by_id[id] = step


func _default_data() -> Dictionary:
	return {
		"dim_alpha": 0.5,
		"bubble_min_width": 420,
		"steps":
		[
			{
				"id": "buy",
				"kicker": "第 1 步 / 共 4 步",
				"text": "点一张货架上的棋子卡，买下它",
				"placement": "above",
			},
			{
				"id": "deploy",
				"kicker": "第 2 步 / 共 4 步",
				"text": "点「一键上阵」，让它上棋盘",
				"placement": "above",
			},
			{
				"id": "battle",
				"kicker": "第 3 步 / 共 4 步",
				"text": "点「开始本回合」开战",
				"placement": "above",
				"stages":
				{
					"event_pending": {"text": "先点「跳过」或「接受」处理事件"},
					"shop_go": {"text": "点「开始本回合」开战"},
				},
			},
			{
				"id": "explain",
				"kicker": "第 4 步 / 共 4 步",
				"text": "赢了挣金币，输了掉 1 心\n撑过 {rounds} 回合就通关！",
				"hint": "点任意处继续",
				"placement": "below",
			},
		],
	}


func _localized_copy(step: Dictionary, copy: Dictionary, stage_key: String) -> Dictionary:
	## 引导步骤文案走数据内容文本覆写：tutorial.<step_id>.kicker|text|hint；
	## battle 分阶段 id 为 tutorial.battle.<stage_key>.<field>（缺译回退步骤基础文本，再回退原文）。
	var out := copy.duplicate()
	var step_id := str(step.get("id", ""))
	if step_id == "":
		return out
	var sub_id := ""
	if step_id == "battle" and stage_key != "":
		sub_id = step_id + "." + stage_key
	for field in ["kicker", "text", "hint"]:
		if not out.has(field):
			continue
		var raw := str(out.get(field, ""))
		if raw == "":
			continue
		var text := raw
		if sub_id != "" and I18n.has_content("tutorial", sub_id, field):
			text = I18n.content_text("tutorial", sub_id, field, raw)
		else:
			text = I18n.content_text("tutorial", step_id, field, raw)
		out[field] = text
	return out


func _format_copy(text: String) -> String:
	## 文案占位符 {rounds} = 本关通关所需胜场（关卡 rounds.length），引导不写死回合数。
	if text.find("{rounds}") < 0:
		return text
	var round_cap := 0
	if _demo != null and _demo._run != null:
		round_cap = int(_demo._run.snapshot().get("wins_to_clear", 0))
	if round_cap <= 0:
		var stage: Dictionary = StageCatalog.new().load_run_stage(StageTables.DEFAULT_STAGE_ID)
		var rounds: Variant = stage.get("rounds", [])
		if typeof(rounds) == TYPE_ARRAY:
			round_cap = (rounds as Array).size()
	return text.replace("{rounds}", str(maxi(round_cap, 1)))


func _index_of(step_id: String) -> int:
	for i in _steps.size():
		if str((_steps[i] as Dictionary).get("id", "")) == step_id:
			return i
	return -1


func _last_step_id() -> String:
	if _steps.is_empty():
		return ""
	return str((_steps[_steps.size() - 1] as Dictionary).get("id", ""))


func _merged_step(step: Dictionary, override: Dictionary) -> Dictionary:
	var merged: Dictionary = step.duplicate()
	for key in override.keys():
		merged[key] = override[key]
	return merged


# —— 起停与推进 ——


func _should_start() -> bool:
	if _active or _demo == null or _demo._run == null:
		return false
	if not is_visible_in_tree():
		return false
	var snap: Dictionary = _demo._run.snapshot()
	if str(snap.get("leader_id", "")) == "":
		return false
	if int(snap.get("round_index", 0)) != 1:
		return false
	var phase := int(snap.get("phase", -1))
	if (
		phase != RunLoop.Phase.SHOP
		and phase != RunLoop.Phase.LINEUP
		and phase != RunLoop.Phase.BATTLE
	):
		return false
	if not _done_checked:
		_done_checked = true
		_done_cached = GameSave.new().tutorial_done()
	return not _done_cached


func _start_from_state() -> void:
	var step_id := _resolve_start_step()
	if step_id == "":
		return
	show_step(step_id, Rect2())


func _resolve_start_step() -> String:
	## 中途进局（续玩 / 读档）按当前状态挑步骤，不把已完成的动作再教一遍。
	if _steps.is_empty():
		return ""
	if not _step_by_id.has("buy"):
		return str((_steps[0] as Dictionary).get("id", ""))
	var phase := int(_demo._run.snapshot().get("phase", -1))
	if phase == RunLoop.Phase.BATTLE:
		return "explain" if _step_by_id.has("explain") else _last_step_id()
	if _has_field_unit():
		return "battle" if _step_by_id.has("battle") else _last_step_id()
	if phase == RunLoop.Phase.LINEUP or _any_sold_offer():
		return "deploy" if _step_by_id.has("deploy") else _last_step_id()
	return "buy"


func _tick_progress() -> void:
	if not _active:
		return
	match _step_id:
		"buy":
			if _any_sold_offer():
				advance()
		"deploy":
			if _has_field_unit():
				advance()
		"battle":
			var phase := int(_demo._run.snapshot().get("phase", -1))
			if (
				phase == RunLoop.Phase.BATTLE
				or phase == RunLoop.Phase.SETTLE
				or phase == RunLoop.Phase.RUN_CLEAR
				or phase == RunLoop.Phase.RUN_OVER
			):
				advance()
		_:
			pass


func _finish() -> void:
	## 完成 / 跳过：写 meta.tutorial_done=true，之后任何一趟都不再出现。
	GameSave.new().mark_tutorial_done()
	_done_checked = true
	_done_cached = true
	_active = false
	_step_id = ""
	_step_index = -1
	_stage_key = ""
	_has_target = false
	_target_rect = Rect2()
	_explicit_rect = Rect2()
	_time = 0.0
	_set_visible_state(false)


func _on_catcher_input(event: InputEvent) -> void:
	## 第 4 步「点任意处关掉」：任意按下即完成并收起。
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		accept_event()
		advance()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		accept_event()
		advance()


# —— 每帧同步 ——


func _apply_step(step: Dictionary) -> void:
	_target_rect = Rect2()
	var copy: Dictionary = step
	var stage_key := ""
	if _explicit_rect.size.x > 0.0:
		_target_rect = _explicit_rect
	elif str(step.get("id", "")) == "battle":
		var stage := _battle_stage()
		_stage_key = stage
		stage_key = stage
		var stages: Dictionary = step.get("stages", {}) if step.get("stages") is Dictionary else {}
		if stages.has(stage) and stages[stage] is Dictionary:
			copy = _merged_step(step, stages[stage])
		var named := str(copy.get("target", ""))
		var ctrl: Control = _resolve_named_target(named) if named != "" else _battle_stage_ctrl()
		_target_rect = _canvas_rect(ctrl)
	else:
		_target_rect = _resolve_target_rect(step)
	copy = _localized_copy(step, copy, stage_key)
	_has_target = _target_rect.size.x > 0.0 and _target_rect.size.y > 0.0
	_kicker = str(copy.get("kicker", ""))
	_text = _format_copy(str(copy.get("text", "")))
	_hint = str(copy.get("hint", ""))
	_placement = str(copy.get("placement", "above"))
	_bubble_y = float(copy.get("bubble_y", -1.0))
	_refresh_bubble()


func _sync() -> void:
	## 状态变化时刷新：目标控件矩形、battle 分阶段文案、气泡内容与位置。
	var step: Dictionary = _step_by_id.get(_step_id, {})
	if step.is_empty():
		return
	var target_rect := _explicit_rect
	var copy: Dictionary = step
	var stage_changed := false
	var stage_key := ""
	if _explicit_rect.size.x <= 0.0:
		if _step_id == "battle":
			var stage := _battle_stage()
			stage_key = stage
			if stage != _stage_key:
				_stage_key = stage
				stage_changed = true
			var stages: Dictionary = (
				step.get("stages", {}) if step.get("stages") is Dictionary else {}
			)
			if stages.has(stage) and stages[stage] is Dictionary:
				copy = _merged_step(step, stages[stage])
			var named := str(copy.get("target", ""))
			var ctrl: Control = (
				_resolve_named_target(named) if named != "" else _battle_stage_ctrl()
			)
			target_rect = _canvas_rect(ctrl)
		else:
			target_rect = _resolve_target_rect(step)
	copy = _localized_copy(step, copy, stage_key)
	var kicker := str(copy.get("kicker", ""))
	var text := _format_copy(str(copy.get("text", "")))
	var hint := str(copy.get("hint", ""))
	var placement := str(copy.get("placement", "above"))
	var bubble_y := float(copy.get("bubble_y", -1.0))
	var changed: bool = (
		stage_changed
		or target_rect != _target_rect
		or kicker != _kicker
		or text != _text
		or hint != _hint
		or placement != _placement
		or not is_equal_approx(bubble_y, _bubble_y)
	)
	if not changed:
		return
	_target_rect = target_rect
	_has_target = target_rect.size.x > 0.0 and target_rect.size.y > 0.0
	_kicker = kicker
	_text = text
	_hint = hint
	_placement = placement
	_bubble_y = bubble_y
	_refresh_bubble()


func _refresh_bubble() -> void:
	_kicker_label.text = _kicker
	_kicker_label.visible = _kicker != ""
	_text_label.text = _text
	_hint_label.text = _hint
	_hint_label.visible = _hint != ""
	_bubble.reset_size()
	var min_size := _bubble.get_combined_minimum_size()
	var w: float = maxf(min_size.x, _bubble_min_width)
	var h: float = maxf(min_size.y, 1.0)
	_bubble_rect = _place_bubble_rect(w, h)
	_bubble.position = _bubble_rect.position
	_bubble.size = _bubble_rect.size
	queue_redraw()


func _place_bubble_rect(w: float, h: float) -> Rect2:
	var x := (CANVAS_W - w) * 0.5
	if _has_target:
		x = clampf(_target_rect.get_center().x - w * 0.5, 16.0, CANVAS_W - 16.0 - w)
	var y := (CANVAS_H - h) * 0.5
	if _bubble_y >= 0.0:
		y = _bubble_y
	elif _has_target and _placement == "below":
		y = _target_rect.end.y + BUBBLE_GAP
	elif _has_target:
		y = _target_rect.position.y - BUBBLE_GAP - h
	y = clampf(y, 104.0, CANVAS_H - 16.0 - h)
	return Rect2(x, y, w, h)


func _battle_stage() -> String:
	var phase := int(_demo._run.snapshot().get("phase", -1))
	if phase == RunLoop.Phase.SHOP or phase == RunLoop.Phase.LINEUP:
		if not _demo._run.shop_event_resolved():
			return "event_pending"
		return "shop_go"
	return "battle"


func _battle_stage_ctrl() -> Control:
	var phase := int(_demo._run.snapshot().get("phase", -1))
	if phase == RunLoop.Phase.SHOP or phase == RunLoop.Phase.LINEUP:
		if not _demo._run.shop_event_resolved():
			return _demo._event_card as Control
		return _demo._btn_shop_cta as Control
	return _demo._hud_bar as Control


# —— 目标解析 ——


func _resolve_target_rect(step: Dictionary) -> Rect2:
	return _canvas_rect(_resolve_target_ctrl(step))


func _resolve_target_ctrl(step: Dictionary) -> Control:
	var named := str(step.get("target", ""))
	if named != "":
		return _resolve_named_target(named)
	match str(step.get("id", "")):
		"buy":
			return _first_offer_button()
		"deploy":
			return _deploy_button()
		"battle":
			return _battle_stage_ctrl()
		"explain":
			return _demo._hud_bar as Control
		_:
			pass
	return null


func _resolve_named_target(target_name: String) -> Control:
	var ctrl: Control = null
	match target_name:
		"offer":
			ctrl = _first_offer_button()
		"auto":
			ctrl = _deploy_button()
		"fight", "go":
			ctrl = _demo._btn_shop_cta as Control
		"event":
			ctrl = _demo._event_card as Control
		"hud":
			ctrl = _demo._hud_bar as Control
		_:
			pass
	return ctrl


func _first_offer_button() -> Control:
	if _demo._shop_row == null:
		return null
	for child in _demo._shop_row.get_children():
		if not (child is Button) or child.is_queued_for_deletion():
			continue
		var btn := child as Button
		if not btn.disabled:
			return btn
	return null


func _deploy_button() -> Control:
	## 商店底部当前可见的「一键上阵」：空场时是主 CTA，有棋时是左侧次按钮。
	var sheet: ShopSheet = _demo._shop_sheet
	if sheet != null:
		var btn: Button = sheet.deploy_button()
		if btn != null and btn.is_visible_in_tree():
			return btn as Control
	return null


func _canvas_rect(ctrl: Control) -> Rect2:
	if ctrl == null or not is_instance_valid(ctrl):
		return Rect2()
	if _demo == null or _demo._canvas == null:
		return Rect2()
	if not ctrl.is_visible_in_tree():
		return Rect2()
	var to_canvas: Transform2D = _demo._canvas.get_global_transform().affine_inverse()
	var xf: Transform2D = to_canvas * ctrl.get_global_transform()
	return Rect2(xf.origin, ctrl.size * xf.get_scale())


func _has_field_unit() -> bool:
	for slot in Board.SLOT_COUNT:
		if _demo._run.field_unit_id(slot) != "":
			return true
	return false


func _any_sold_offer() -> bool:
	for offer in _demo._run.shop_offers():
		if typeof(offer) == TYPE_DICTIONARY and bool((offer as Dictionary).get("sold", false)):
			return true
	return false


# —— 绘制 ——


func _draw() -> void:
	if not _active:
		return
	var dim := Color(UiArt.COL_SHADOW, _dim_alpha)
	if _has_target:
		var hole := _hole_rect()
		draw_rect(Rect2(0.0, 0.0, CANVAS_W, hole.position.y), dim)
		draw_rect(Rect2(0.0, hole.end.y, CANVAS_W, CANVAS_H - hole.end.y), dim)
		draw_rect(Rect2(0.0, hole.position.y, hole.position.x, hole.size.y), dim)
		draw_rect(Rect2(hole.end.x, hole.position.y, CANVAS_W - hole.end.x, hole.size.y), dim)
		_draw_pulse(hole)
	else:
		draw_rect(Rect2(0.0, 0.0, CANVAS_W, CANVAS_H), dim)
	_draw_tail()


func _hole_rect() -> Rect2:
	var x0 := clampf(_target_rect.position.x - HOLE_PAD, 2.0, CANVAS_W)
	var y0 := clampf(_target_rect.position.y - HOLE_PAD, 2.0, CANVAS_H)
	var x1 := clampf(_target_rect.end.x + HOLE_PAD, 0.0, CANVAS_W - 2.0)
	var y1 := clampf(_target_rect.end.y + HOLE_PAD, 0.0, CANVAS_H - 2.0)
	return Rect2(x0, y0, maxf(x1 - x0, 1.0), maxf(y1 - y0, 1.0))


func _draw_pulse(hole: Rect2) -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)
	_glow_box.border_color = Color(UiArt.COL_ACCENT, 0.16 + 0.14 * pulse)
	_glow_box.set_border_width_all(12 + int(round(pulse * 6.0)))
	_ring_box.border_color = Color(UiArt.COL_ACCENT, 0.72 + 0.28 * pulse)
	_ring_box.set_border_width_all(4 + int(round(pulse * 2.0)))
	draw_style_box(_glow_box, hole.grow(4.0 + pulse * 2.0))
	draw_style_box(_ring_box, hole.grow(1.0))


func _draw_tail() -> void:
	if not _has_target or _bubble_rect.size.x <= 0.0:
		return
	var target_center := _target_rect.get_center()
	var bubble_center := _bubble_rect.get_center()
	var color := Color(UiArt.COL_PAPER_HI, 1.0)
	var half := 10.0
	var tall := 14.0
	var x := clampf(target_center.x, _bubble_rect.position.x + 26.0, _bubble_rect.end.x - 26.0)
	if bubble_center.y >= target_center.y:
		var y_top := _bubble_rect.position.y + 1.0
		draw_colored_polygon(
			PackedVector2Array(
				[Vector2(x - half, y_top), Vector2(x + half, y_top), Vector2(x, y_top - tall)]
			),
			color
		)
	else:
		var y_bottom := _bubble_rect.end.y - 1.0
		draw_colored_polygon(
			PackedVector2Array(
				[
					Vector2(x - half, y_bottom),
					Vector2(x + half, y_bottom),
					Vector2(x, y_bottom + tall),
				]
			),
			color
		)
