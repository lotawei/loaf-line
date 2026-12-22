class_name EmptySlotMark
extends Control

## 空格位的站位记号：程序化两笔「+」+ 一行 9~10px 的站位提示（前 / 后）。
##
## 设计约束（用户硬规则）：
## - 不用字体图标、不画描边框线：整屏分层只靠明度与透明度；
## - 平时安静：整体 alpha 0.30~0.40，是「这里是个坑位」的暗示，不是需要读的内容；
## - 可放置 / 选中时才提亮到 alpha 0.70 + accent 色，提示「可以下棋」。

const NODE_NAME := "EmptyMark"
## 默认值与 data/ui/theme.json 对齐；实际绘制走 station_font()/unit_font() 实时读配置。
const STATION_FONT := 13
const UNIT_FONT := 13
const ALPHA_IDLE_CROSS := 0.12
const ALPHA_IDLE_TEXT := 0.40
const ALPHA_ACTIVE := 0.70
const ARM_LEN := 14.0
const STROKE := 2.0

var _active := false


static func attach(sprite: Control) -> EmptySlotMark:
	var mark := EmptySlotMark.new()
	mark.name = NODE_NAME
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sprite.add_child(mark)
	return mark


static func of(panel: Control) -> EmptySlotMark:
	return panel.find_child(NODE_NAME, true, false) as EmptySlotMark


static func station_font() -> int:
	return UiThemeConfig.font_size("caption")


static func unit_font() -> int:
	return UiThemeConfig.font_size("caption")


static func station_text(slot: int) -> String:
	## 前 2 后 3：0/1 是前排，2/3/4 是后排（Board.Slot 顺序）。
	return I18n.t("enum.row.front") if slot < Board.FRONT_COUNT else I18n.t("enum.row.back")


static func label_color(active: bool) -> Color:
	var base := UiArt.COL_ACCENT if active else UiArt.COL_INK
	return Color(base, ALPHA_ACTIVE if active else ALPHA_IDLE_TEXT)


static func cross_color(active: bool) -> Color:
	var base := UiArt.COL_ACCENT if active else UiArt.COL_INK
	return Color(base, ALPHA_ACTIVE if active else ALPHA_IDLE_CROSS)


static func paint_empty(panel: PanelContainer) -> void:
	## 空格整卡：清精灵与瞬时层，只留极淡的站位记号。
	var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
	sprite.texture = null
	panel.modulate = Color(1, 1, 1, 1)
	BattleFx.hide_card_overlays(panel)
	sync(panel, false, false)


static func sync(panel: Control, occupied: bool, active: bool) -> void:
	## 占用时记号必须收起，空格时按「是否可下棋」给两档明度。
	var mark := of(panel)
	if UnitCard.is_arena(panel):
		## 竞技场棋盘：站位由底图草垫表达 —— 不画「+」、不写「前/后」；空格连名字位一起收起。
		if mark != null:
			mark.visible = false
		var arena_name: Label = panel.get_node_or_null("VBoxContainer/Name")
		if arena_name != null and not occupied:
			arena_name.visible = false
		var arena_star: Label = panel.get_node_or_null("VBoxContainer/Star")
		if arena_star != null and not occupied:
			arena_star.visible = false
		return
	if mark != null:
		mark.visible = not occupied
		mark.set_active(active)
	var name_l: Label = panel.get_node_or_null("VBoxContainer/Name")
	if name_l == null:
		return
	## 占用卡的名字回到 11px（空格提示是 10px，别把字号漏给棋子名）
	name_l.add_theme_font_size_override("font_size", unit_font() if occupied else station_font())
	if occupied:
		return
	name_l.text = station_text(int(panel.get_meta("board_slot", 0)))
	name_l.add_theme_color_override("font_color", label_color(active))
	name_l.visible = true


func set_active(value: bool) -> void:
	if _active == value:
		return
	_active = value
	queue_redraw()


func is_active() -> bool:
	return _active


func _draw() -> void:
	## 可放置时才画极淡十字；平时只靠木垫与站位字，不要灰色大加号。
	if not _active:
		return
	var col := cross_color(true)
	var center := size * 0.5
	draw_line(center - Vector2(ARM_LEN, 0.0), center + Vector2(ARM_LEN, 0.0), col, STROKE, false)
	draw_line(center - Vector2(0.0, ARM_LEN), center + Vector2(0.0, ARM_LEN), col, STROKE, false)
