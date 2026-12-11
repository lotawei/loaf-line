class_name BoardFrame
extends RefCounted

## 棋盘底盘：v3 木框纸面。去掉房间底图后不再靠半透明磨砂压照片。

const COL_PLATE := Color("F2E4CB")
const PLATE_ALPHA := 1.0
const RADIUS := 10
const FILL_ENEMY := 0.22
const FILL_PLAYER := 0.18


static func plate() -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "BoardPlate"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", plate_style())
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return card


static func plate_style() -> StyleBoxFlat:
	var s := UiArt.wood_frame_style(14, PLATE_ALPHA)
	s.bg_color = Color(COL_PLATE, PLATE_ALPHA)
	s.set_corner_radius_all(RADIUS)
	return s


static func slot_fill_alpha(is_player: bool) -> float:
	return FILL_PLAYER if is_player else FILL_ENEMY
