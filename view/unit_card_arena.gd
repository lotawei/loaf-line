class_name UnitCardArena
extends RefCounted

## 竞技场棋盘卡块（从 view/unit_card.gd 迁出，原样搬迁、行为逐字不变）：
## 无壳透明面板 + 立绘 + 脚下椭圆圈 + 头顶血条/星级 + 按行等比缩放。
## 节点路径（VBoxContainer/Sprite|Name|Star|Hp|Bar|BarFx|Status + Hotspot）是既有契约，别改名。
## UnitCard 保留同名薄委托；本文件不反向引用 UnitCard（避免 class_name 双向引用）。

## 常量真值在 UnitCardArenaLayout（单向引用避免 class_name 循环），这里保留同名别名给外部读。
const ARENA_META := UnitCardArenaLayout.ARENA_META
const ARENA_SPRITE := UnitCardArenaLayout.ARENA_SPRITE
## 星级★ 标签尺寸（逻辑像素，随 k 缩放）与「贴立绘右上角」的内缩。
## ★ 与立绘同一坐标系：锚在 arena_sprite_rect 本体上（立绘框右上角内侧、与立绘叠住一点），
## 不再按「草格左上角外」的血条行偏移落位；草墩锚点 / 棋盘缩放 / 安全区整体平移时随立绘一起走。
const STAR_SIZE := UnitCardArenaLayout.STAR_SIZE
const STAR_INSET := UnitCardArenaLayout.STAR_INSET


class ArenaRing:
	extends Control

	## 草垫脚下的选中/受击椭圆圈：只画一圈椭圆描边，不套卡片壳、不画矩形底。
	var ring_color := Color(1, 1, 1, 0)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func set_ring(color: Color) -> void:
		ring_color = color
		visible = color.a > 0.01
		queue_redraw()

	func _draw() -> void:
		if ring_color.a <= 0.01:
			return
		var rx := size.x * 0.5 - 1.0
		var ry := size.y * 0.5 - 1.0
		if rx <= 1.0 or ry <= 1.0:
			return
		draw_set_transform(size * 0.5, 0.0, Vector2(1.0, ry / rx))
		draw_arc(Vector2.ZERO, rx, 0.0, TAU, 40, ring_color, 2.5, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func is_arena(panel: Control) -> bool:
	return panel != null and bool(panel.get_meta(ARENA_META, false))


static func empty_panel_style() -> StyleBox:
	## 竞技场面板：透明、无描边、无投影（棋盘格位不再是卡片）。
	return StyleBoxEmpty.new()


static func _anchor_rect(
	c: Control,
	al: float,
	at: float,
	ar: float,
	ab: float,
	ol: float,
	ot: float,
	orr: float,
	ob: float
) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orr
	c.offset_bottom = ob


static func build_arena(
	parent: Control,
	is_player: bool,
	slot: int,
	on_press: Callable,
	on_long_press: Callable = Callable()
) -> PanelContainer:
	## 棋盘上的棋子：无卡片壳（透明底、无描边），只留立绘 + 脚下椭圆硬投影 + 头顶血条/星级。
	## 不显示棋子名称（Name 节点保留但永远隐藏，兼容旧路径）；星级改由 Star 极小标签承担。
	## 节点路径沿用 VBoxContainer/Sprite|Name|Star|Hp|Bar|Status，IdleCardPainter/BattleFx 不用改路径。
	var panel := PanelContainer.new()
	panel.name = "ArenaSlot%d" % slot
	panel.custom_minimum_size = Vector2.ZERO
	panel.clip_contents = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", empty_panel_style())
	panel.set_meta(ARENA_META, true)
	panel.set_meta("board_slot", slot)
	panel.set_meta("arena_side", "player" if is_player else "enemy")
	panel.set_meta("fill_alpha", 0.0)
	var box := Control.new()
	box.name = "VBoxContainer"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	## 选中/受击椭圆圈（画在草垫上，不画矩形底）
	var ring := ArenaRing.new()
	ring.name = "Ring"
	## 脚下锚点 = 面板高度 57%（面板中心 = 草垫中心，草垫半高 ≈ 面板半高的 94% → 脚下落在草垫中心略下）
	_anchor_rect(ring, 0.5, 0.57, 0.5, 0.57, -56.0, -18.0, 56.0, 18.0)
	box.add_child(ring)
	## 立绘：去掉名字标签后把立绘放大到 104px，底部落在草垫中心略下，避免下方留空。
	## 扁平矢量棋子：线性 + mipmap 平滑缩放（像素风 NEAREST 会把矢量切出锯齿），并挂五态代码动效驱动。
	var sprite := TextureRect.new()
	sprite.name = "Sprite"
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = UnitArtFlat.FILTER_FLAT
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_rect(
		sprite,
		0.5,
		0.5,
		0.5,
		0.5,
		-ARENA_SPRITE * 0.5,
		10.0 - ARENA_SPRITE,
		ARENA_SPRITE * 0.5,
		10.0 + ARENA_SPRITE * UnitArtFlat.FOOT_PAD_RATIO
	)
	box.add_child(sprite)
	UnitMotion.attach(sprite)
	var pedestal := TextureRect.new()
	pedestal.name = "Pedestal"
	pedestal.texture = UiArt.soft_shadow()
	pedestal.show_behind_parent = true
	pedestal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pedestal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pedestal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pedestal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_rect(pedestal, 0.0, 1.0, 1.0, 1.0, 8.0, -19.0, -8.0, -1.0)
	sprite.add_child(pedestal)
	var spark := TextureRect.new()
	spark.name = "Spark"
	spark.texture = UiArt.hit_spark()
	spark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spark.offset_left = -14
	spark.offset_top = -14
	spark.offset_right = 14
	spark.offset_bottom = 14
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spark.visible = false
	sprite.add_child(spark)
	EmptySlotMark.attach(sprite)
	## 头顶血条：小条压在立绘上方，不挡立绘（待机隐藏，战斗里由 BattleFx 打开）
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.min_value = 0
	bar.max_value = 1
	bar.value = 1
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UiArt.bar_bg_style())
	bar.add_theme_stylebox_override("fill", UiArt.bar_fill_style())
	## 血条压在立绘头顶上方，不挡立绘
	_anchor_rect(bar, 0.5, 0.5, 0.5, 0.5, -36.0, -107.0, 36.0, -102.0)
	bar.visible = false
	box.add_child(bar)
	## 血条伤害反馈覆盖层（延迟掉血残影 + 受击闪白）：画在既有 Bar 之上，同矩形同缩放
	var bar_fx := HpBarFx.new()
	bar_fx.name = HpBarFx.NODE_NAME
	bar_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_rect(bar_fx, 0.5, 0.5, 0.5, 0.5, -36.0, -107.0, 36.0, -102.0)
	bar_fx.visible = false
	box.add_child(bar_fx)
	var hp_l := Label.new()
	hp_l.name = "Hp"
	hp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	hp_l.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.95))
	hp_l.add_theme_color_override("font_outline_color", UiArt.COL_SHADOW)
	hp_l.add_theme_constant_override("outline_size", 4)
	hp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_l.visible = false
	_anchor_rect(hp_l, 0.5, 0.5, 0.5, 0.5, -44.0, -128.0, 44.0, -108.0)
	box.add_child(hp_l)
	## 名字：棋盘上不再显示棋子名，节点保留但永远隐藏（旧路径兼容）
	var name_l := Label.new()
	name_l.name = "Name"
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
	name_l.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.96))
	name_l.add_theme_color_override("font_outline_color", UiArt.COL_SHADOW)
	name_l.add_theme_constant_override("outline_size", 4)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_l.visible = false
	_anchor_rect(name_l, 0.0, 0.57, 1.0, 0.57, 0.0, 5.0, 0.0, 26.0)
	box.add_child(name_l)
	## 星级：极小号描边「★N」，与立绘同一坐标系（arena_star_rect）贴在立绘框右上角——
	## 不挡脸/血条，也不飘出棋子本体；真实落位在 apply_arena_scale 里按 k 重锚（此处只是初值）
	var star_l := Label.new()
	star_l.name = "Star"
	star_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	star_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	star_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
	star_l.add_theme_color_override("font_color", Color(UiArt.COL_YELLOW, 0.98))
	star_l.add_theme_color_override("font_outline_color", UiArt.COL_SHADOW)
	star_l.add_theme_constant_override("outline_size", 4)
	star_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_l.visible = false
	_anchor_rect(star_l, 0.5, 0.5, 0.5, 0.5, -20.0, -64.0, 20.0, -43.0)
	box.add_child(star_l)
	## 星级徽章接管画面（1★ 黄底单星 / 2★ 银底双星 / 3★ 金底三星）：文本仍写「★N」供旧判定读取，字形设透明
	StarBadge.attach(star_l)
	star_l.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	star_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	var pill := Label.new()
	pill.name = "Status"
	pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	pill.add_theme_color_override("font_color", Color(UiArt.COL_CARD, 0.95))
	pill.add_theme_stylebox_override("normal", UiArt.chip_style(Color(UiArt.COL_TEAL, 0.88)))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.visible = false
	_anchor_rect(pill, 0.5, 0.5, 0.5, 0.5, -66.0, -152.0, 66.0, -132.0)
	box.add_child(pill)
	## 浮层：气泡 / 贴花 / 跳字（挂在立绘上，与名单卡同路径）
	var badge := Label.new()
	badge.name = "Bubble"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	badge.add_theme_color_override("font_color", UiArt.COL_INK)
	badge.add_theme_stylebox_override("normal", UiArt.chip_style(UiArt.COL_CREAM))
	badge.set_anchors_preset(Control.PRESET_TOP_WIDE)
	badge.offset_top = -8
	badge.offset_bottom = 12
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	sprite.add_child(badge)
	var decal := TextureRect.new()
	decal.name = "Decal"
	decal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	decal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	decal.custom_minimum_size = Vector2(28, 28)
	decal.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	decal.offset_top = -28
	decal.offset_bottom = 0
	decal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decal.visible = false
	sprite.add_child(decal)
	var flo := Label.new()
	flo.name = "Float"
	flo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flo.add_theme_font_size_override("font_size", int(FloatNumberStyle.config()["font_size_max"]))
	flo.set_meta("base_font_size", int(FloatNumberStyle.config()["font_size_max"]))
	flo.add_theme_color_override("font_color", UiArt.COL_PINK)
	flo.add_theme_color_override("font_outline_color", UiArt.COL_SHADOW)
	flo.add_theme_constant_override("outline_size", 4)
	flo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flo.visible = false
	sprite.add_child(flo)
	## 透明热区：整块草垫都能点；短按 / 长按语义与名单卡一致
	var btn := Button.new()
	btn.name = "Hotspot"
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if on_long_press.is_valid():
		PieceGestures.wire(btn, on_press.bind(slot), on_long_press.bind(slot))
	else:
		btn.pressed.connect(on_press.bind(slot))
	panel.add_child(btn)
	parent.add_child(panel)
	## 草垫缩放变化（舞台尺寸/相位变化）时所有部件跟着等比缩放，永远不脱版
	panel.resized.connect(apply_arena_scale.bind(panel))
	apply_arena_scale(panel)
	return panel


static func arena_scale(panel: Control) -> float:
	return UnitCardArenaLayout.arena_scale(panel)


static func arena_foot_local(panel: Control) -> Vector2:
	return UnitCardArenaLayout.arena_foot_local(panel)


static func arena_sprite_rect(panel: Control, k: float) -> Rect2:
	return UnitCardArenaLayout.arena_sprite_rect(panel, k)


static func arena_star_rect(panel: Control, k: float) -> Rect2:
	return UnitCardArenaLayout.arena_star_rect(panel, k)


static func apply_arena_scale(panel: PanelContainer) -> void:
	UnitCardArenaLayout.apply_arena_scale(panel)


static func _scale_arena_font_token(label: Label, token: String, k: float) -> void:
	UnitCardArenaLayout._scale_arena_font_token(label, token, k)


static func _scale_arena_font(label: Label, base_px: int, k: float) -> void:
	UnitCardArenaLayout._scale_arena_font(label, base_px, k)


static func set_arena_ring(panel: Control, state: String) -> void:
	## 竞技场棋盘的选中/受击反馈：只亮脚下椭圆圈（不套卡片壳、不换底色）。
	var ring := panel.get_node_or_null("VBoxContainer/Ring") as ArenaRing
	if ring == null:
		return
	var col := Color(0, 0, 0, 0)
	match state:
		"selected":
			col = Color(UiArt.COL_ACCENT, 0.95)
		"hit":
			col = Color(UiArt.COL_PINK, 0.95)
		"placeable":
			col = Color(UiArt.COL_CREAM, 0.72)
	ring.set_ring(col)
