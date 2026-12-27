class_name SkillInfoPanelView
extends RefCounted

## 技能说明浮层的卡片构建 / 样式块：绘制与富文本块已拆到 view/skill_info_paint.gd（SkillInfoPaint）。
## 全 static，`host` 为 SkillInfoPanel 实例：动态读写 `_mask` / `_card` / `_scroll` /
## `_body` / `_title` / `_buy_btn` / `_close_btn` / `_foot_hint` / `_portrait` / `_mode`
## 并调 host 既有方法/信号（不写具体类型、不反向引用 SkillInfoPanel 以避免
## class_name 循环引用，同 view/tutorial_overlay_view.gd / view/settings_screen_parts.gd）。
## 宿主保留同名薄委托与常量别名，调用路径不变。

const COL_BORDER := Color("3B2A28")
const COL_DMG := Color("C85A6A")
const COL_HEAL := Color("3F6F3A")
const COL_STATUS := Color("3A7A8C")
const COL_STAR3_BG := Color("F6C7B0")

## 遮罩压暗：让焦点落在只读说明上，同时明示底层不可点
const MASK_COLOR := Color(0.10, 0.07, 0.05, 0.38)


static func hint_for(mode: String) -> String:
	match mode:
		"shop":
			return I18n.t("skill_info.hint_shop")
		_:
			return I18n.t("skill_info.hint_readonly")


static func build(host) -> void:
	## 全屏遮罩垫在卡片下面：MOUSE_FILTER_STOP 吃掉所有底层点击，点一下即关
	host._mask = ColorRect.new()
	host._mask.name = "InfoMask"
	host._mask.color = MASK_COLOR
	host._mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._mask.mouse_filter = Control.MOUSE_FILTER_STOP
	host._mask.visible = false
	host._mask.gui_input.connect(host._on_mask_input)
	host.add_child(host._mask)

	host._card = PanelContainer.new()
	host._card.name = "InfoCard"
	host._card.mouse_filter = Control.MOUSE_FILTER_STOP
	host._card.add_theme_stylebox_override("panel", frame_style())
	host._card.custom_minimum_size = Vector2(560, 0)
	host._card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	host._card.anchor_left = 0.5
	host._card.anchor_right = 0.5
	host._card.anchor_top = 0.0
	host._card.anchor_bottom = 0.0
	host._card.offset_left = -280.0
	host._card.offset_right = 280.0
	host._card.offset_top = 168.0
	host._card.offset_bottom = 168.0 + 520.0
	host.add_child(host._card)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	host._card.add_child(outer)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	outer.add_child(head)

	host._portrait = TextureRect.new()
	host._portrait.custom_minimum_size = Vector2(72, 72)
	host._portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host._portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	host._portrait.texture_filter = UnitArtFlat.filter_for(null)
	head.add_child(host._portrait)

	var head_col := VBoxContainer.new()
	head_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	head.add_child(head_col)

	host._title = Label.new()
	host._title.name = "Title"
	host._title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	host._title.add_theme_color_override("font_color", UiArt.COL_INK)
	head_col.add_child(host._title)

	host._close_btn = Button.new()
	host._close_btn.text = I18n.t("skill_info.close")
	host._close_btn.focus_mode = Control.FOCUS_NONE
	host._close_btn.custom_minimum_size = Vector2(72, 36)
	UiArt.style_button(host._close_btn, "ghost")
	host._close_btn.pressed.connect(host.close_panel)
	head.add_child(host._close_btn)

	host._scroll = ScrollContainer.new()
	host._scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host._scroll.custom_minimum_size = Vector2(0, 360)
	UiArt.style_scroll(host._scroll)
	outer.add_child(host._scroll)

	host._body = VBoxContainer.new()
	host._body.name = "Body"
	host._body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## xs(4) 而非 sm(8)：9 行内容叠起来省 32px，正文 + 3★ + 两条习性才能在面板里看全。
	## 再收紧到 1px：新增两条「当前队伍」进度后，正文 + 3★ + 两条习性仍在 335 高滚动区整段可见。
	host._body.add_theme_constant_override(
		"separation", maxi(1, int(UiThemeConfig.spacing("xs") / 4))
	)
	host._scroll.add_child(host._body)

	host._buy_btn = Button.new()
	host._buy_btn.name = "BuyBtn"
	host._buy_btn.focus_mode = Control.FOCUS_NONE
	host._buy_btn.custom_minimum_size = Vector2(0, 48)
	UiArt.style_button(host._buy_btn, "primary")
	host._buy_btn.pressed.connect(func() -> void: host.buy_pressed.emit())
	outer.add_child(host._buy_btn)

	host._foot_hint = Label.new()
	host._foot_hint.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	host._foot_hint.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.55))
	host._foot_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(host._foot_hint)
	host._apply_dock()


static func paint(host, model: Dictionary, portrait: Texture2D) -> void:
	SkillInfoPaint.paint(host, model, portrait)


static func habit_progress_label(hd: Dictionary) -> Label:
	return SkillInfoPaint.habit_progress_label(hd)


static func add_cost_label(host, cost: String) -> void:
	SkillInfoPaint.add_cost_label(host, cost)


static func rich_skill_body(text: String) -> RichTextLabel:
	return SkillInfoPaint.rich_skill_body(text)


static func color_current_damage(text: String) -> String:
	return SkillInfoPaint.color_current_damage(text)


static func add_chip(parent: Control, text: String, fill: Color) -> void:
	SkillInfoPaint.add_chip(parent, text, fill)


static func frame_style() -> StyleBox:
	return UiArt.paper_style(16, 1.0)
