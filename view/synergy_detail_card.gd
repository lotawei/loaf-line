class_name SynergyDetailCard
extends RefCounted

## 羁绊详情卡构建块（从 view/synergy_bar.gd 原样迁出，行为 / 文案 / 样式 / 节点名逐字不变）。
## 全 static：host 为 SynergyBar 实例，动态读 host._detail_body 并调 host._wrap_label / host._style_near_tag /
## host.close_detail；本文件不反向引用 SynergyBar（避免 class_name 双向引用）。


static func rebuild_detail(host, entry: Dictionary) -> void:
	var body: VBoxContainer = host._detail_body
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var habit_id := str(entry.get("id", ""))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	body.add_child(head)
	head.add_child(HabitBadge.make_dot(habit_id, 26.0, false))
	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 0)
	head.add_child(title_col)
	var title := Label.new()
	title.name = "DetailTitle"
	title.text = str(entry.get("name", habit_id))
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title_col.add_child(title)
	var blurb := str(entry.get("blurb", ""))
	if blurb != "":
		var blurb_l: Label = host._wrap_label(blurb, "caption", Color(UiArt.COL_INK, 0.62))
		blurb_l.name = "DetailBlurb"
		title_col.add_child(blurb_l)
	## 战斗双方羁绊条（BattleSynergyStrip）的 entry 带 side_tag（synergy.side_* key）时，
	## 标题旁多一枚「敌方 / 我方」小胶囊；既有 SynergyBar 的 entry 不带 → 节点 / 行为零变化。
	var side_tag_key := str(entry.get("side_tag", ""))
	if side_tag_key != "":
		head.add_child(make_side_tag(side_tag_key))
	var close_btn := Button.new()
	close_btn.name = "DetailClose"
	close_btn.text = I18n.t("synergy.close")
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(64, 32)
	UiArt.style_button(close_btn, "ghost")
	close_btn.pressed.connect(host.close_detail)
	head.add_child(close_btn)
	body.add_child(make_status_box(host, entry))
	for t in entry.get("tiers", []):
		if typeof(t) == TYPE_DICTIONARY:
			body.add_child(make_tier_row(host, t as Dictionary))
	var units: Array = entry.get("units", [])
	var names: PackedStringArray = PackedStringArray()
	for u in units:
		names.append(str(u))
	var units_l: Label = host._wrap_label(
		I18n.t("synergy.units_line", {"names": I18n.t("synergy.list_sep").join(names)}),
		"caption",
		Color(UiArt.COL_INK, 0.74)
	)
	units_l.name = "DetailUnits"
	body.add_child(units_l)


static func make_side_tag(key: String) -> Label:
	var tag := Label.new()
	tag.name = "DetailSideTag"
	tag.text = I18n.t(key)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
	tag.add_theme_color_override("font_color", UiArt.COL_INK)
	tag.add_theme_stylebox_override("normal", side_tag_style())
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tag


static func side_tag_style() -> StyleBoxFlat:
	## 侧标小胶囊：纸中调底、无描边（和详情卡其余胶囊同一读法）。
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_PAPER_MID, 0.90)
	sb.set_corner_radius_all(UiThemeConfig.radius("md"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 3.0
	return sb


static func make_status_box(host, entry: Dictionary) -> PanelContainer:
	## 「当前队伍 x/2」横条与顶条同心：已激活 = 实心深木底亮字 + 亮黄勾，
	## 差 1 = 淡底 + 橙「差1」小胶囊，弹窗和顶条一套读法。
	var state := str(entry.get("state", ""))
	var active := state == SynergyModel.STATE_ACTIVE
	var near := state == SynergyModel.STATE_NEAR
	var box := PanelContainer.new()
	box.name = "DetailStatusBox"
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = UiArt.COL_WOOD_DK
	elif near:
		sb.bg_color = Color(UiArt.COL_PAPER_MID, 0.62)
	else:
		sb.bg_color = Color(UiArt.COL_PAPER_MID, 0.45)
	sb.set_corner_radius_all(UiThemeConfig.radius("md"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 6.0
	box.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.name = "StatusRow"
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	if active:
		var check := Label.new()
		check.name = "DetailStatusCheck"
		check.text = "✓"
		check.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		check.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		check.add_theme_color_override("font_color", UiArt.COL_YELLOW)
		check.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(check)
	var status := Label.new()
	status.name = "DetailStatus"
	status.text = progress_line(entry)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	if active:
		status.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	elif near:
		status.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	else:
		status.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.78))
	row.add_child(status)
	if near:
		var tag := Label.new()
		tag.name = "DetailNearTag"
		tag.text = I18n.t("synergy.near_tag")
		host._style_near_tag(tag)
		row.add_child(tag)
	return box


static func make_tier_row(host, td: Dictionary) -> PanelContainer:
	var active := bool(td.get("active", false))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override(
		"panel", UiArt.flat_style("chip_paper" if active else "chip_muted", 10, 6, 10, 6)
	)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(col)
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 6)
	head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head_row)
	var tier_title := Label.new()
	tier_title.text = I18n.t(
		"synergy.tier_title", {"count": int(td.get("count", 0)), "name": str(td.get("name", ""))}
	)
	tier_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	tier_title.add_theme_color_override(
		"font_color", UiArt.COL_INK if active else Color(UiArt.COL_INK, 0.45)
	)
	tier_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(tier_title)
	var state_tag := Label.new()
	state_tag.text = (I18n.t("synergy.tier_active") if active else I18n.t("synergy.tier_inactive"))
	state_tag.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
	state_tag.add_theme_color_override(
		"font_color", UiArt.COL_LEAF_DK if active else Color(UiArt.COL_INK, 0.45)
	)
	state_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(state_tag)
	var desc_l: Label = host._wrap_label(
		str(td.get("desc", "")), "body", UiArt.COL_INK if active else Color(UiArt.COL_INK, 0.45)
	)
	desc_l.name = "TierDesc_%d" % int(td.get("count", 0))
	col.add_child(desc_l)
	return box


static func progress_line(entry: Dictionary) -> String:
	var count := int(entry.get("count", 0))
	var first_need := int(entry.get("first_need", 2))
	var active_tier := int(entry.get("active_tier", 0))
	var next_tier := int(entry.get("next_tier", 0))
	var state := str(entry.get("state", ""))
	if state == SynergyModel.STATE_ACTIVE:
		if next_tier > 0:
			return (
				I18n
				. t(
					"synergy.progress_active_next",
					{
						"count": count,
						"active": active_tier,
						"next": next_tier,
						"gap": next_tier - count,
					}
				)
			)
		return I18n.t("synergy.progress_active_max", {"count": count, "active": active_tier})
	if state == SynergyModel.STATE_NEAR:
		return I18n.t(
			"synergy.progress_near", {"count": count, "need": first_need, "tier": first_need}
		)
	return I18n.t("synergy.progress_plain", {"count": count, "need": first_need})
