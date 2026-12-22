class_name RunBattleAwards
extends RefCounted

## 结算弹窗「本场之最」：把 BattleAwards 选出的最多 3 条事实型称号画成紧凑小条。
## 只读 RunLoop.last_battle_report，不改规则；扁平矢量（圆角/无描边/主题色），不抢主 CTA。
## 无称号数据时整块隐藏（不显示空标题、不强行凑）。

const BOX_NAME := "BattleAwards"
const ROWS_NAME := "BattleAwardsRows"


static func build(settle_panel: VBoxContainer) -> Control:
	if settle_panel.get_node_or_null(BOX_NAME) != null:
		return settle_panel.get_node_or_null(BOX_NAME) as Control
	var box := VBoxContainer.new()
	box.name = BOX_NAME
	box.visible = false
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	var title := Label.new()
	title.name = "BattleAwardsTitle"
	title.text = I18n.t("settle.awards_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	title.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	box.add_child(title)
	var rows := VBoxContainer.new()
	rows.name = ROWS_NAME
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	box.add_child(rows)
	settle_panel.add_child(box)
	return box


static func refresh(settle_panel: VBoxContainer, report: Dictionary) -> void:
	var box := settle_panel.get_node_or_null(BOX_NAME) as Control
	if box == null:
		return
	var rows := box.get_node_or_null(ROWS_NAME) as VBoxContainer
	if rows == null:
		return
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	var awards: Array = BattleAwards.select(report) if not report.is_empty() else []
	box.visible = not awards.is_empty()
	if awards.is_empty():
		return
	for award in awards:
		rows.add_child(_row(award as Dictionary))


static func _title_color(award_id: String) -> Color:
	match award_id:
		"top_damage":
			return UiArt.COL_ACCENT_DK
		"iron_wall":
			return UiArt.COL_TEAL_DK
		"healer":
			return UiArt.COL_LEAF_DK
	return UiArt.COL_WOOD_DK


static func _row(award: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.name = "AwardRow"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiArt.flat_style("chip_paper", 10, 3, 10, 4))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("xs") + 2)
	panel.add_child(row)
	var tex := UnitSprites.load_idle_texture(str(award.get("unit_id", "")))
	var sprite := TextureRect.new()
	sprite.name = "AwardAvatar"
	sprite.custom_minimum_size = Vector2(34, 34)
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = UnitArtFlat.filter_for(tex)
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex != null:
		sprite.texture = tex
	row.add_child(sprite)
	var title := Label.new()
	title.name = "AwardTitle"
	title.text = str(award.get("title", ""))
	title.custom_minimum_size = Vector2(68, 0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	title.add_theme_color_override("font_color", _title_color(str(award.get("id", ""))))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(title)
	var name_label := Label.new()
	name_label.name = "AwardName"
	var unit_id := str(award.get("unit_id", ""))
	var unit_name := str(award.get("name", ""))
	if unit_id != "":
		unit_name = I18n.content_text("units", unit_id, "name", unit_name)
	name_label.text = "%s ★%d" % [unit_name, int(award.get("star", 1))]
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	name_label.add_theme_color_override("font_color", UiArt.COL_INK)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_label)
	var line := Label.new()
	line.name = "AwardLine"
	line.text = "— %s" % str(award.get("line", ""))
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	line.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	return panel
