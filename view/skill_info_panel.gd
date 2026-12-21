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

## 面板落位：战斗浮在上半部；商店的棋盘已放大到 230~1036，面板落在棋盘上半区
## （商店隐藏敌阵，只盖空草垫）——不挡我方棋子格、货架 / 备战席 / 底部按钮。
const DOCK_UPPER := "upper"
const DOCK_SHOP := "shop"
const UPPER_TOP := 168.0
const UPPER_HEIGHT := 520.0
const SHOP_TOP := 150.0
const SHOP_BOTTOM := 536.0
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
		_buy_btn.text = I18n.t("skill_info.buy", {"price": int(model.get("price", 1))})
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
			return I18n.t("skill_info.hint_shop")
		_:
			return I18n.t("skill_info.hint_readonly")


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
	outer.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	_card.add_child(outer)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	outer.add_child(head)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(72, 72)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = UnitArtFlat.filter_for(null)
	head.add_child(_portrait)

	var head_col := VBoxContainer.new()
	head_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	head.add_child(head_col)

	_title = Label.new()
	_title.name = "Title"
	_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	_title.add_theme_color_override("font_color", UiArt.COL_INK)
	head_col.add_child(_title)

	_close_btn = Button.new()
	_close_btn.text = I18n.t("skill_info.close")
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.custom_minimum_size = Vector2(72, 36)
	UiArt.style_button(_close_btn, "ghost")
	_close_btn.pressed.connect(close_panel)
	head.add_child(_close_btn)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(0, 360)
	UiArt.style_scroll(_scroll)
	outer.add_child(_scroll)

	_body = VBoxContainer.new()
	_body.name = "Body"
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## xs(4) 而非 sm(8)：9 行内容叠起来省 32px，正文 + 3★ + 两条习性才能在面板里看全。
	## 再收紧到 1px：新增两条「当前队伍」进度后，正文 + 3★ + 两条习性仍在 335 高滚动区整段可见。
	_body.add_theme_constant_override("separation", maxi(1, int(UiThemeConfig.spacing("xs") / 4)))
	_scroll.add_child(_body)

	_buy_btn = Button.new()
	_buy_btn.name = "BuyBtn"
	_buy_btn.focus_mode = Control.FOCUS_NONE
	_buy_btn.custom_minimum_size = Vector2(0, 48)
	UiArt.style_button(_buy_btn, "primary")
	_buy_btn.pressed.connect(func() -> void: buy_pressed.emit())
	outer.add_child(_buy_btn)

	_foot_hint = Label.new()
	_foot_hint.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	_foot_hint.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.55))
	_foot_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(_foot_hint)
	_apply_dock()


func _paint(model: Dictionary, portrait: Texture2D) -> void:
	for c in _body.get_children():
		c.queue_free()
	_portrait.texture = portrait
	_portrait.texture_filter = UnitArtFlat.filter_for(portrait)
	var star := int(model.get("star", 0))
	var name := str(model.get("name", ""))
	_title.text = name if star <= 0 else "%s ★%d" % [name, star]

	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	_body.add_child(tags)
	_add_chip(tags, str(model.get("rarity_label", "")), Color(UiArt.COL_CREAM, 1.0))
	var row := str(model.get("row_label", ""))
	if row != "":
		_add_chip(
			tags, I18n.t("skill_info.recommended_row", {"row": row}), Color(UiArt.COL_TEAL, 0.25)
		)
	if model.has("price") and _mode == "shop":
		_add_chip(
			tags,
			I18n.t("skill_info.price_chip", {"price": int(model["price"])}),
			Color(UiArt.COL_ACCENT, 0.30)
		)
	elif str(model.get("side_label", "")) != "":
		_add_chip(tags, str(model.get("side_label", "")), Color(UiArt.COL_LEAF, 0.30))
	for h in model.get("habits", []):
		if typeof(h) == TYPE_DICTIONARY:
			_add_chip(tags, str((h as Dictionary).get("name", "")), Color("F5D15A"))

	if int(model.get("atk", 0)) > 0 or int(model.get("hp", 0)) > 0:
		var stats := HBoxContainer.new()
		stats.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
		_body.add_child(stats)
		var atk_l := Label.new()
		atk_l.text = I18n.t("skill_info.atk", {"atk": int(model.get("atk", 0))})
		atk_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		atk_l.add_theme_color_override("font_color", UiArt.COL_INK)
		stats.add_child(atk_l)
		var hp_l := Label.new()
		if model.has("hp_now"):
			hp_l.text = I18n.t(
				"skill_info.hp_now", {"hp_now": int(model["hp_now"]), "hp": int(model.get("hp", 0))}
			)
		else:
			hp_l.text = I18n.t("skill_info.hp", {"hp": int(model.get("hp", 0))})
		hp_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		hp_l.add_theme_color_override("font_color", UiArt.COL_INK)
		stats.add_child(hp_l)
		## 星级成长与攻血同一行：省一行 33px，12 只池的正文 + 3★ + 两条习性在商店面板里整段看全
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
		ladder_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		ladder_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.70))
		stats.add_child(ladder_l)

	var skill_name := str(model.get("skill_name", ""))
	if skill_name != "":
		var sk_title := Label.new()
		sk_title.text = I18n.t("skill_info.title", {"name": skill_name})
		sk_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		sk_title.add_theme_color_override("font_color", UiArt.COL_ACCENT)
		_body.add_child(sk_title)
		var trig := Label.new()
		trig.text = I18n.t("skill_info.trigger", {"trigger": str(model.get("skill_trigger", ""))})
		trig.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		trig.add_theme_color_override("font_color", Color(UiArt.COL_ACCENT, 0.85))
		_body.add_child(trig)
		var one_star := Label.new()
		one_star.name = "Star1Label"
		one_star.text = I18n.t("skill_info.star1")
		one_star.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
		one_star.add_theme_color_override("font_color", Color(UiArt.COL_ACCENT, 0.85))
		_body.add_child(one_star)
		_body.add_child(_rich_skill_body(str(model.get("skill_body", ""))))

	var star2 := str(model.get("star2", ""))
	if star2 != "":
		var box2 := PanelContainer.new()
		box2.name = "Star2Box"
		box2.add_theme_stylebox_override("panel", UiArt.flat_style("chip_paper", 12, 5, 12, 5))
		var s2 := Label.new()
		s2.name = "Star2Label"
		s2.text = "2★ %s" % star2
		s2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s2.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
		s2.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
		box2.add_child(s2)
		_body.add_child(box2)

	var star3 := str(model.get("star3", ""))
	if star3 != "":
		var star3_pending := bool(model.get("star3_pending", false))
		var box := PanelContainer.new()
		box.name = "Star3Box"
		box.add_theme_stylebox_override(
			"panel", UiArt.flat_style("chip_paper" if star3_pending else "chip_pink", 12, 6, 12, 6)
		)
		var s3 := Label.new()
		s3.name = "Star3Label"
		## 未实装的 3★ 文案自带「（3★ 升级待实装）」前缀，不再重复「3★」。
		s3.text = star3 if star3_pending else "3★ %s" % star3
		s3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s3.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		s3.add_theme_color_override(
			"font_color", Color(UiArt.COL_INK, 0.68) if star3_pending else UiArt.COL_INK
		)
		box.add_child(s3)
		_body.add_child(box)

	var habits: Array = model.get("habits", [])
	if not habits.is_empty():
		var h_title := Label.new()
		h_title.text = I18n.t("skill_info.habit_title")
		h_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
		h_title.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.70))
		_body.add_child(h_title)
		for h in habits:
			if typeof(h) != TYPE_DICTIONARY:
				continue
			var hd: Dictionary = h
			var line := Label.new()
			line.text = "%s：%s" % [str(hd.get("name", "")), str(hd.get("tier2", ""))]
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
			line.add_theme_color_override("font_color", UiArt.COL_INK)
			_body.add_child(line)
			var prog := _habit_progress_label(hd)
			if prog != null:
				_body.add_child(prog)

	if str(model.get("item_name", "")) != "" and str(model.get("unit_id", "")) != "":
		var item_l := Label.new()
		item_l.text = (
			I18n
			. t(
				"skill_info.item_line",
				{
					"name": str(model.get("item_name", "")),
					"summary": str(model.get("item_summary", "")),
				}
			)
		)
		item_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		item_l.add_theme_color_override("font_color", UiArt.COL_INK)
		_body.add_child(item_l)
		_add_cost_label(str(model.get("item_cost", "")))
	elif str(model.get("unit_id", "")) == "" and str(model.get("skill_body", "")) != "":
		var summary := Label.new()
		summary.text = str(model.get("skill_body", ""))
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		summary.add_theme_color_override("font_color", UiArt.COL_INK)
		_body.add_child(summary)
		_add_cost_label(str(model.get("item_cost", "")))


func _habit_progress_label(hd: Dictionary) -> Label:
	## 当前队伍进度（由 RunDemoSkillInfo 从 SynergyModel 传入）：只显示 已激活 / 差 1 / 灰。
	var raw: Variant = hd.get("progress", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var prog: Dictionary = raw
	if not prog.has("count"):
		return null
	var count := int(prog.get("count", 0))
	var first_need := int(prog.get("first_need", 2))
	var active_tier := int(prog.get("active_tier", 0))
	var is_active := active_tier >= first_need and active_tier > 0
	var suffix := ""
	if is_active:
		suffix = I18n.t("skill_info.habit_active_suffix")
	elif first_need - count == 1:
		suffix = I18n.t("skill_info.habit_one_short_suffix")
	var label := Label.new()
	label.name = "HabitProgress_%s" % str(hd.get("id", ""))
	label.text = I18n.t(
		"skill_info.habit_progress", {"count": count, "need": first_need, "suffix": suffix}
	)
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
	if is_active:
		label.add_theme_color_override("font_color", UiArt.COL_LEAF_DK)
	elif first_need - count == 1:
		label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.68))
	else:
		label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.48))
	label.set_meta("habit_id", str(hd.get("id", "")))
	return label


func _add_cost_label(cost: String) -> void:
	## 散件说明里的代价行：玫瑰色、不加描边，玩家一眼看到取舍。
	if cost.strip_edges() == "":
		return
	var line := Label.new()
	line.name = "CostLine"
	line.text = SkillInfoCopy.cost_line(cost)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	line.add_theme_color_override("font_color", UiArt.COL_PINK)
	_body.add_child(line)


func _rich_skill_body(text: String) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.add_theme_font_size_override("normal_font_size", UiThemeConfig.font_size("body"))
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
	l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	l.add_theme_color_override("font_color", UiArt.COL_INK)
	l.add_theme_stylebox_override(
		"normal", UiArt.mini_chip_style(fill if fill.a > 0.2 else UiArt.COL_CREAM)
	)
	parent.add_child(l)


func _frame_style() -> StyleBox:
	return UiArt.paper_style(16, 1.0)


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
