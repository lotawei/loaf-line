class_name SynergyPopovers
extends RefCounted

## 羁绊顶条详情 / 全览 popover 生命周期与尺寸同步（从 view/synergy_bar.gd 原样迁出，
## 行为 / 节点名 / 尺寸 / 位置 / 可见性逐字不变）。
## 全 static：host 为 SynergyBar 实例，动态读写 host._analysis / host._detail_id / host._detail_mask /
## host._detail_card / host._all_open / host._all_card / host._all_flow / host._phase
## 并调 host._bar_rect / host._rebuild_all(entries)；
## 本文件不反向引用 SynergyBar（避免 class_name 双向引用）。

const DETAIL_WIDTH := SynergyBarParts.DETAIL_WIDTH
const ALL_CARD_WIDTH := SynergyBarParts.ALL_CARD_WIDTH
const DETAIL_TOP_GAP := 6.0


static func open_detail(host, habit_id: String) -> void:
	var by_habit: Dictionary = host._analysis.get("by_habit", {})
	if not by_habit.has(habit_id):
		return
	close_all(host)
	host._detail_id = habit_id
	var entry: Dictionary = by_habit[habit_id]
	host._rebuild_detail(entry)
	host._detail_mask.visible = true
	host._detail_card.visible = true
	host._detail_card.custom_minimum_size.x = DETAIL_WIDTH
	host._detail_card.size = Vector2(DETAIL_WIDTH, 0.0)
	_sync_detail_size(host)


static func close_detail(host) -> void:
	host._detail_id = ""
	if host._detail_card != null:
		host._detail_card.visible = false
	if host._detail_mask != null and not host._all_open:
		host._detail_mask.visible = false


static func open_all(host) -> void:
	## 「+N」展开全部：同一套 chip（已激活实心 / 差 1 淡底）平铺在顶条下方的卡里。
	var entries: Array = host._analysis.get("entries", [])
	if entries.is_empty():
		return
	close_detail(host)
	host._all_open = true
	host._rebuild_all(entries)
	host._detail_mask.visible = true
	host._all_card.visible = true
	_sync_all_size(host)


static func close_all(host) -> void:
	host._all_open = false
	if host._all_card != null:
		host._all_card.visible = false
	if host._detail_mask != null and host._detail_id == "":
		host._detail_mask.visible = false


static func is_all_open(host) -> bool:
	return host._all_open and host._all_card != null and host._all_card.visible


static func all_chip_ids(host) -> Array:
	var ids: Array = []
	if host._all_flow == null:
		return ids
	for child in host._all_flow.get_children():
		if child.has_meta("habit_id") and not child.is_queued_for_deletion():
			ids.append(str(child.get_meta("habit_id")))
	return ids


static func close_popovers(host) -> void:
	close_detail(host)
	close_all(host)


static func is_detail_open(host) -> bool:
	return host._detail_id != "" and host._detail_card != null and host._detail_card.visible


static func detail_entry(host) -> Dictionary:
	if host._detail_id == "":
		return {}
	return (host._analysis.get("by_habit", {}) as Dictionary).get(host._detail_id, {})


static func _on_detail_mask_input(host, event: InputEvent) -> void:
	var pressed := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	if not pressed:
		return
	host._detail_mask.accept_event()
	close_popovers(host)


static func _sync_detail_size(host) -> void:
	## 详情卡按内容自适应高度：autowrap 文案要等布局一帧才有正确最小高度，所以每帧校准。
	if host._detail_card == null or not host._detail_card.visible:
		return
	var min_size: Vector2 = host._detail_card.get_combined_minimum_size()
	var want := Vector2(maxf(DETAIL_WIDTH, min_size.x), min_size.y)
	if host._detail_card.size != want:
		host._detail_card.size = want
		var rect: Rect2 = host._bar_rect()
		host._detail_card.position = Vector2(
			(720.0 - want.x) * 0.5, rect.position.y + rect.size.y + DETAIL_TOP_GAP
		)


static func _sync_all_size(host) -> void:
	## 展开卡定宽 672，高度随 HFlow 换行自适应；每帧对齐到顶条下方。
	if host._all_card == null or not host._all_card.visible:
		return
	var want := Vector2(ALL_CARD_WIDTH, host._all_card.get_combined_minimum_size().y)
	if host._all_card.size != want:
		host._all_card.size = want
	var rect: Rect2 = host._bar_rect()
	host._all_card.position = Vector2(
		(720.0 - ALL_CARD_WIDTH) * 0.5, rect.position.y + rect.size.y + DETAIL_TOP_GAP
	)
