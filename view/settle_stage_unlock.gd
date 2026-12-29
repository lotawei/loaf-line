class_name SettleStageUnlock
extends RefCounted

## 结算卡「已解锁新关卡」行（通关第一关后看得见下一关入口）：
## - 只读展示：run_save_bridge.save_breakpoint 在 finish_run 前读 pre_meta 算出本次新解锁关卡 id
##   （StageService.stages_unlocked_by 里 pre_meta 尚未解锁的）写进 run_demo._run_new_stage_unlocks；
##   这里把 id 映射成当前语言关卡名（I18n.content_text("stages", id, "name", raw)，与选关页 stage_name 同源）。
## - visible 三条件：phase == RUN_CLEAR、daily_date 为空（每日挑战不解锁关卡）、new_stage_ids 非空；
##   其余相位 / 重复通关（无新解锁）/ 失败 / 每日挑战 → 隐藏不占位。
## - 不改 sim 规则 / run 快照 / 存档字段 / RNG / 平衡；扁平纸胶囊无描边，压在 RunItemCosts 之后、SettleCoinReward 之前。

const BOX_NAME := "SettleStageUnlock"
const ICON_NAME := "SettleStageUnlockIcon"
const LABEL_NAME := "SettleStageUnlockLabel"
const ICON_SIZE := 22.0
const LABEL_FONT_SIZE := 19
const CHIP_RADIUS := 8
const PAD_X := 8.0
const PAD_Y := 4.0
const FILL_ALPHA := 0.22


static func build(settle_panel: VBoxContainer) -> Control:
	if settle_panel.get_node_or_null(BOX_NAME) != null:
		return settle_panel.get_node_or_null(BOX_NAME) as Control
	var box := PanelContainer.new()
	box.name = BOX_NAME
	box.visible = false
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", chip_style())
	var row := HBoxContainer.new()
	row.name = "SettleStageUnlockRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	box.add_child(row)
	var icon := TextureRect.new()
	icon.name = ICON_NAME
	icon.texture = UiIcons.texture("flag", UiArt.COL_LEAF_DK)
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.name = LABEL_NAME
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", LABEL_FONT_SIZE)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_color_override("font_color", UiArt.COL_LEAF_DK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	settle_panel.add_child(box)
	return box


static func chip_style() -> StyleBoxFlat:
	## 叶绿浅底纸胶囊：圆角 8、内边距 8×4、0 描边（视觉红线：卡片/标签不许描边）。
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_LEAF, FILL_ALPHA)
	sb.set_corner_radius_all(CHIP_RADIUS)
	sb.set_border_width_all(0)
	sb.content_margin_left = PAD_X
	sb.content_margin_right = PAD_X
	sb.content_margin_top = PAD_Y
	sb.content_margin_bottom = PAD_Y
	sb.anti_aliasing = true
	return sb


static func refresh(settle_panel: VBoxContainer, run, opts: Dictionary = {}) -> void:
	var box := settle_panel.get_node_or_null(BOX_NAME) as Control
	if box == null:
		return
	var info := compute(run, opts)
	var label := box.find_child(LABEL_NAME, true, false) as Label
	if label != null:
		label.text = str(info.get("text", ""))
	var ids: Array = info.get("ids", [])
	box.visible = bool(info.get("visible", false))
	box.set_meta("stage_ids", ids)
	box.set_meta("text", str(info.get("text", "")))


static func compute(run, opts: Dictionary = {}) -> Dictionary:
	## 返回 {visible, ids, text}；opts: daily_date(String) / new_stage_ids(Array)。
	var hidden := {"visible": false, "ids": [], "text": ""}
	if run == null:
		return hidden
	if str(opts.get("daily_date", "")) != "":
		return hidden
	var snap: Dictionary = run.snapshot()
	if int(snap.get("phase", -1)) != RunLoop.Phase.RUN_CLEAR:
		return hidden
	var ids := _clean_ids(opts.get("new_stage_ids", []))
	if ids.is_empty():
		return hidden
	return {"visible": true, "ids": ids, "text": _full_text(ids)}


static func _clean_ids(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw as Array:
		var id := str(entry)
		if id != "" and not out.has(id):
			out.append(id)
	return out


static func _full_text(ids: Array) -> String:
	var names: Array = []
	for raw_id in ids:
		names.append(_stage_name(str(raw_id)))
	var label := I18n.t("settle.stage_unlock")
	var zh := I18n.locale() == I18n.default_locale()
	var colon := "：" if zh else ": "
	return label + colon + (("、" if zh else ", ").join(names))


static func _stage_name(stage_id: String) -> String:
	var stage: Dictionary = StageService.load_stage(stage_id)
	var raw := str(stage.get("name", stage_id))
	return I18n.content_text("stages", stage_id, "name", raw)
