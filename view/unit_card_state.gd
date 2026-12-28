class_name UnitCardState
extends RefCounted

## 棋子卡的占用 / 空位 / 选中状态块（从 view/unit_card.gd 迁出，原样搬迁、行为逐字不变）：
## 无描边；状态靠底毡换挡（暗毡 / 亮毡 / 肚皮底）+ 厚度边换色。
## 不做缩放（像素风保持 1:1 整像素，选中靠色块与投影说话）。
## UnitCard 保留同名薄委托；本文件不反向引用 UnitCard（避免 class_name 双向引用）。


static func set_state(
	panel: PanelContainer, occupied: bool, selected := false, placeable := false
) -> void:
	if UnitCardArena.is_arena(panel):
		## 竞技场：格位不换底色/不描边，只切脚下椭圆圈（选中/可放置）
		panel.add_theme_stylebox_override("panel", UnitCardArena.empty_panel_style())
		panel.pivot_offset = Vector2.ZERO
		panel.scale = Vector2.ONE
		var ring_state := ""
		if selected:
			ring_state = "selected"
		elif placeable:
			ring_state = "placeable"
		UnitCardArena.set_arena_ring(panel, ring_state)
		EmptySlotMark.sync(panel, occupied, selected or placeable)
		return
	var style: StyleBox
	if selected:
		style = UiArt.wood_pad_state_style("selected")
	elif occupied:
		style = UiArt.wood_pad_state_style("occupied")
	else:
		style = UiArt.wood_pad_state_style("empty")
	panel.add_theme_stylebox_override("panel", style)
	panel.pivot_offset = Vector2.ZERO
	panel.scale = Vector2.ONE
	## 空格记号只在「选中 / 手上正拿着一只棋」时提亮
	EmptySlotMark.sync(panel, occupied, selected or placeable)


static func _slot_style(_alpha: float, elevated: bool) -> StyleBox:
	return UiArt.wood_pad_state_style("occupied" if elevated else "empty")
