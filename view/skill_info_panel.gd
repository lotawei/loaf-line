class_name SkillInfoPanel
extends Control

## 角色技能说明浮层：只读模态层，木框暖垫，不挡我方棋盘/备战席/底部主操作按钮。
## 打开时全屏遮罩拦住底层所有点击；点遮罩或「关闭」关掉，点面板内部不关。

signal buy_pressed
signal closed

const COL_BORDER := Color("3B2A28")
const COL_DMG := Color("C85A6A")
const COL_HEAL := Color("3F6F3A")
const COL_STATUS := Color("3A7A8C")
const COL_STAR3_BG := Color("F6C7B0")

## 面板落位：上阵/战斗浮在上半部；商店的我方棋盘在上半部，改停在棋盘下方、备战席上方。
const DOCK_UPPER := "upper"
const DOCK_SHOP := "shop"
const UPPER_TOP := 168.0
const UPPER_HEIGHT := 520.0
## 商店我方棋子格底边约 662；底部主操作（一键上阵 / 出售）顶边约 1169：
## 面板落在两者之间，底边留 9px 缝，绝不遮住出售 / 去上阵。
const SHOP_TOP := 676.0
const SHOP_BOTTOM := 1160.0
## 遮罩压暗：让焦点落在只读说明上，同时明示底层不可点
const MASK_COLOR := Color(0.10, 0.07, 0.05, 0.38)

var _mask: ColorRect
var _card: PanelContainer
var _scroll: ScrollContainer
var _body: VBoxContainer
var _title: Label
var _buy_btn: Button
var _close_btn: Button
var _foot_hint: Label
var _open: bool = false
var _mode: String = ""  ## shop / select / readonly
var _portrait: TextureRect
var _dock: String = DOCK_UPPER


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build()


func is_open() -> bool:
	return _open


func get_card() -> Control:
	return _card


func get_mask() -> Control:
	return _mask


func get_title_text() -> String:
	return _title.text if _title != null else ""


func has_buy_button() -> bool:
	return _buy_btn != null and _buy_btn.visible


func set_dock(dock: String) -> void:
	_dock = dock
	_apply_dock()


func get_dock() -> String:
	return _dock


func _apply_dock() -> void:
	if _card == null:
		return
	if _dock == DOCK_SHOP:
		_card.offset_top = SHOP_TOP
		_card.offset_bottom = SHOP_BOTTOM
		_scroll.custom_minimum_size = Vector2(0, 0)
	else:
		_card.offset_top = UPPER_TOP
		_card.offset_bottom = UPPER_TOP + UPPER_HEIGHT
		_scroll.custom_minimum_size = Vector2(0, 360)


func show_model(model: Dictionary, mode: String, portrait: Texture2D = null) -> void:
	_mode = mode
	_open = true
	visible = true
	_mask.visible = true
	_paint(model, portrait)
	_buy_btn.visible = mode == "shop" and model.has("price") and str(model.get("unit_id", "")) != ""
	if _buy_btn.visible:
		_buy_btn.text = "买入 %d 金" % int(model.get("price", 1))
	_foot_hint.text = _hint_for(mode)
	## 提到最前，盖住棋盘上沿，但不盖底栏（靠位置）
	move_to_front()


func close_panel() -> void:
	if not _open:
		return
	_open = false
	visible = false
	if _mask != null:
		_mask.visible = false
	_mode = ""
	closed.emit()


func _hint_for(mode: String) -> String:
	match mode:
		"shop":
			return "点遮罩或「关闭」返回 · 长按货架卡仍是冻结"
		_:
			return "只读说明 · 点遮罩或「关闭」返回 · 底层点击已锁定"


func _build() -> void:
	## 全屏遮罩垫在卡片下面：MOUSE_FILTER_STOP 吃掉所有底层点击，点一下即关
	_mask = ColorRect.new()
	_mask.name = "InfoMask"
	_mask.color = MASK_COLOR
	_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mask.mouse_filter = Control.MOUSE_FILTER_STOP
	_mask.visible = false
	_mask.gui_input.connect(_on_mask_input)
	add_child(_mask)

	_card = PanelContainer.new()
	_card.name = "InfoCard"
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.add_theme_stylebox_override("panel", _frame_style())
	_card.custom_minimum_size = Vector2(560, 0)
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.anchor_top = 0.0
	_card.anchor_bottom = 0.0
	_card.offset_left = -280.0
	_card.offset_right = 280.0
	_card.offset_top = 168.0
	_card.offset_bottom = 168.0 + 520.0
	add_child(_card)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	_card.add_child(outer)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	outer.add_child(head)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(72, 72)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	head.add_child(_portrait)

	var head_col := VBoxContainer.new()
	head_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_col.add_theme_constant_override("separation", 4)
	head.add_child(head_col)

	_title = Label.new()
	_title.name = "Title"
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", UiArt.COL_INK)
	head_col.add_child(_title)

	_close_btn = Button.new()
	_close_btn.text = "关闭"
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.custom_minimum_size = Vector2(72, 36)
	UiArt.style_button(_close_btn, "ghost")
	_close_btn.pressed.connect(close_panel)
	head.add_child(_close_btn)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(0, 360)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_scroll)

	_body = VBoxContainer.new()
	_body.name = "Body"
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	_scroll.add_child(_body)

	_buy_btn = Button.new()
	_buy_btn.name = "BuyBtn"
	_buy_btn.focus_mode = Control.FOCUS_NONE
	_buy_btn.custom_minimum_size = Vector2(0, 48)
	UiArt.style_button(_buy_btn, "primary")
	_buy_btn.pressed.connect(func() -> void: buy_pressed.emit())
	outer.add_child(_buy_btn)

	_foot_hint = Label.new()
	_foot_hint.add_theme_font_size_override("font_size", 12)
	_foot_hint.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.55))
	_foot_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(_foot_hint)
	_apply_dock()


func _paint(model: Dictionary, portrait: Texture2D) -> void:
	for c in _body.get_children():
		c.queue_free()
	_portrait.texture = portrait
	var star := int(model.get("star", 0))
	var name := str(model.get("name", ""))
	_title.text = name if star <= 0 else "%s ★%d" % [name, star]

	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 6)
	_body.add_child(tags)
	_add_chip(tags, str(model.get("rarity_label", "")), Color(UiArt.COL_CREAM, 1.0))
	var row := str(model.get("row_label", ""))
	if row != "":
		_add_chip(tags, "推荐站位 %s" % row, Color(UiArt.COL_TEAL, 0.25))
	if model.has("price") and _mode == "shop":
		_add_chip(tags, "%d金" % int(model["price"]), Color(UiArt.COL_ACCENT, 0.30))
	elif str(model.get("side_label", "")) != "":
		_add_chip(tags, str(model.get("side_label", "")), Color(UiArt.COL_LEAF, 0.30))
	for h in model.get("habits", []):
		if typeof(h) == TYPE_DICTIONARY:
			_add_chip(tags, str((h as Dictionary).get("name", "")), Color("F5D15A"))

	if int(model.get("atk", 0)) > 0 or int(model.get("hp", 0)) > 0:
		var stats := HBoxContainer.new()
		stats.add_theme_constant_override("separation", 16)
		_body.add_child(stats)
		var atk_l := Label.new()
		atk_l.text = "攻击 %d" % int(model.get("atk", 0))
		atk_l.add_theme_font_size_override("font_size", 18)
		atk_l.add_theme_color_override("font_color", UiArt.COL_INK)
		stats.add_child(atk_l)
		var hp_l := Label.new()
		if model.has("hp_now"):
			hp_l.text = "生命 %d/%d" % [int(model["hp_now"]), int(model.get("hp", 0))]
		else:
			hp_l.text = "生命 %d" % int(model.get("hp", 0))
		hp_l.add_theme_font_size_override("font_size", 18)
		hp_l.add_theme_color_override("font_color", UiArt.COL_INK)
		stats.add_child(hp_l)

		var ladder_l := Label.new()
		var bits: PackedStringArray = PackedStringArray()
		for row_s in model.get("stat_ladder", []):
			if typeof(row_s) != TYPE_DICTIONARY:
				continue
			var d: Dictionary = row_s
			bits.append(
				"%d★ %d/%d" % [int(d.get("star", 0)), int(d.get("atk", 0)), int(d.get("hp", 0))]
			)
		ladder_l.text = "  ".join(bits)
		ladder_l.add_theme_font_size_override("font_size", 13)
		ladder_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.70))
		_body.add_child(ladder_l)

	var skill_name := str(model.get("skill_name", ""))
	if skill_name != "":
		var sk_title := Label.new()
		sk_title.text = "技能 · %s" % skill_name
		sk_title.add_theme_font_size_override("font_size", 16)
		sk_title.add_theme_color_override("font_color", UiArt.COL_ACCENT)
		_body.add_child(sk_title)
		var trig := Label.new()
		trig.text = "触发：%s" % str(model.get("skill_trigger", ""))
		trig.add_theme_font_size_override("font_size", 13)
		trig.add_theme_color_override("font_color", Color(UiArt.COL_ACCENT, 0.85))
		_body.add_child(trig)
		_body.add_child(_rich_skill_body(str(model.get("skill_body", ""))))

	var star3 := str(model.get("star3", ""))
	if star3 != "":
		var box := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(COL_STAR3_BG, 0.55)
		st.set_corner_radius_all(8)
		st.border_width_left = 1
		st.border_width_top = 1
		st.border_width_right = 1
		st.border_width_bottom = 1
		st.border_color = COL_BORDER
		st.content_margin_left = 10
		st.content_margin_right = 10
		st.content_margin_top = 6
		st.content_margin_bottom = 6
		box.add_theme_stylebox_override("panel", st)
		var s3 := Label.new()
		s3.text = "3★ %s" % star3
		s3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s3.add_theme_font_size_override("font_size", 13)
		s3.add_theme_color_override("font_color", UiArt.COL_INK)
		box.add_child(s3)
		_body.add_child(box)

	var habits: Array = model.get("habits", [])
	if not habits.is_empty():
		var h_title := Label.new()
		h_title.text = "习性（同习性凑够件数才生效）"
		h_title.add_theme_font_size_override("font_size", 13)
		h_title.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.70))
		_body.add_child(h_title)
		for h in habits:
			if typeof(h) != TYPE_DICTIONARY:
				continue
			var hd: Dictionary = h
			var line := Label.new()
			line.text = "%s：%s" % [str(hd.get("name", "")), str(hd.get("tier2", ""))]
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.add_theme_font_size_override("font_size", 13)
			line.add_theme_color_override("font_color", UiArt.COL_INK)
			_body.add_child(line)

	if str(model.get("item_name", "")) != "" and str(model.get("unit_id", "")) != "":
		var item_l := Label.new()
		item_l.text = (
			"饰品 · %s：%s" % [str(model.get("item_name", "")), str(model.get("item_summary", ""))]
		)
		item_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item_l.add_theme_font_size_override("font_size", 13)
		item_l.add_theme_color_override("font_color", UiArt.COL_INK)
		_body.add_child(item_l)
		_add_cost_label(str(model.get("item_cost", "")))
	elif str(model.get("unit_id", "")) == "" and str(model.get("skill_body", "")) != "":
		var summary := Label.new()
		summary.text = str(model.get("skill_body", ""))
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary.add_theme_font_size_override("font_size", 14)
		summary.add_theme_color_override("font_color", UiArt.COL_INK)
		_body.add_child(summary)
		_add_cost_label(str(model.get("item_cost", "")))


func _add_cost_label(cost: String) -> void:
	## 散件说明里的代价行：玫瑰色、不加描边，玩家一眼看到取舍。
	if cost.strip_edges() == "":
		return
	var line := Label.new()
	line.name = "CostLine"
	line.text = SkillInfoCopy.cost_line(cost)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", 14)
	line.add_theme_color_override("font_color", UiArt.COL_PINK)
	_body.add_child(line)


func _rich_skill_body(text: String) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.add_theme_font_size_override("normal_font_size", 15)
	rtl.add_theme_color_override("default_color", UiArt.COL_INK)
	rtl.custom_minimum_size = Vector2(0, 0)
	## 伤害 / 治疗 / 状态着色（按关键词）
	var colored := text
	colored = colored.replace("治疗 1", "[color=#3F6F3A]治疗 1[/color]")
	colored = colored.replace("治疗1", "[color=#3F6F3A]治疗1[/color]")
	colored = colored.replace("1 点生命", "[color=#3F6F3A]1 点生命[/color]")
	colored = colored.replace("等于自身攻击的伤害", "[color=#C85A6A]等于自身攻击的伤害[/color]")
	colored = colored.replace("当前伤害 ", "当前伤害 [color=#C85A6A]")
	if colored.find("[color=#C85A6A]") >= 0 and colored.ends_with("。"):
		## 粗暴闭合：把「当前伤害 N。」染红数字
		pass
	colored = _color_current_damage(colored)
	colored = colored.replace("一半", "[color=#C85A6A]一半[/color]")
	colored = colored.replace("犯困 1 拍", "[color=#3A7A8C]犯困 1 拍[/color]")
	colored = colored.replace("易空 1 拍", "[color=#3A7A8C]易空 1 拍[/color]")
	colored = colored.replace("必定打空", "[color=#3A7A8C]必定打空[/color]")
	colored = colored.replace("装死 1 拍", "[color=#3A7A8C]装死 1 拍[/color]")
	rtl.text = colored
	return rtl


func _color_current_damage(text: String) -> String:
	## 「当前伤害 8。」→ 数字染成伤害色
	var key := "当前伤害 "
	var i := text.find(key)
	if i < 0:
		return text
	var start := i + key.length()
	var end := start
	while end < text.length() and text[end] >= "0" and text[end] <= "9":
		end += 1
	if end == start:
		return text
	return (
		text.substr(0, start)
		+ "[color=#C85A6A]"
		+ text.substr(start, end - start)
		+ "[/color]"
		+ text.substr(end)
	)


func _add_chip(parent: Control, text: String, fill: Color) -> void:
	if text.is_empty():
		return
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", UiArt.COL_INK)
	var st := StyleBoxFlat.new()
	st.bg_color = fill if fill.a > 0.2 else Color(UiArt.COL_CREAM, 0.95)
	st.set_corner_radius_all(6)
	st.border_width_left = 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = COL_BORDER
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	l.add_theme_stylebox_override("normal", st)
	parent.add_child(l)


func _frame_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(UiArt.COL_CARD, 0.98)
	s.set_corner_radius_all(12)
	s.border_width_left = 1
	s.border_width_top = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.border_color = COL_BORDER
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 14
	s.content_margin_bottom = 12
	s.shadow_color = Color(COL_BORDER, 0.22)
	s.shadow_size = 12
	s.shadow_offset = Vector2(0, 4)
	return s


func _on_mask_input(event: InputEvent) -> void:
	## 遮罩只认「按下」：长按抬手落在遮罩上（长按触发时面板才打开）不会误关面板。
	if not _open:
		return
	var pressed_on_mask := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed_on_mask = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		pressed_on_mask = (event as InputEventScreenTouch).pressed
	if not pressed_on_mask:
		return
	_mask.accept_event()
	close_panel()
