class_name StageSelectParts
extends RefCounted

## 选关页静态构建 / 关卡卡 / 静态文案与样式块，从 view/stage_select_screen.gd 原样迁出，
## 行为 / 文案 / 节点名 / 尺寸 / 配色 / 信号接线逐字不变。
## 全 static：host 为 view/stage_select_screen.gd 的实例，动态读写 host._root / host._canvas /
## host._content / host._list / host._cards / host._locked / host._btn_go / host._hooks 并调
## host._select / host._on_go / host._apply_safe_insets / host._emit_hook；不反向引用宿主类。


static func build_chrome(host, parent: Control) -> Control:
	var root := Control.new()
	root.name = "StageSelectScreen"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	parent.add_child(root)
	host._root = root

	root.add_child(UiArt.make_background())

	## 与带队人页 / run_demo 同一套安全区：逻辑画布 720×1560 整体缩进刘海 / 底部横条安全区内。
	var canvas := LogicalCanvas.new()
	canvas.name = "StageSelectCanvas"
	root.add_child(canvas)
	canvas.set_safe_insets(DisplayLayout.current_insets())
	host._canvas = canvas
	var vp := root.get_viewport()
	if vp != null and not vp.size_changed.is_connected(host._apply_safe_insets):
		vp.size_changed.connect(host._apply_safe_insets)

	var content := Control.new()
	content.name = "StageSelectContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(content)
	host._content = content

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, UiThemeConfig.spacing("xl"))
	content.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	margin.add_child(col)

	var title_card := PanelContainer.new()
	title_card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(14, 1.0))
	col.add_child(title_card)
	var title := Label.new()
	title.name = "StageSelectTitle"
	title.text = I18n.t("stage.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title_card.add_child(title)

	var top_spacer := Control.new()
	top_spacer.name = "StageTopSpacer"
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top_spacer)

	var list := VBoxContainer.new()
	list.name = "StageCardList"
	list.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	col.add_child(list)
	host._list = list

	var bottom_spacer := Control.new()
	bottom_spacer.name = "StageBottomSpacer"
	bottom_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bottom_spacer)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(bottom)

	var back := Button.new()
	back.name = "BtnStageBack"
	back.text = I18n.t("stage.back")
	back.custom_minimum_size = Vector2(140, 48)
	UiArt.set_button_icon(back, "back")
	UiArt.style_button(back, "paper")
	back.pressed.connect(func() -> void: host._emit_hook("on_back"))
	bottom.add_child(back)

	var btn_go := Button.new()
	btn_go.name = "BtnStageGo"
	btn_go.text = I18n.t("stage.go")
	btn_go.custom_minimum_size = Vector2(140, 48)
	btn_go.disabled = true
	UiArt.set_button_icon(btn_go, "go")
	UiArt.style_button(btn_go, "primary")
	btn_go.pressed.connect(host._on_go)
	bottom.add_child(btn_go)
	host._btn_go = btn_go

	return root


static func make_card(host, entry: Dictionary, metas: Array, index: int) -> Control:
	var stage_id := str(entry.get("id", ""))
	var locked := not bool(entry.get("unlocked", false))
	host._locked[stage_id] = locked
	var card := PanelContainer.new()
	card.name = "StageCard_%s" % stage_id
	card.add_theme_stylebox_override("panel", card_style(stage_id, false, locked))
	card.custom_minimum_size = Vector2(0, 150)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	if not locked:
		card.gui_input.connect(
			func(ev: InputEvent) -> void:
				if _is_left_click(ev):
					host._select(stage_id)
		)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var emblem := TextureRect.new()
	emblem.name = "StageSprite_%s" % stage_id
	emblem.custom_minimum_size = Vector2(96, 96)
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var emblem_unit := emblem_unit_id(stage_id)
	if emblem_unit != "":
		var tex := UnitSprites.load_idle_texture(emblem_unit)
		emblem.texture_filter = UnitArtFlat.filter_for(tex)
		if tex != null:
			emblem.texture = tex
	if locked:
		emblem.modulate = Color(1, 1, 1, 0.45)
	row.add_child(emblem)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_col)

	var dim := Color(UiArt.COL_INK, 0.68)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(head)
	var name_l := Label.new()
	name_l.name = "StageName_%s" % stage_id
	name_l.text = stage_name(stage_id, str(entry.get("name", stage_id)))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	name_l.add_theme_color_override("font_color", dim if locked else UiArt.COL_INK)
	head.add_child(name_l)
	## 已通关标记：通关过的关卡在名字右侧挂叶绿胶囊（无描边；未通关/锁定不显示）。
	var cleared_l := Label.new()
	cleared_l.name = "StageCleared_%s" % stage_id
	cleared_l.visible = bool(entry.get("cleared", false))
	cleared_l.text = I18n.t("stage.cleared")
	cleared_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cleared_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cleared_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	cleared_l.add_theme_color_override("font_color", UiArt.COL_LEAF_DK)
	cleared_l.add_theme_stylebox_override("normal", UiArt.chip_style(Color(UiArt.COL_LEAF, 0.22)))
	head.add_child(cleared_l)

	var meta_l := Label.new()
	meta_l.name = "StageMeta_%s" % stage_id
	meta_l.text = stage_summary(stage_id, int(entry.get("order", index + 1)))
	meta_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	meta_l.add_theme_color_override("font_color", dim if locked else Color(UiArt.COL_INK, 0.82))
	text_col.add_child(meta_l)

	var mod_text := modifier_text(stage_id)
	var mod_l := Label.new()
	mod_l.name = "StageModifier_%s" % stage_id
	mod_l.visible = mod_text != ""
	mod_l.text = mod_text
	mod_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mod_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	mod_l.add_theme_color_override("font_color", dim if locked else UiArt.COL_ACCENT_DK)
	text_col.add_child(mod_l)

	var lock_l := Label.new()
	lock_l.name = "StageLock_%s" % stage_id
	lock_l.visible = locked
	lock_l.text = lock_hint(entry, metas, index)
	lock_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lock_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	lock_l.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	text_col.add_child(lock_l)

	host._cards[stage_id] = card
	return card


static func _is_left_click(ev: InputEvent) -> bool:
	return ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT


static func card_style(_stage_id: String, selected: bool, locked: bool = false) -> StyleBox:
	if selected:
		return UiArt.flat_style("card_selected", 16, 14, 16, 14)
	if locked:
		## 锁定卡用不透明纸深一档，避免半透明透出背景木屋让锁定提示难读。
		return UiArt.soft_panel_style(
			Color(UiArt.COL_PAPER_MID, 0.97), UiThemeConfig.radius("lg"), 16
		)
	return UiArt.wood_frame_style(16, 1.0)


static func stage_summary(stage_id: String, order: int) -> String:
	var stage := StageService.load_stage(stage_id)
	if stage.is_empty():
		return I18n.t("stage.summary_station", {"order": order})
	var raw_rounds: Variant = stage.get("rounds", [])
	var rounds: int = (raw_rounds as Array).size() if typeof(raw_rounds) == TYPE_ARRAY else 0
	var hearts := RunEconomy.starting_hearts()
	var economy: Variant = stage.get("economy", {})
	if typeof(economy) == TYPE_DICTIONARY:
		var overrides: Variant = (economy as Dictionary).get("overrides", {})
		if (
			typeof(overrides) == TYPE_DICTIONARY
			and (overrides as Dictionary).has("starting_hearts")
		):
			hearts = int((overrides as Dictionary)["starting_hearts"])
	var events := 0
	var per_round := 0
	var events_cfg: Variant = stage.get("events", {})
	if typeof(events_cfg) == TYPE_DICTIONARY:
		var enabled: Variant = (events_cfg as Dictionary).get("enabled", [])
		if typeof(enabled) == TYPE_ARRAY:
			events = (enabled as Array).size()
		per_round = int((events_cfg as Dictionary).get("per_round", 0))
	var event_text := (
		I18n.t("stage.summary_event", {"count": events})
		if per_round > 0 and events > 0
		else I18n.t("stage.summary_no_events")
	)
	if bool(stage.get("hard", false)):
		return I18n.t(
			"stage.summary_hard", {"rounds": rounds, "hearts": hearts, "events": event_text}
		)
	return I18n.t(
		"stage.summary_normal",
		{"order": order, "rounds": rounds, "hearts": hearts, "events": event_text}
	)


static func stage_name(stage_id: String, raw: String) -> String:
	return I18n.content_text("stages", stage_id, "name", raw)


static func modifier_text(stage_id: String) -> String:
	## 关卡专属规则摘要（data 的 modifier 段 → 双表 stage.modifier.* 文案）；无规则返回空串。
	var modifier: Variant = StageService.load_stage(stage_id).get("modifier", {})
	if typeof(modifier) != TYPE_DICTIONARY:
		return ""
	return StageModifiers.card_text(modifier as Dictionary)


static func lock_hint(entry: Dictionary, metas: Array, index: int) -> String:
	## 优先读关卡数据的 unlock_after（困难关等分支关）；否则沿用「上一关」。
	var after_id := str(entry.get("unlock_after", ""))
	var prev_name := ""
	if after_id != "":
		prev_name = stage_name(after_id, str(StageService.load_stage(after_id).get("name", "")))
	if prev_name == "" and index > 0:
		var prev_entry: Dictionary = metas[index - 1]
		var prev_id := str(prev_entry.get("id", ""))
		prev_name = stage_name(prev_id, str(prev_entry.get("name", "")))
	if prev_name == "":
		return I18n.t("stage.locked_prev")
	return I18n.t("stage.locked_named", {"name": prev_name})


static func emblem_unit_id(stage_id: String) -> String:
	## 关卡首回合第一位敌将立绘做站点标识：数据驱动，不按关卡 id 写死。
	var raw_rounds: Variant = StageService.load_stage(stage_id).get("rounds", [])
	if typeof(raw_rounds) != TYPE_ARRAY or (raw_rounds as Array).is_empty():
		return ""
	var first: Variant = (raw_rounds as Array)[0]
	if typeof(first) != TYPE_DICTIONARY:
		return ""
	var enemy: Variant = (first as Dictionary).get("enemy", [])
	if typeof(enemy) != TYPE_ARRAY or (enemy as Array).is_empty():
		return ""
	var lead: Variant = (enemy as Array)[0]
	if typeof(lead) != TYPE_DICTIONARY:
		return ""
	return str((lead as Dictionary).get("unit_id", ""))
