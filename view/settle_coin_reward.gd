class_name SettleCoinReward
extends RefCounted

## 结算卡「本局金币 +N · 余额 M」行（局外金币反馈闭环）：
## - 只读：reward = StallCoins.run_reward(cleared, wins)（cleared = RUN_CLEAR，wins 取 run 快照真实胜场），
##   balance = meta.coins（未入账时 + reward 预览，已入账（recorded）直接用 meta.coins，两次刷新稳定不双计）；
## - 只在主线/困难关整趟结束（RUN_CLEAR / RUN_OVER）且 reward > 0、且本趟会真落金币（leader_id 非空，
##   同 RunSaveBridge.save_breakpoint 门控）时显示；每日挑战（daily_date 非空）、0 金、中途相位 → 隐藏不占位；
## - 不改 run 快照 / 存档字段 / RNG / 平衡；扁平纸胶囊无描边，压在 RunItemCosts 之后、主按钮之前。

const BOX_NAME := "SettleCoinReward"
const ICON_NAME := "SettleCoinIcon"
const LABEL_NAME := "SettleCoinLabel"
const AMOUNT_NAME := "SettleCoinAmount"


static func build(settle_panel: VBoxContainer) -> Control:
	if settle_panel.get_node_or_null(BOX_NAME) != null:
		return settle_panel.get_node_or_null(BOX_NAME) as Control
	var box := PanelContainer.new()
	box.name = BOX_NAME
	box.visible = false
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", UiArt.flat_style("chip_paper", 16, 6, 16, 6))
	var row := HBoxContainer.new()
	row.name = "SettleCoinRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	box.add_child(row)
	var icon := TextureRect.new()
	icon.name = ICON_NAME
	icon.texture = UiIcons.texture("coin", UiArt.COL_ACCENT)
	icon.custom_minimum_size = Vector2(26, 26)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.name = LABEL_NAME
	label.text = I18n.t("settle.coin_label")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	var amount := Label.new()
	amount.name = AMOUNT_NAME
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	amount.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	amount.add_theme_font_override("font", HomeTabBar.bold_font())
	amount.add_theme_color_override("font_color", UiArt.COL_ACCENT_DK)
	amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(amount)
	settle_panel.add_child(box)
	return box


static func refresh(settle_panel: VBoxContainer, run, opts: Dictionary = {}) -> void:
	var box := settle_panel.get_node_or_null(BOX_NAME) as Control
	if box == null:
		return
	var info := compute(run, opts)
	var label := box.find_child(LABEL_NAME, true, false) as Label
	if label != null:
		label.text = I18n.t("settle.coin_label")
	var reward := int(info.get("reward", 0))
	var balance := int(info.get("balance", 0))
	var amount := box.find_child(AMOUNT_NAME, true, false) as Label
	if bool(info.get("visible", false)) and amount != null:
		amount.text = I18n.t("settle.coin_amount", {"reward": reward, "balance": balance})
	box.visible = bool(info.get("visible", false))
	box.set_meta("reward", reward)
	box.set_meta("balance", balance)


static func compute(run, opts: Dictionary = {}) -> Dictionary:
	## 返回 {visible, reward, balance}；opts: daily_date(String) / recorded(bool) / meta(Dictionary)。
	var hidden := {"visible": false, "reward": 0, "balance": 0}
	if not _credit_expected(run, opts):
		return hidden
	var snap: Dictionary = run.snapshot()
	var phase := int(snap.get("phase", -1))
	var reward := StallCoins.run_reward(phase == RunLoop.Phase.RUN_CLEAR, int(snap.get("wins", 0)))
	if reward <= 0:
		return hidden
	var coins := int(_meta_of(opts).get("coins", 0))
	var balance := coins if bool(opts.get("recorded", false)) else coins + reward
	return {"visible": true, "reward": reward, "balance": maxi(balance, 0)}


static func _credit_expected(run, opts: Dictionary) -> bool:
	if run == null:
		return false
	if str(opts.get("daily_date", "")) != "":
		return false
	var snap: Dictionary = run.snapshot()
	var phase := int(snap.get("phase", -1))
	if phase != RunLoop.Phase.RUN_CLEAR and phase != RunLoop.Phase.RUN_OVER:
		return false
	return str(snap.get("leader_id", "")) != ""


static func _meta_of(opts: Dictionary) -> Dictionary:
	var raw: Variant = opts.get("meta", null)
	if typeof(raw) == TYPE_DICTIONARY:
		return raw as Dictionary
	return GameSave.new().load_meta()
