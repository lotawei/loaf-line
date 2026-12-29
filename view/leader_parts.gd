class_name LeaderParts
extends RefCounted

## 带队人选择页 v2（队列 `ux-leader-v2`；设计 docs/design/ui-redesign/ux-refresh.md §2）
## 薄委托与常量别名（队列 `leader-parts-split` 拆分）：
## 常量真值 + 样式 helper + 页面外壳（build_chrome / build_header / build_card_list / build_continue /
## build_bottom_bar）→ view/leader_chrome.gd；卡片块（make_card / build_sprite_column / build_habit_row /
## leader_affinity_habit / habit_display_name / build_info_column / build_passive_box / build_stage_box /
## make_stage_step / build_selected_badge / plate_style / card_style / set_card_selected）→
## view/leader_cards.gd（单向复用 chrome）。
## 本文件保留同名 static 薄委托与常量别名（真值在 chrome）；全 static、不反向引用宿主类。

const CHROME := preload("res://view/leader_chrome.gd")
const CARDS := preload("res://view/leader_cards.gd")

const LEADER_ORDER := CHROME.LEADER_ORDER

const HEADER_POS := CHROME.HEADER_POS
const HEADER_SIZE := CHROME.HEADER_SIZE
const COUNT_PILL_POS := CHROME.COUNT_PILL_POS
const COUNT_PILL_SIZE := CHROME.COUNT_PILL_SIZE
const CARD_X := CHROME.CARD_X
const CARD_TOP := CHROME.CARD_TOP
const CARD_W := CHROME.CARD_W
const CARD_H := CHROME.CARD_H
const CARD_GAP := CHROME.CARD_GAP
const CARD_RADIUS := CHROME.CARD_RADIUS
const PLATE_POS := CHROME.PLATE_POS
const PLATE_SIZE := CHROME.PLATE_SIZE
const SPRITE_POS := CHROME.SPRITE_POS
const SPRITE_SIZE := CHROME.SPRITE_SIZE
const STARTER_POS := CHROME.STARTER_POS
const STARTER_SIZE := CHROME.STARTER_SIZE
const HABIT_POS := CHROME.HABIT_POS
const HABIT_SIZE := CHROME.HABIT_SIZE
const NAME_POS := CHROME.NAME_POS
const BLURB_POS := CHROME.BLURB_POS
const PASSIVE_BOX_POS := CHROME.PASSIVE_BOX_POS
const PASSIVE_BOX_SIZE := CHROME.PASSIVE_BOX_SIZE
const STAGES_BOX_POS := CHROME.STAGES_BOX_POS
const STAGES_BOX_SIZE := CHROME.STAGES_BOX_SIZE
const STAGES_INNER_POS := CHROME.STAGES_INNER_POS
const STAGES_INNER_SIZE := CHROME.STAGES_INNER_SIZE
const SELECTED_BADGE_Y := CHROME.SELECTED_BADGE_Y
const SELECTED_BADGE_H := CHROME.SELECTED_BADGE_H
const CONTINUE_POS := CHROME.CONTINUE_POS
const CONTINUE_SIZE := CHROME.CONTINUE_SIZE
const BOTTOM_BAR_POS := CHROME.BOTTOM_BAR_POS
const BOTTOM_BAR_SIZE := CHROME.BOTTOM_BAR_SIZE
const BACK_POS := CHROME.BACK_POS
const BACK_SIZE := CHROME.BACK_SIZE
const GO_POS := CHROME.GO_POS
const GO_SIZE := CHROME.GO_SIZE
const COL_SELECTED := CHROME.COL_SELECTED
const COL_DISABLED := CHROME.COL_DISABLED
const COL_DISABLED_TEXT := CHROME.COL_DISABLED_TEXT
const COL_WARM_SHADOW := CHROME.COL_WARM_SHADOW


static func flat(
	fill: Color,
	radius: int,
	shadow_color: Color = Color(0, 0, 0, 0),
	shadow_size: int = 0,
	shadow_offset: Vector2 = Vector2.ZERO
) -> StyleBoxFlat:
	return CHROME.flat(fill, radius, shadow_color, shadow_size, shadow_offset)


static func transparent_style(radius: int) -> StyleBoxFlat:
	return CHROME.transparent_style(radius)


static func pill_label_style(
	fill: Color, radius: int, pad_left: float, pad_right: float
) -> StyleBoxFlat:
	return CHROME.pill_label_style(fill, radius, pad_left, pad_right)


static func place(parent: Control, node: Control, pos: Vector2, node_size: Vector2) -> void:
	CHROME.place(parent, node, pos, node_size)


static func text_width(text: String, font_size: int) -> float:
	return CHROME.text_width(text, font_size)


static func build_chrome(host, parent: Control) -> Control:
	return CHROME.build_chrome(host, parent)


static func build_header(content: Control, count: int) -> void:
	CHROME.build_header(content, count)


static func build_card_list(host, content: Control, ordered: Array) -> void:
	CHROME.build_card_list(host, content, ordered)


static func build_continue(host, content: Control) -> void:
	CHROME.build_continue(host, content)


static func build_bottom_bar(host, content: Control) -> void:
	CHROME.build_bottom_bar(host, content)


static func make_card(host, leader_id: String, def: Dictionary) -> Control:
	return CARDS.make_card(host, leader_id, def)


static func build_sprite_column(body: Control, leader_id: String, def: Dictionary) -> void:
	CARDS.build_sprite_column(body, leader_id, def)


static func build_habit_row(body: Control, leader_id: String, def: Dictionary) -> void:
	CARDS.build_habit_row(body, leader_id, def)


static func leader_affinity_habit(def: Dictionary) -> String:
	return CARDS.leader_affinity_habit(def)


static func habit_display_name(habit_id: String) -> String:
	return CARDS.habit_display_name(habit_id)


static func build_info_column(body: Control, leader_id: String, def: Dictionary) -> void:
	CARDS.build_info_column(body, leader_id, def)


static func build_passive_box(body: Control, leader_id: String, def: Dictionary) -> void:
	CARDS.build_passive_box(body, leader_id, def)


static func build_stage_box(body: Control, leader_id: String, def: Dictionary) -> void:
	CARDS.build_stage_box(body, leader_id, def)


static func make_stage_step(leader_id: String, pos: int, stage: Dictionary) -> Control:
	return CARDS.make_stage_step(leader_id, pos, stage)


static func build_selected_badge(body: Control, leader_id: String) -> void:
	CARDS.build_selected_badge(body, leader_id)


static func plate_style(selected: bool) -> StyleBoxFlat:
	return CARDS.plate_style(selected)


static func card_style(selected: bool) -> StyleBoxFlat:
	return CARDS.card_style(selected)


static func set_card_selected(card: Control, leader_id: String, selected: bool) -> void:
	CARDS.set_card_selected(card, leader_id, selected)
