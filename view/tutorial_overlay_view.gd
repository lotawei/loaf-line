class_name TutorialOverlayView
extends RefCounted

## 新手引导的 UI 构建 / 绘制 / 显隐块：原样从 view/tutorial_overlay.gd 迁出（行为零变化）。
## 全 static，`host` 为 TutorialOverlay 实例：动态读写 `_catcher` / `_bubble` /
## `_kicker_label` / `_text_label` / `_hint_label` / `_skip_btn` / `_ring_box` / `_glow_box` /
## `_target_rect` / `_has_target` / `_bubble_rect` / `_bubble_min_width` / `_placement` /
## `_bubble_y` / `_kicker` / `_text` / `_hint` / `_active` / `_step_id` / `_dim_alpha` /
## `_time` 并调 host 既有方法（不写具体类型、不反向引用 TutorialOverlay 以避免
## class_name 循环引用，同 view/tutorial_copy_data.gd / view/tutorial_targets.gd）。
## 宿主保留同名薄委托与常量别名，调用路径不变。

const CANVAS_W := 720.0
const CANVAS_H := 1560.0
const HOLE_PAD := 10.0
const BUBBLE_GAP := 18.0
const RING_RADIUS := 20
const SKIP_RECT := Rect2(604.0, 100.0, 104.0, 42.0)


static func build_ui(host) -> void:
	host._catcher = Control.new()
	host._catcher.name = "TutorialCatcher"
	host._catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	host._catcher.visible = false
	host.add_child(host._catcher)
	host._catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._catcher.gui_input.connect(host._on_catcher_input)

	host._bubble = PanelContainer.new()
	host._bubble.name = "TutorialBubble"
	host._bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._bubble.add_theme_stylebox_override("panel", UiArt.paper_style(18, 0.98))
	host._bubble.visible = false
	host.add_child(host._bubble)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	host._bubble.add_child(col)
	host._kicker_label = Label.new()
	host._kicker_label.name = "TutorialKicker"
	host._kicker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._kicker_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	host._kicker_label.add_theme_color_override("font_color", UiArt.COL_ACCENT_DK)
	col.add_child(host._kicker_label)
	host._text_label = Label.new()
	host._text_label.name = "TutorialText"
	host._text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._text_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	host._text_label.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(host._text_label)
	host._hint_label = Label.new()
	host._hint_label.name = "TutorialHint"
	host._hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._hint_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	host._hint_label.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	col.add_child(host._hint_label)

	host._skip_btn = Button.new()
	host._skip_btn.name = "BtnTutorialSkip"
	host._skip_btn.text = I18n.t("tutorial.skip")
	host._skip_btn.tooltip_text = I18n.t("tutorial.skip_tooltip")
	host._skip_btn.focus_mode = Control.FOCUS_NONE
	host._skip_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	UiArt.style_button(host._skip_btn, "paper")
	host._skip_btn.position = SKIP_RECT.position
	host._skip_btn.size = SKIP_RECT.size
	host._skip_btn.visible = false
	host._skip_btn.pressed.connect(host.skip)
	host.add_child(host._skip_btn)

	host._ring_box = make_ring_box(RING_RADIUS)
	host._glow_box = make_ring_box(RING_RADIUS)


static func make_ring_box(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.draw_center = false
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb


static func set_visible_state(host, on: bool) -> void:
	host._bubble.visible = on
	host._skip_btn.visible = on
	host._catcher.visible = on and str(host._step_id) == "explain"
	host.queue_redraw()


static func refresh_bubble(host) -> void:
	host._kicker_label.text = host._kicker
	host._kicker_label.visible = str(host._kicker) != ""
	host._text_label.text = host._text
	host._hint_label.text = host._hint
	host._hint_label.visible = str(host._hint) != ""
	host._bubble.reset_size()
	var min_size: Vector2 = host._bubble.get_combined_minimum_size()
	var w: float = maxf(min_size.x, float(host._bubble_min_width))
	var h: float = maxf(min_size.y, 1.0)
	var rect: Rect2 = place_bubble_rect(host, w, h)
	host._bubble_rect = rect
	host._bubble.position = rect.position
	host._bubble.size = rect.size
	host.queue_redraw()


static func place_bubble_rect(host, w: float, h: float) -> Rect2:
	var x := (CANVAS_W - w) * 0.5
	var target_rect: Rect2 = host._target_rect
	if host._has_target:
		x = clampf(target_rect.get_center().x - w * 0.5, 16.0, CANVAS_W - 16.0 - w)
	var y := (CANVAS_H - h) * 0.5
	var bubble_y := float(host._bubble_y)
	if bubble_y >= 0.0:
		y = bubble_y
	elif host._has_target and str(host._placement) == "below":
		y = target_rect.end.y + BUBBLE_GAP
	elif host._has_target:
		y = target_rect.position.y - BUBBLE_GAP - h
	y = clampf(y, 104.0, CANVAS_H - 16.0 - h)
	return Rect2(x, y, w, h)


static func paint(host) -> void:
	if not host._active:
		return
	var dim: Color = Color(UiArt.COL_SHADOW, float(host._dim_alpha))
	if host._has_target:
		var hole: Rect2 = hole_rect(host)
		host.draw_rect(Rect2(0.0, 0.0, CANVAS_W, hole.position.y), dim)
		host.draw_rect(Rect2(0.0, hole.end.y, CANVAS_W, CANVAS_H - hole.end.y), dim)
		host.draw_rect(Rect2(0.0, hole.position.y, hole.position.x, hole.size.y), dim)
		host.draw_rect(Rect2(hole.end.x, hole.position.y, CANVAS_W - hole.end.x, hole.size.y), dim)
		draw_pulse(host, hole)
	else:
		host.draw_rect(Rect2(0.0, 0.0, CANVAS_W, CANVAS_H), dim)
	draw_tail(host)


static func hole_rect(host) -> Rect2:
	var target_rect: Rect2 = host._target_rect
	var x0 := clampf(target_rect.position.x - HOLE_PAD, 2.0, CANVAS_W)
	var y0 := clampf(target_rect.position.y - HOLE_PAD, 2.0, CANVAS_H)
	var x1 := clampf(target_rect.end.x + HOLE_PAD, 0.0, CANVAS_W - 2.0)
	var y1 := clampf(target_rect.end.y + HOLE_PAD, 0.0, CANVAS_H - 2.0)
	return Rect2(x0, y0, maxf(x1 - x0, 1.0), maxf(y1 - y0, 1.0))


static func draw_pulse(host, hole: Rect2) -> void:
	var pulse := 0.5 + 0.5 * sin(float(host._time) * 5.0)
	var glow: StyleBoxFlat = host._glow_box
	glow.border_color = Color(UiArt.COL_ACCENT, 0.16 + 0.14 * pulse)
	glow.set_border_width_all(12 + int(round(pulse * 6.0)))
	var ring: StyleBoxFlat = host._ring_box
	ring.border_color = Color(UiArt.COL_ACCENT, 0.72 + 0.28 * pulse)
	ring.set_border_width_all(4 + int(round(pulse * 2.0)))
	host.draw_style_box(glow, hole.grow(4.0 + pulse * 2.0))
	host.draw_style_box(ring, hole.grow(1.0))


static func draw_tail(host) -> void:
	var bubble_rect: Rect2 = host._bubble_rect
	if not host._has_target or bubble_rect.size.x <= 0.0:
		return
	var target_rect: Rect2 = host._target_rect
	var target_center := target_rect.get_center()
	var bubble_center := bubble_rect.get_center()
	var color := Color(UiArt.COL_PAPER_HI, 1.0)
	var half := 10.0
	var tall := 14.0
	var x := clampf(target_center.x, bubble_rect.position.x + 26.0, bubble_rect.end.x - 26.0)
	if bubble_center.y >= target_center.y:
		var y_top := bubble_rect.position.y + 1.0
		host.draw_colored_polygon(
			PackedVector2Array(
				[Vector2(x - half, y_top), Vector2(x + half, y_top), Vector2(x, y_top - tall)]
			),
			color
		)
	else:
		var y_bottom := bubble_rect.end.y - 1.0
		(
			host
			. draw_colored_polygon(
				PackedVector2Array(
					[
						Vector2(x - half, y_bottom),
						Vector2(x + half, y_bottom),
						Vector2(x, y_bottom + tall),
					]
				),
				color
			)
		)
