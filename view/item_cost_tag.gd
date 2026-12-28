class_name ItemCostTag
extends RefCounted

## 饰品「代价」的统一警示层（扁平、无描边）：玫瑰色文字 + 浅玫瑰圆角小标签底。
## 货架/备战席饰品卡（CostLine）、技能说明面板（CostLine）、获得/装备提示条（ItemEquipCost）三处共用，
## 与收益行（墨色正文、无底）一眼区分。文案仍走 I18n.content_text("items", id, "cost")，不改规则/数值。

const WARNING_ALPHA := 0.14
const CHIP_RADIUS := 8
const PAD_X := 6.0
const PAD_Y := 1.0


static func warning_style() -> StyleBoxFlat:
	## 警示小标签：浅玫瑰底 + 圆角 8 + 0 描边（视觉红线：卡片/标签不许描边）。
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_PINK, WARNING_ALPHA)
	sb.set_corner_radius_all(CHIP_RADIUS)
	sb.set_border_width_all(0)
	sb.content_margin_left = PAD_X
	sb.content_margin_right = PAD_X
	sb.content_margin_top = PAD_Y
	sb.content_margin_bottom = PAD_Y
	sb.anti_aliasing = true
	return sb


static func apply(label: Label) -> void:
	## 给已有代价 Label 套上警示层：改名/改文案都不需要，节点名与 text 保持原契约。
	if label == null:
		return
	label.add_theme_color_override("font_color", UiArt.COL_PINK)
	label.add_theme_stylebox_override("normal", warning_style())
	label.set_meta("cost_warning_layer", true)


static func is_warning_layer(label: Label) -> bool:
	if label == null:
		return false
	if not label.has_meta("cost_warning_layer"):
		return false
	var sb := label.get_theme_stylebox("normal")
	return sb is StyleBoxFlat and (sb as StyleBoxFlat).border_width_left == 0
