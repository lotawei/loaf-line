class_name TutorialTargets
extends RefCounted

## 新手引导的目标控件解析块：步骤 → 目标矩形 / 命名目标 / 货架首个可买卡 / 一键上阵 /
## 画布矩形 / 场上与已售判定。原样从 view/tutorial_overlay.gd 迁出（行为零变化）。
## 全 static，`host` 为 TutorialOverlay 实例：动态读 `_demo` / `_canvas` 并调
## `host._battle_stage_ctrl()`（不写具体类型、不反向引用 TutorialOverlay 以避免
## class_name 循环引用，同 view/codex_units_parts.gd / view/synergy_detail_card.gd）。


static func resolve_target_rect(host, step: Dictionary) -> Rect2:
	return canvas_rect(host, resolve_target_ctrl(host, step))


static func resolve_target_ctrl(host, step: Dictionary) -> Control:
	var named := str(step.get("target", ""))
	if named != "":
		return resolve_named_target(host, named)
	match str(step.get("id", "")):
		"buy":
			return first_offer_button(host)
		"deploy":
			return deploy_button(host)
		"battle":
			return host._battle_stage_ctrl()
		"explain":
			return host._demo._hud_bar as Control
		_:
			pass
	return null


static func resolve_named_target(host, target_name: String) -> Control:
	var ctrl: Control = null
	match target_name:
		"offer":
			ctrl = first_offer_button(host)
		"auto":
			ctrl = deploy_button(host)
		"fight", "go":
			ctrl = host._demo._btn_shop_cta as Control
		"event":
			ctrl = host._demo._event_card as Control
		"hud":
			ctrl = host._demo._hud_bar as Control
		_:
			pass
	return ctrl


static func first_offer_button(host) -> Control:
	var shop_row: HBoxContainer = host._demo._shop_row
	if shop_row == null:
		return null
	for child in shop_row.get_children():
		if not (child is Button) or child.is_queued_for_deletion():
			continue
		var btn := child as Button
		if not btn.disabled:
			return btn
	return null


static func deploy_button(host) -> Control:
	## 商店底部当前可见的「一键上阵」：空场时是主 CTA，有棋时是左侧次按钮。
	var sheet: ShopSheet = host._demo._shop_sheet
	if sheet != null:
		var btn: Button = sheet.deploy_button()
		if btn != null and btn.is_visible_in_tree():
			return btn as Control
	return null


static func canvas_rect(host, ctrl: Control) -> Rect2:
	if ctrl == null or not is_instance_valid(ctrl):
		return Rect2()
	var demo: Node = host._demo
	if demo == null:
		return Rect2()
	var canvas: Control = demo._canvas
	if canvas == null:
		return Rect2()
	if not ctrl.is_visible_in_tree():
		return Rect2()
	var to_canvas: Transform2D = canvas.get_global_transform().affine_inverse()
	var xf: Transform2D = to_canvas * ctrl.get_global_transform()
	return Rect2(xf.origin, ctrl.size * xf.get_scale())


static func has_field_unit(host) -> bool:
	for slot in Board.SLOT_COUNT:
		if host._demo._run.field_unit_id(slot) != "":
			return true
	return false


static func any_sold_offer(host) -> bool:
	for offer in host._demo._run.shop_offers():
		if typeof(offer) == TYPE_DICTIONARY and bool((offer as Dictionary).get("sold", false)):
			return true
	return false
