class_name BoardFrame
extends RefCounted

## 棋盘底盘：v3 木框纸面。去掉房间底图后不再靠半透明磨砂压照片。

const COL_PLATE := Color("F2E4CB")
const PLATE_ALPHA := 1.0
const RADIUS := 10
const FILL_ENEMY := 0.22
const FILL_PLAYER := 0.18


static func arena_host() -> PanelContainer:
	## 竞技场棋盘宿主：只占位不画底（底图在 ArenaBoard 里），排版与旧 plate 同形。
	var host := PanelContainer.new()
	host.name = "BoardPlate"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return host


static func plate() -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "BoardPlate"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", plate_style())
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return card


static func plate_style() -> StyleBox:
	## 无描边厚木底板：亮纸面 + 左上高光 + 右下木色厚度边 + 硬投影。
	return UiArt.wood_frame_style(14, PLATE_ALPHA)


static func slot_fill_alpha(is_player: bool) -> float:
	return FILL_PLAYER if is_player else FILL_ENEMY
