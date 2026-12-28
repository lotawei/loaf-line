class_name DailyShareCard
extends RefCounted

## 每日挑战结算页的「今日成绩卡 + 复制战绩」区（本地、无需服务端）：
## - 只在每日挑战整趟结束（RUN_CLEAR / RUN_OVER）显示；主线与中途 SETTLE 不显示、不占位；
## - 日期 / 今日最佳 / 连签来自真实 meta.daily_best（调用方传入），今日无记录给引导文案不编造；
## - 预览文本就是复制到剪贴板的分享文案（DailyShare.share_text/for_date 同源）；
## - 复制按钮 → DisplayServer.clipboard_set（可经 callbacks.clipboard_set 注入）+
##   callbacks.on_toast（宿主统一短条 toast "战绩已复制"）；
## - 只读展示：不改 run 快照 / 存档 / 随机；不挡结算主按钮；扁平 chip 无描边、无滚动条。

const BOX_NAME := "DailyShareCard"
const TITLE_NAME := "DailyShareTitle"
const PREVIEW_NAME := "DailySharePreview"
const COPY_BTN_NAME := "BtnDailyShareCopy"

static var _leaders_cache: LeaderCatalog


static func build(settle_panel: VBoxContainer, callbacks: Dictionary = {}) -> Control:
	if settle_panel.get_node_or_null(BOX_NAME) != null:
		return settle_panel.get_node_or_null(BOX_NAME) as Control
	var box := PanelContainer.new()
	box.name = BOX_NAME
	box.visible = false
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", UiArt.flat_style("chip_paper", 12, 6, 12, 6))
	var col := VBoxContainer.new()
	col.name = "DailyShareCol"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	box.add_child(col)
	var title := Label.new()
	title.name = TITLE_NAME
	title.text = I18n.t("daily.share.card_title")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	title.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	col.add_child(title)
	var row := HBoxContainer.new()
	row.name = "DailyShareRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	col.add_child(row)
	var preview := Label.new()
	preview.name = PREVIEW_NAME
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	preview.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(preview)
	var btn := Button.new()
	btn.name = COPY_BTN_NAME
	btn.text = I18n.t("daily.share.copy")
	btn.custom_minimum_size = Vector2(0, 44)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiArt.set_button_icon(btn, "log")
	UiArt.style_button(btn, "paper")
	btn.pressed.connect(_on_copy_pressed.bind(box, callbacks.duplicate()))
	row.add_child(btn)
	settle_panel.add_child(box)
	return box


static func refresh(
	settle_panel: VBoxContainer,
	daily_date: String,
	best_map: Variant,
	phase: int,
	callbacks: Dictionary = {}
) -> void:
	var box := settle_panel.get_node_or_null(BOX_NAME) as Control
	if box == null:
		return
	if not callbacks.is_empty():
		box.set_meta("callbacks", callbacks.duplicate())
	var run_end := phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER
	var visible := run_end and DailyChallenge.is_date_key(daily_date)
	_retitle(box)
	box.visible = visible
	if not visible:
		box.set_meta("share_text", "")
		return
	var text := share_text_for(daily_date, best_map)
	var preview := box.find_child(PREVIEW_NAME, true, false) as Label
	if preview != null:
		preview.text = text
	box.set_meta("share_text", text)
	box.set_meta("daily_date", daily_date)


static func _retitle(box: Control) -> void:
	var title := box.find_child(TITLE_NAME, true, false) as Label
	if title != null:
		title.text = I18n.t("daily.share.card_title")
	var btn := box.find_child(COPY_BTN_NAME, true, false) as Button
	if btn != null:
		btn.text = I18n.t("daily.share.copy")


## 当日分享文案：读整张 meta.daily_best 归一化 → 当日最佳 + 连签 + 本地化领队显示名。
static func share_text_for(daily_date: String, best_map: Variant) -> String:
	var normalized := DailyChallenge.normalize_best_map(best_map)
	var leader_id := ""
	if normalized.has(daily_date):
		leader_id = str((normalized[daily_date] as Dictionary).get("leader", ""))
	return DailyShare.share_for_date(daily_date, normalized, "", leader_name_for(leader_id))


static func leader_name_for(leader_id: String) -> String:
	if leader_id == "":
		return ""
	var def: Dictionary = default_leaders().get_leader(leader_id)
	if def.is_empty():
		return leader_id
	return I18n.content_text("leaders", leader_id, "name", str(def.get("name", leader_id)))


static func default_leaders() -> LeaderCatalog:
	if _leaders_cache == null:
		_leaders_cache = LeaderCatalog.new()
		_leaders_cache.load_all()
	return _leaders_cache


## 直调复制：读 box 上 refresh 写下的分享文案；无文本返回 false（不写剪贴板、不发 toast）。
static func copy_share(settle_panel: VBoxContainer, callbacks: Dictionary = {}) -> bool:
	var box := settle_panel.get_node_or_null(BOX_NAME) as Control
	if box == null:
		return false
	return _copy_from_box(box, callbacks)


static func _on_copy_pressed(box: Node, callbacks: Dictionary) -> void:
	var box_ctrl := box as Control
	if box_ctrl != null and not box_ctrl.visible:
		return
	_copy_from_box(box, callbacks)


static func _copy_from_box(box: Node, callbacks: Dictionary) -> bool:
	if not box.has_meta("share_text"):
		return false
	var text := str(box.get_meta("share_text"))
	if text == "":
		return false
	var cb := _effective_callbacks(box, callbacks)
	_clipboard_set(text, cb)
	_toast(cb, I18n.t("daily.share.copied"))
	return true


static func _effective_callbacks(box: Node, callbacks: Dictionary) -> Dictionary:
	if not callbacks.is_empty():
		return callbacks
	if not box.has_meta("callbacks"):
		return {}
	var raw: Variant = box.get_meta("callbacks")
	return raw as Dictionary if typeof(raw) == TYPE_DICTIONARY else {}


static func _clipboard_set(text: String, callbacks: Dictionary) -> void:
	var setter: Variant = callbacks.get("clipboard_set", null)
	if setter is Callable and (setter as Callable).is_valid():
		(setter as Callable).call(text)
		return
	DisplayServer.clipboard_set(text)


static func _toast(callbacks: Dictionary, line: String) -> void:
	var on_toast: Variant = callbacks.get("on_toast", null)
	if on_toast is Callable and (on_toast as Callable).is_valid():
		(on_toast as Callable).call(line)
