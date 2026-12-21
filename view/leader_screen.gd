class_name LeaderScreen
extends RefCounted

## 带队人选择页：三张木框卡 + 返回/出发。卡上用起始宠物待机精灵，不要剪影/预留文案。

var _root: Control
var _canvas: LogicalCanvas
var _content: Control
var _selected: String = ""
var _cards: Dictionary = {}
var _btn_go: Button
var _btn_continue: Button
var _hooks: Dictionary = {}


func build(parent: Control, hooks: Dictionary) -> Control:
	_hooks = hooks
	_selected = ""
	_root = Control.new()
	_root.name = "LeaderScreen"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	parent.add_child(_root)

	_root.add_child(UiArt.make_background())

	## 与 run_demo 同一套安全区：逻辑画布 720×1560 整体缩进刘海 / 底部横条安全区内。
	_canvas = LogicalCanvas.new()
	_canvas.name = "LogicalCanvas"
	_root.add_child(_canvas)
	_canvas.set_safe_insets(DisplayLayout.current_insets())
	var vp := _root.get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_insets):
		vp.size_changed.connect(_apply_safe_insets)

	_content = Control.new()
	_content.name = "LeaderContent"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(_content)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", UiThemeConfig.spacing("xl"))
	margin.add_theme_constant_override("margin_right", UiThemeConfig.spacing("xl"))
	margin.add_theme_constant_override("margin_top", UiThemeConfig.spacing("xl"))
	margin.add_theme_constant_override("margin_bottom", UiThemeConfig.spacing("xl"))
	_content.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	margin.add_child(col)

	var title_card := PanelContainer.new()
	title_card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(14, 1.0))
	col.add_child(title_card)
	var title := Label.new()
	title.name = "LeaderTitle"
	title.text = I18n.t("leader.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title_card.add_child(title)

	## 有断点存档时才显示（app_shell 刷新显隐与摘要文本）；无存档时不占布局。
	_btn_continue = Button.new()
	_btn_continue.name = "BtnLeaderContinue"
	_btn_continue.text = I18n.t("leader.continue")
	_btn_continue.visible = false
	_btn_continue.custom_minimum_size = Vector2(0, 52)
	UiArt.set_button_icon(_btn_continue, "go")
	UiArt.style_button(_btn_continue, "paper")
	_btn_continue.pressed.connect(
		func() -> void:
			if _hooks.has("on_continue"):
				_hooks["on_continue"].call()
	)
	col.add_child(_btn_continue)

	var top_spacer := Control.new()
	top_spacer.name = "LeaderTopSpacer"
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top_spacer)

	var list := VBoxContainer.new()
	list.name = "LeaderCardList"
	list.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	col.add_child(list)

	var leaders := LeaderCatalog.new()
	leaders.load_all()
	## 固定展示顺序：暖垫店长、公园巡查员、浴场救生员
	var order := ["warm_pad_keeper", "park_ranger", "bath_lifeguard"]
	for leader_id in order:
		var def: Dictionary = leaders.get_leader(leader_id)
		if def.is_empty():
			continue
		list.add_child(_make_card(leader_id, def))

	## 上下等权弹性留白：三张卡在「标题与底部按钮之间」的可用区里垂直居中，底部按钮固定贴底。
	var bottom_spacer := Control.new()
	bottom_spacer.name = "LeaderBottomSpacer"
	bottom_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bottom_spacer)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(bottom)

	var back := Button.new()
	back.name = "BtnLeaderBack"
	back.text = I18n.t("leader.back")
	back.custom_minimum_size = Vector2(140, 48)
	UiArt.set_button_icon(back, "back")
	UiArt.style_button(back, "paper")
	back.pressed.connect(
		func() -> void:
			if _hooks.has("on_back"):
				_hooks["on_back"].call()
	)
	bottom.add_child(back)

	_btn_go = Button.new()
	_btn_go.name = "BtnLeaderGo"
	_btn_go.text = I18n.t("leader.go")
	_btn_go.custom_minimum_size = Vector2(140, 48)
	_btn_go.disabled = true
	UiArt.set_button_icon(_btn_go, "go")
	UiArt.style_button(_btn_go, "primary")
	_btn_go.pressed.connect(_on_go)
	bottom.add_child(_btn_go)

	return _root


func apply_safe_insets(insets: Dictionary) -> void:
	## 测试 / 旋转分屏变化时重喂安全区：只动画布整体 transform，画布内逻辑坐标不变。
	if _canvas == null:
		return
	_canvas.set_safe_insets(insets)


func _apply_safe_insets() -> void:
	apply_safe_insets(DisplayLayout.current_insets())


func selected_leader_id() -> String:
	return _selected


func _make_card(leader_id: String, def: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.name = "LeaderCard_%s" % leader_id
	card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(16, 1.0))
	card.custom_minimum_size = Vector2(0, 132)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(
		func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_select(leader_id)
	)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	card.add_child(row)

	var sprite := TextureRect.new()
	sprite.name = "LeaderSprite_%s" % leader_id
	sprite.custom_minimum_size = Vector2(96, 96)
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var starter := str(def.get("starter_unit_id", ""))
	var tex := UnitSprites.load_idle_texture(starter)
	sprite.texture_filter = UnitArtFlat.filter_for(tex)
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex != null:
		sprite.texture = tex
	row.add_child(sprite)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_col)

	var name_l := Label.new()
	name_l.name = "LeaderName_%s" % leader_id
	name_l.text = I18n.content_text("leaders", leader_id, "name", str(def.get("name", leader_id)))
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	text_col.add_child(name_l)

	var starter_l := Label.new()
	starter_l.name = "LeaderStarter_%s" % leader_id
	var starter_name := I18n.content_text(
		"units", starter, "name", str(def.get("starter_name", starter))
	)
	starter_l.text = I18n.t("leader.starter", {"name": starter_name})
	starter_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	starter_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.78))
	text_col.add_child(starter_l)

	var passive_l := Label.new()
	passive_l.name = "LeaderPassive_%s" % leader_id
	passive_l.text = I18n.content_text("leaders", leader_id, "passive", str(def.get("passive", "")))
	passive_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	passive_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	passive_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.85))
	text_col.add_child(passive_l)

	var stages_l := Label.new()
	stages_l.name = "LeaderStages_%s" % leader_id
	stages_l.text = SkillInfoCopy.leader_stage_line(def)
	stages_l.tooltip_text = SkillInfoCopy.leader_stage_tooltip(def)
	stages_l.mouse_filter = Control.MOUSE_FILTER_PASS
	stages_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stages_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	stages_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	text_col.add_child(stages_l)

	_cards[leader_id] = card
	return card


func clear_selection() -> void:
	## 每次进入选择页都从「没选」开始：没选不能出发，也不带上一趟的选择。
	_select("")


func _select(leader_id: String) -> void:
	_selected = leader_id
	_btn_go.disabled = _selected == ""
	for id in _cards.keys():
		var card: PanelContainer = _cards[id]
		card.add_theme_stylebox_override("panel", _card_style(str(id) == leader_id))


static func _card_style(selected: bool) -> StyleBox:
	## 像素风选中：不描边，整块底换成肚皮暖底 + 焦糖厚度边（card_selected），
	## 未选中是普通厚木面板（panel_wood）。只换色块，不加圆点/圆圈标记。
	if selected:
		return UiArt.flat_style("card_selected", 16, 14, 16, 14)
	return UiArt.wood_frame_style(16, 1.0)


func _on_go() -> void:
	if _selected == "":
		return
	if _hooks.has("on_depart"):
		_hooks["on_depart"].call(_selected)
