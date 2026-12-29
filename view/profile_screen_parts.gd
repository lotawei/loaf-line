class_name ProfileScreenParts
extends RefCounted

## 我的页 v2（队列 `ux-profile-v2`；设计 docs/design/ui-redesign/ux-refresh.md §3）薄委托与称号卡块。
## 样式 / Header / 数据块 → view/profile_screen_chrome.gd（常量真值 + flat / paper_card / build_header /
## build_title_badge / text_width / stat_tile / display_value / attach_roller 等）；
## 战绩 / 每日挑战 / 手记三张纸卡与 tab → view/profile_screen_cards.gd（build_battle_card /
## build_daily_card / build_journal_card / build_tab_bar）。
## 本文件保留同名 static 薄委托与常量别名（COL_WARM / TILE_H / TITLES_CARD_H 等真值在 chrome），
## 并保留称号卡 `build_titles_card` / `build_title_tile`（读真实 `StallOffers` 商品表与 meta 三态）。
## 全 static，`host` 为宿主实例：动态读写 `_content` / `_meta` / `_values` / `_card_index` / `_rollers`
## 并调 host 既有方法；不反向引用宿主类（避免 class_name 循环，同 settings_screen_parts.gd）。

const CHROME := preload("res://view/profile_screen_chrome.gd")
const CARDS := preload("res://view/profile_screen_cards.gd")

const HEADER_POS := CHROME.HEADER_POS
const HEADER_SIZE := CHROME.HEADER_SIZE
const HEADER_AVATAR_SIZE := CHROME.HEADER_AVATAR_SIZE
const HEADER_AVATAR_GAP := CHROME.HEADER_AVATAR_GAP
const CARD_POS_X := CHROME.CARD_POS_X
const CARD_WIDTH := CHROME.CARD_WIDTH
const CARDS_TOP := CHROME.CARDS_TOP
const CARD_GAP := CHROME.CARD_GAP
const CARD_RADIUS := CHROME.CARD_RADIUS
const CARD_PAD := CHROME.CARD_PAD
const TILE_RADIUS := CHROME.TILE_RADIUS
const TILE_GAP := CHROME.TILE_GAP
const TILE_H := CHROME.TILE_H
const TITLE_BADGE_GAP := CHROME.TITLE_BADGE_GAP
const TITLE_BADGE_H := CHROME.TITLE_BADGE_H
const TITLE_BADGE_FONT_SIZE := CHROME.TITLE_BADGE_FONT_SIZE
const TITLE_BADGE_PAD := CHROME.TITLE_BADGE_PAD
const TITLE_BADGE_MIN_W := CHROME.TITLE_BADGE_MIN_W
const BATTLE_CARD_H := CHROME.BATTLE_CARD_H
const DAILY_CARD_H := CHROME.DAILY_CARD_H
const JOURNAL_CARD_H := CHROME.JOURNAL_CARD_H
const TITLES_CARD_H := CHROME.TITLES_CARD_H
const SECTION_FONT_SIZE := CHROME.SECTION_FONT_SIZE
const SECTION_NOTE_FONT_SIZE := CHROME.SECTION_NOTE_FONT_SIZE
const SECTION_ICON_SIZE := CHROME.SECTION_ICON_SIZE
const SECTION_ICON_GLYPH := CHROME.SECTION_ICON_GLYPH
const SECTION_NOTE_W := CHROME.SECTION_NOTE_W
const STAT_ICON_SIZE := CHROME.STAT_ICON_SIZE
const STAT_ICON_GLYPH := CHROME.STAT_ICON_GLYPH
const STAT_VALUE_FONT_SIZE := CHROME.STAT_VALUE_FONT_SIZE
const STAT_LABEL_FONT_SIZE := CHROME.STAT_LABEL_FONT_SIZE
const STAT_PAD := CHROME.STAT_PAD
const JOURNAL_VALUE_FONT_SIZE := CHROME.JOURNAL_VALUE_FONT_SIZE
const JOURNAL_PROGRESS_H := CHROME.JOURNAL_PROGRESS_H
const JOURNAL_PROGRESS_RADIUS := CHROME.JOURNAL_PROGRESS_RADIUS
const STREAK_STRIP_H := CHROME.STREAK_STRIP_H
const STREAK_STRIP_RADIUS := CHROME.STREAK_STRIP_RADIUS
const TITLE_TILE_H := CHROME.TITLE_TILE_H
const TITLE_TILE_RADIUS := CHROME.TITLE_TILE_RADIUS
const TITLE_TILE_GAP := CHROME.TITLE_TILE_GAP
const TITLE_TILE_GLYPH := CHROME.TITLE_TILE_GLYPH
const COL_WARM := CHROME.COL_WARM
const COL_ROSE_TINT := CHROME.COL_ROSE_TINT
const COL_TEAL_TINT := CHROME.COL_TEAL_TINT
const COL_ACCENT_DEEP := CHROME.COL_ACCENT_DEEP
const STAT_KEYS := CHROME.STAT_KEYS
const ROLL_KEYS := CHROME.ROLL_KEYS


static func flat(
	fill: Color,
	radius: int,
	shadow_color: Color = Color(0, 0, 0, 0),
	shadow_size: int = 0,
	shadow_offset: Vector2 = Vector2.ZERO
) -> StyleBoxFlat:
	return CHROME.flat(fill, radius, shadow_color, shadow_size, shadow_offset)


static func paper_card(host, node_name: String, pos: Vector2, card_size: Vector2) -> Panel:
	return CHROME.paper_card(host, node_name, pos, card_size)


static func build_header(host) -> void:
	CHROME.build_header(host)


static func build_avatar(header: Control) -> void:
	CHROME.build_avatar(header)


static func build_title_badge(host, header: Control, title: Label) -> void:
	CHROME.build_title_badge(host, header, title)


static func text_width(text: String, font_size: int) -> float:
	return CHROME.text_width(text, font_size)


static func icon_texture(
	parent: Control, node_name: String, pos: Vector2, icon_size: float, glyph: String, fg: Color
) -> TextureRect:
	return CHROME.icon_texture(parent, node_name, pos, icon_size, glyph, fg)


static func icon_badge(
	parent: Control,
	bg_name: String,
	icon_name: String,
	pos: Vector2,
	circle: float,
	glyph: String,
	fg: Color,
	bg: Color,
	glyph_size: float
) -> Panel:
	return CHROME.icon_badge(parent, bg_name, icon_name, pos, circle, glyph, fg, bg, glyph_size)


static func stat_icon(key: String) -> Array:
	return CHROME.stat_icon(key)


static func section_header(
	card: Panel,
	section: String,
	title_key: String,
	note_key: String,
	note_name: String,
	icon: String,
	fg: Color,
	bg: Color,
	note_left: bool = false
) -> void:
	CHROME.section_header(card, section, title_key, note_key, note_name, icon, fg, bg, note_left)


static func stat_tile(
	host, parent: Control, key: String, label_key: String, pos: Vector2, tile_size: Vector2
) -> void:
	CHROME.stat_tile(host, parent, key, label_key, pos, tile_size)


static func _as_int(value: Variant) -> int:
	return CHROME._as_int(value)


static func format_value(key: String, value: int) -> String:
	return CHROME.format_value(key, value)


static func display_value(host, key: String) -> String:
	return CHROME.display_value(host, key)


static func attach_roller(host, key: String, label: Label, final_text: String) -> void:
	CHROME.attach_roller(host, key, label, final_text)


static func build_battle_card(host) -> void:
	CARDS.build_battle_card(host)


static func build_daily_card(host) -> void:
	CARDS.build_daily_card(host)


static func build_streak_strip(host, card: Panel, y: float) -> void:
	CARDS.build_streak_strip(host, card, y)


static func build_journal_card(host) -> void:
	CARDS.build_journal_card(host)


static func build_tab_bar(host) -> void:
	CARDS.build_tab_bar(host)


## 我的称号卡（队列 `ux-profile-v2`）：读真实 `StallOffers.offers()` + meta.stall_owned/stall_equipped，
## 三态小卡 已佩戴（暖橙纸 crown 橙 + 佩戴中）/ 已拥有（纸中调 crown 木）/ 未解锁（淡纸 lock 暖灰）。
static func build_titles_card(host) -> void:
	var offset := BATTLE_CARD_H + CARD_GAP + DAILY_CARD_H + CARD_GAP + JOURNAL_CARD_H + CARD_GAP
	var card := paper_card(
		host,
		"ProfileCard_titles",
		Vector2(CARD_POS_X, CARDS_TOP + offset),
		Vector2(CARD_WIDTH, TITLES_CARD_H)
	)
	section_header(
		card,
		"titles",
		"profile.section_titles",
		"profile.titles_owned",
		"ProfileTitlesOwned",
		"crown",
		UiArt.COL_ACCENT,
		COL_WARM
	)
	## 已拥有 N / M 走真实 meta：section_header 落 key 后覆写占位为真实计数。
	var owned_label := card.find_child("ProfileTitlesOwned", true, false) as Label
	if owned_label != null:
		owned_label.text = (
			I18n
			. t(
				"profile.titles_owned",
				{
					"owned": maxi(_as_int(str(host._values.get("titles_owned", "0"))), 0),
					"total": maxi(_as_int(str(host._values.get("titles_total", "0"))), 0),
				}
			)
		)

	var offers := StallOffers.offers()
	var tile_w := (CARD_WIDTH - CARD_PAD * 2.0 - TITLE_TILE_GAP * 2.0) / 3.0
	var equipped := StallOffers.equipped_id(host._meta)
	for i in offers.size():
		var offer: Dictionary = offers[i]
		var offer_id := str(offer.get("id", ""))
		if offer_id == "":
			continue
		var state := "locked"
		if equipped == offer_id and StallOffers.is_owned(host._meta, offer_id):
			state = "equipped"
		elif StallOffers.is_owned(host._meta, offer_id):
			state = "owned"
		build_title_tile(
			host,
			card,
			offer_id,
			StallOffers.text_of(offer, "name"),
			state,
			Vector2(CARD_PAD + float(i) * (tile_w + TITLE_TILE_GAP), 70.0),
			Vector2(tile_w, TITLE_TILE_H)
		)

	var hint := Label.new()
	hint.name = "ProfileTitlesHint"
	hint.text = I18n.t("profile.titles_hint")
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.85))
	hint.clip_text = true
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.position = Vector2(CARD_PAD, 188.0)
	hint.size = Vector2(CARD_WIDTH - CARD_PAD * 2.0, 26.0)
	card.add_child(hint)


## 称号牌点击（队列 `profile-title-tap`）：左键 / 触摸松开才触发（沿用 TitleScreenBar.is_tap_release
## 单一判定），走宿主 `_on_title_tile_pressed`（优先 on_stall hook，否则 switch_tab 到 stall）。
static func on_title_tile_gui_input(event: InputEvent, host) -> void:
	if not TitleScreenBar.is_tap_release(event):
		return
	if host == null:
		return
	host._on_title_tile_pressed()


static func build_title_tile(
	host,
	card: Panel,
	offer_id: String,
	title_name: String,
	state: String,
	pos: Vector2,
	tile_size: Vector2
) -> Panel:
	var fill := Color(UiArt.COL_PAPER_MID, 0.33)
	var icon := "lock"
	var icon_fg := UiArt.COL_GREY
	var state_key := "profile.title_locked"
	var state_fg := UiArt.COL_GREY
	var name_fg := UiArt.COL_GREY
	if state == "equipped":
		fill = COL_WARM
		icon = "crown"
		icon_fg = UiArt.COL_ACCENT
		state_key = "profile.title_equipped"
		state_fg = COL_ACCENT_DEEP
		name_fg = UiArt.COL_INK
	elif state == "owned":
		fill = Color(UiArt.COL_PAPER_MID, 0.5)
		icon = "crown"
		icon_fg = UiArt.COL_WOOD_DK
		state_key = "profile.title_owned"
		state_fg = Color(UiArt.COL_WOOD_DK, 0.9)
		name_fg = UiArt.COL_INK
	var tile := Panel.new()
	tile.name = "ProfileTitleTile_%s" % offer_id
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.gui_input.connect(on_title_tile_gui_input.bind(host))
	tile.add_theme_stylebox_override("panel", flat(fill, TITLE_TILE_RADIUS))
	tile.position = pos
	tile.size = tile_size
	card.add_child(tile)
	icon_texture(
		tile, "ProfileTitleTileIcon_%s" % offer_id, Vector2(14, 12), TITLE_TILE_GLYPH, icon, icon_fg
	)

	var state_label := Label.new()
	state_label.name = "ProfileTitleTileState_%s" % offer_id
	state_label.text = I18n.t(state_key)
	state_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state_label.add_theme_font_size_override("font_size", 18)
	state_label.add_theme_color_override("font_color", state_fg)
	state_label.clip_text = true
	state_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	state_label.position = Vector2(50.0, 14.0)
	state_label.size = Vector2(tile_size.x - 64.0, 26.0)
	tile.add_child(state_label)

	var name_label := Label.new()
	name_label.name = "ProfileTitleTileName_%s" % offer_id
	name_label.text = title_name
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_font_override("font", HomeTabBar.bold_font())
	name_label.add_theme_color_override("font_color", name_fg)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.position = Vector2(14.0, 54.0)
	name_label.size = Vector2(tile_size.x - 28.0, 30.0)
	tile.add_child(name_label)
	return tile
