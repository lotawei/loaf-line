class_name TitleScreen
extends RefCounted

## 标题页：趴趴战线 / Loaf Line；开始冒险、设置。
## 不做登录、账号、云同步；不画原型底部的预留进度框。


func build(parent: Control, hooks: Dictionary) -> Control:
	var root := Control.new()
	root.name = "TitleScreen"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(root)

	var bg := UiArt.make_background()
	root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var card := PanelContainer.new()
	card.name = "TitleCard"
	card.custom_minimum_size = Vector2(560, 0)
	card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(22, 1.0))
	center.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xl"))
	card.add_child(col)

	var plaque := PanelContainer.new()
	plaque.name = "TitlePlaque"
	plaque.add_theme_stylebox_override("panel", UiArt.wood_frame_style(14, 1.0))
	col.add_child(plaque)
	var plaque_col := VBoxContainer.new()
	plaque_col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	plaque.add_child(plaque_col)

	var title_l := Label.new()
	title_l.name = "TitleMain"
	title_l.text = I18n.t("title.main")
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("title"))
	title_l.add_theme_color_override("font_color", UiArt.COL_INK)
	plaque_col.add_child(title_l)

	var sub := Label.new()
	sub.name = "TitleSub"
	sub.text = I18n.t("title.sub")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	sub.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	plaque_col.add_child(sub)

	var shelf := _mascot_shelf()
	col.add_child(shelf)

	var start := Button.new()
	start.name = "BtnStartAdventure"
	start.text = I18n.t("title.start")
	start.custom_minimum_size = Vector2(0, 56)
	UiArt.set_button_icon(start, "go")
	UiArt.style_button(start, "primary")
	start.pressed.connect(hooks["on_start"])
	col.add_child(start)

	## 每日挑战入口：初始文案与 app_shell 刷新同源（DailyChallenge.title()）；日期 + 今日最佳由 app_shell 刷新。
	var daily := Button.new()
	daily.name = "BtnDailyChallenge"
	daily.text = DailyChallenge.title()
	daily.custom_minimum_size = Vector2(0, 52)
	daily.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	UiArt.style_button(daily, "paper")
	daily.pressed.connect(
		func() -> void:
			if hooks.has("on_daily"):
				hooks["on_daily"].call()
	)
	col.add_child(daily)

	## 有断点存档时才显示（app_shell 刷新显隐与摘要文本）；无存档时不占布局、不影响标题页视觉。
	var cont := Button.new()
	cont.name = "BtnContinueRun"
	cont.text = I18n.t("title.continue")
	cont.visible = false
	cont.custom_minimum_size = Vector2(0, 52)
	UiArt.set_button_icon(cont, "go")
	UiArt.style_button(cont, "paper")
	cont.pressed.connect(
		func() -> void:
			if hooks.has("on_continue"):
				hooks["on_continue"].call()
	)
	col.add_child(cont)

	var collection := Button.new()
	collection.name = "BtnCollection"
	collection.text = I18n.t("title.collection")
	collection.custom_minimum_size = Vector2(0, 48)
	collection.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	UiArt.style_button(collection, "paper")
	collection.pressed.connect(
		func() -> void:
			if hooks.has("on_collection"):
				hooks["on_collection"].call()
	)
	col.add_child(collection)

	var settings := Button.new()
	settings.name = "BtnSettings"
	settings.text = I18n.t("title.settings")
	settings.custom_minimum_size = Vector2(0, 48)
	settings.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	UiArt.style_button(settings, "paper")
	settings.pressed.connect(hooks["on_settings"])
	col.add_child(settings)

	return root


func _mascot_shelf() -> Control:
	## 木架装饰：用已有六只 idle 立绘摆两排，不引入新资源。
	var frame := PanelContainer.new()
	frame.name = "TitleShelf"
	frame.add_theme_stylebox_override("panel", UiArt.wood_frame_style(12, 1.0))
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	frame.add_child(wrap)
	var rows := [
		["snore_cotton", "otter_towel"],
		["corgi_wiggle", "hamster_cheek", "sparrow_chorus"],
	]
	for ids in rows:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
		wrap.add_child(row)
		for unit_id in ids:
			var tex := UnitSprites.load_idle_texture(str(unit_id))
			var sprite := TextureRect.new()
			sprite.custom_minimum_size = Vector2(72, 72)
			sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sprite.texture_filter = UnitArtFlat.filter_for(tex)
			sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if tex != null:
				sprite.texture = tex
			row.add_child(sprite)
	return frame
