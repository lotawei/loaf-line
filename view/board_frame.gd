class_name BoardFrame
extends RefCounted

## 棋盘底盘：把 10 个格位读在一块「暖白磨砂桌面」上，不再直接压在 3D 房间照片上
## （窗户/台灯/沙发从半透明格子里透出来会和格子线打架）。
## 整块无描边，只用 #F2E4CB 底色 + 柔投影分层，与卡片体系一致。

const COL_PLATE := Color("F2E4CB")
const PLATE_ALPHA := 0.98
const RADIUS := 24
## 格位填充：两区用同一套「暖白 + 一档明度」，只留一档细微差别区分敌我。
## 之前 0.30 / 0.16 差了一倍，敌方三连格读成一块实心板、我方读成散点，
## 上 3 下 2 的排布就被看成「上下没对齐」——先把这个明度差压平。
const FILL_ENEMY := 0.26
const FILL_PLAYER := 0.20


static func plate() -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "BoardPlate"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", plate_style())
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return card


static func plate_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(COL_PLATE, PLATE_ALPHA)
	s.set_corner_radius_all(RADIUS)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.anti_aliasing = true
	s.shadow_color = Color(UiArt.COL_WOOD_DARK, 0.18)
	s.shadow_size = 20
	s.shadow_offset = Vector2(0, 8)
	return s


static func slot_fill_alpha(is_player: bool) -> float:
	return FILL_PLAYER if is_player else FILL_ENEMY
