class_name StageSelectScreen
extends RefCounted

## 选关页组件（主流程内嵌 + stage_select 路由页复用）：
## 关卡卡按 StageService 索引顺序渲染（名字 / 站序 / 回合数 / 心数 / 事件数 / 首回合敌将立绘）；
## 未解锁卡不可选并显示解锁条件（通关上一关），已解锁卡点选后「出发」回调 on_depart(stage_id)。
## 只读关卡数据与传入的 meta，不直接读写存档（app_shell / 路由页传 meta 进 refresh）。

var _root: Control
var _canvas: LogicalCanvas
var _content: Control
var _list: VBoxContainer
var _selected: String = ""
var _cards: Dictionary = {}
var _locked: Dictionary = {}
var _btn_go: Button
var _hooks: Dictionary = {}


func build(parent: Control, hooks: Dictionary) -> Control:
	_hooks = hooks
	_selected = ""
	_root = Control.new()
	_root.name = "StageSelectScreen"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	parent.add_child(_root)

	_root.add_child(UiArt.make_background())

	## 与带队人页 / run_demo 同一套安全区：逻辑画布 720×1560 整体缩进刘海 / 底部横条安全区内。
	_canvas = LogicalCanvas.new()
	_canvas.name = "StageSelectCanvas"
	_root.add_child(_canvas)
	_canvas.set_safe_insets(DisplayLayout.current_insets())
	var vp := _root.get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_insets):
		vp.size_changed.connect(_apply_safe_insets)

	_content = Control.new()
	_content.name = "StageSelectContent"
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

	_list = VBoxContainer.new()
	_list.name = "StageCardList"
	_list.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	col.add_child(_list)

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
	back.pressed.connect(
		func() -> void:
			if _hooks.has("on_back"):
				_hooks["on_back"].call()
	)
	bottom.add_child(back)

	_btn_go = Button.new()
	_btn_go.name = "BtnStageGo"
	_btn_go.text = I18n.t("stage.go")
	_btn_go.custom_minimum_size = Vector2(140, 48)
	_btn_go.disabled = true
	UiArt.set_button_icon(_btn_go, "go")
	UiArt.style_button(_btn_go, "primary")
	_btn_go.pressed.connect(_on_go)
	bottom.add_child(_btn_go)

	return _root


func refresh(meta: Dictionary) -> void:
	## 按存档 meta 重画关卡卡：默认关必解锁，其余看 meta.unlocked_stages。
	_clear_selection()
	_cards.clear()
	_locked.clear()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var metas: Array = StageService.all_stage_meta(meta)
	for i in metas.size():
		var entry: Dictionary = metas[i]
		_list.add_child(_make_card(entry, metas, i))


func apply_safe_insets(insets: Dictionary) -> void:
	if _canvas == null:
		return
	_canvas.set_safe_insets(insets)


func clear_selection() -> void:
	_clear_selection()


func selected_stage_id() -> String:
	return _selected


func is_stage_locked(stage_id: String) -> bool:
	return bool(_locked.get(stage_id, true))


func _apply_safe_insets() -> void:
	apply_safe_insets(DisplayLayout.current_insets())


func _clear_selection() -> void:
	_selected = ""
	if _btn_go != null:
		_btn_go.disabled = true
	for id in _cards.keys():
		var card: PanelContainer = _cards[id]
		card.add_theme_stylebox_override("panel", _card_style(str(id), false))


func _make_card(entry: Dictionary, metas: Array, index: int) -> Control:
	var stage_id := str(entry.get("id", ""))
	var locked := not bool(entry.get("unlocked", false))
	_locked[stage_id] = locked
	var card := PanelContainer.new()
	card.name = "StageCard_%s" % stage_id
	card.add_theme_stylebox_override("panel", _card_style(stage_id, false, locked))
	card.custom_minimum_size = Vector2(0, 150)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	if not locked:
		card.gui_input.connect(
			func(ev: InputEvent) -> void:
				if (
					ev is InputEventMouseButton
					and ev.pressed
					and ev.button_index == MOUSE_BUTTON_LEFT
				):
					_select(stage_id)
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
	var emblem_unit := _emblem_unit_id(stage_id)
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

	var name_l := Label.new()
	name_l.name = "StageName_%s" % stage_id
	name_l.text = _stage_name(stage_id, str(entry.get("name", stage_id)))
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	name_l.add_theme_color_override(
		"font_color", Color(UiArt.COL_INK, 0.68) if locked else UiArt.COL_INK
	)
	text_col.add_child(name_l)

	var meta_l := Label.new()
	meta_l.name = "StageMeta_%s" % stage_id
	meta_l.text = _stage_summary(stage_id, int(entry.get("order", index + 1)))
	meta_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	meta_l.add_theme_color_override(
		"font_color", Color(UiArt.COL_INK, 0.68) if locked else Color(UiArt.COL_INK, 0.82)
	)
	text_col.add_child(meta_l)

	var lock_l := Label.new()
	lock_l.name = "StageLock_%s" % stage_id
	lock_l.visible = locked
	lock_l.text = _lock_hint(entry, metas, index)
	lock_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lock_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	lock_l.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	text_col.add_child(lock_l)

	_cards[stage_id] = card
	return card


func _select(stage_id: String) -> void:
	if bool(_locked.get(stage_id, true)):
		return
	_selected = stage_id
	_btn_go.disabled = false
	for id in _cards.keys():
		var card: PanelContainer = _cards[id]
		card.add_theme_stylebox_override("panel", _card_style(str(id), str(id) == stage_id))


func _on_go() -> void:
	if _selected == "" or bool(_locked.get(_selected, true)):
		return
	if _hooks.has("on_depart"):
		_hooks["on_depart"].call(_selected)


static func _card_style(_stage_id: String, selected: bool, locked: bool = false) -> StyleBox:
	if selected:
		return UiArt.flat_style("card_selected", 16, 14, 16, 14)
	if locked:
		## 锁定卡用不透明纸深一档，避免半透明透出背景木屋让锁定提示难读。
		return UiArt.soft_panel_style(
			Color(UiArt.COL_PAPER_MID, 0.97), UiThemeConfig.radius("lg"), 16
		)
	return UiArt.wood_frame_style(16, 1.0)


static func _stage_summary(stage_id: String, order: int) -> String:
	var stage := StageService.load_stage(stage_id)
	if stage.is_empty():
		return I18n.t("stage.summary_station", {"order": order})
	var rounds := 0
	var raw_rounds: Variant = stage.get("rounds", [])
	if typeof(raw_rounds) == TYPE_ARRAY:
		rounds = (raw_rounds as Array).size()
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


static func _stage_name(stage_id: String, raw: String) -> String:
	return I18n.content_text("stages", stage_id, "name", raw)


static func _lock_hint(entry: Dictionary, metas: Array, index: int) -> String:
	## 优先读关卡数据的 unlock_after（困难关等分支关）；否则沿用「上一关」。
	var after_id := str(entry.get("unlock_after", ""))
	var prev_name := ""
	if after_id != "":
		prev_name = _stage_name(after_id, str(StageService.load_stage(after_id).get("name", "")))
	if prev_name == "" and index > 0:
		var prev_entry: Dictionary = metas[index - 1]
		var prev_id := str(prev_entry.get("id", ""))
		prev_name = _stage_name(prev_id, str(prev_entry.get("name", "")))
	if prev_name == "":
		return I18n.t("stage.locked_prev")
	return I18n.t("stage.locked_named", {"name": prev_name})


static func _emblem_unit_id(stage_id: String) -> String:
	## 关卡首回合第一位敌将立绘做站点标识：数据驱动，不按关卡 id 写死。
	var stage := StageService.load_stage(stage_id)
	var raw_rounds: Variant = stage.get("rounds", [])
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
