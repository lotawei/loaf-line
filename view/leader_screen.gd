class_name LeaderScreen
extends RefCounted

## 带队人选择页：三张木框卡 + 返回/出发。卡上用起始宠物待机精灵，不要剪影/预留文案。

var _root: Control
var _selected: String = ""
var _cards: Dictionary = {}
var _btn_go: Button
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

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 28)
	_root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	margin.add_child(col)

	var title_card := PanelContainer.new()
	title_card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(14, 1.0))
	col.add_child(title_card)
	var title := Label.new()
	title.name = "LeaderTitle"
	title.text = "带队人"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title_card.add_child(title)

	var top_spacer := Control.new()
	top_spacer.name = "LeaderTopSpacer"
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top_spacer)

	var list := VBoxContainer.new()
	list.name = "LeaderCardList"
	list.add_theme_constant_override("separation", 12)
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
	bottom.add_theme_constant_override("separation", 16)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(bottom)

	var back := Button.new()
	back.name = "BtnLeaderBack"
	back.text = "返回"
	back.custom_minimum_size = Vector2(140, 48)
	back.add_theme_font_size_override("font_size", 15)
	UiArt.style_button(back, "paper")
	back.pressed.connect(
		func() -> void:
			if _hooks.has("on_back"):
				_hooks["on_back"].call()
	)
	bottom.add_child(back)

	_btn_go = Button.new()
	_btn_go.name = "BtnLeaderGo"
	_btn_go.text = "出发"
	_btn_go.custom_minimum_size = Vector2(140, 48)
	_btn_go.add_theme_font_size_override("font_size", 15)
	_btn_go.disabled = true
	UiArt.style_button(_btn_go, "primary")
	_btn_go.pressed.connect(_on_go)
	bottom.add_child(_btn_go)

	return _root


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
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)

	var sprite := TextureRect.new()
	sprite.name = "LeaderSprite_%s" % leader_id
	sprite.custom_minimum_size = Vector2(96, 96)
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var starter := str(def.get("starter_unit_id", ""))
	var tex := UnitSprites.load_idle_texture(starter)
	if tex != null:
		sprite.texture = tex
	row.add_child(sprite)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 4)
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_col)

	var name_l := Label.new()
	name_l.name = "LeaderName_%s" % leader_id
	name_l.text = str(def.get("name", leader_id))
	name_l.add_theme_font_size_override("font_size", 20)
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	text_col.add_child(name_l)

	var starter_l := Label.new()
	starter_l.name = "LeaderStarter_%s" % leader_id
	starter_l.text = "起始：%s" % str(def.get("starter_name", starter))
	starter_l.add_theme_font_size_override("font_size", 14)
	starter_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.78))
	text_col.add_child(starter_l)

	var passive_l := Label.new()
	passive_l.name = "LeaderPassive_%s" % leader_id
	passive_l.text = str(def.get("passive", ""))
	passive_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	passive_l.add_theme_font_size_override("font_size", 13)
	passive_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.85))
	text_col.add_child(passive_l)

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


static func _card_style(selected: bool) -> StyleBoxFlat:
	## 仍是木框卡：选中时描边换成 accent 并加粗，底色铺一层暖 accent，投影改 accent。
	## 不加小圆点、不加圆圈标记。
	var style := UiArt.wood_frame_style(16, 1.0)
	if not selected:
		return style
	style.border_color = UiArt.COL_ACCENT
	style.set_border_width_all(6)
	style.bg_color = UiArt.COL_CARD.lerp(UiArt.COL_ACCENT, 0.22)
	style.shadow_color = Color(UiArt.COL_ACCENT, 0.45)
	style.shadow_size = 16
	style.shadow_offset = Vector2(0, 0)
	return style


func _on_go() -> void:
	if _selected == "":
		return
	if _hooks.has("on_depart"):
		_hooks["on_depart"].call(_selected)
