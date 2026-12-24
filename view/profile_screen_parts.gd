class_name ProfileScreenParts
extends RefCounted

## 我的页卡片 / 数值块构建与静态样式 helper：原样从 view/profile_screen.gd 迁出（行为零变化）。
## 全 static，`host` 为宿主实例：动态读写 `_content` / `_meta` / `_values` /
## `_card_index` / `_rollers` 并调 host 既有方法（不写具体类型以避免 class_name 循环引用，
## 同 view/settings_screen_parts.gd / view/stall_screen_parts.gd）。profile_screen.gd 保留
## 同名薄委托与常量别名，调用路径不变。

const HEADER_POS := Vector2(28, 44)
const HEADER_SIZE := Vector2(664, 96)
const CARD_POS_X := 28.0
const CARD_WIDTH := 664.0
const CARDS_TOP := 164.0
const CARD_GAP := 24.0
const CARD_RADIUS := 32
const TILE_RADIUS := 24
const TILE_GAP := 16.0
## 数值(32 号粗体≈56px 行高) + 标签(20 号≈35px) 共约 91px，块高必须留够（76/72 会让标签溢出块底）。
const TILE_H_TWO_LINE := 104.0
## Header 佩戴称号胶囊（stall-title-wear）：标题文本右侧的小纸胶囊，未佩戴不建节点不占位。
const TITLE_BADGE_GAP := 16.0
const TITLE_BADGE_H := 40.0
const TITLE_BADGE_FONT_SIZE := 20
const TITLE_BADGE_PAD := 18.0
const TITLE_BADGE_MIN_W := 96.0
const BATTLE_CARD_H := 300.0
const DAILY_CARD_H := 196.0
const JOURNAL_CARD_H := 184.0
const STAT_KEYS := [
	"runs_cleared",
	"runs_lost",
	"runs_started",
	"best_round",
	"daily_cleared",
	"daily_streak",
	"journal",
]
## 会从 0 滚到真实值的数值块（profile-motion）；「—」与 journal 分数不滚。
const ROLL_KEYS := [
	"runs_cleared", "runs_lost", "runs_started", "best_round", "daily_cleared", "daily_streak"
]


static func flat(
	fill: Color,
	radius: int,
	shadow_color: Color = Color(0, 0, 0, 0),
	shadow_size: int = 0,
	shadow_offset: Vector2 = Vector2.ZERO
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	if shadow_size > 0 and shadow_color.a > 0.001:
		sb.shadow_color = shadow_color
		sb.shadow_size = shadow_size
		sb.shadow_offset = shadow_offset
	return sb


static func paper_card(host, node_name: String, pos: Vector2, card_size: Vector2) -> Panel:
	var card := Panel.new()
	card.name = node_name
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override(
		"panel",
		flat(UiArt.COL_PAPER_HI, CARD_RADIUS, Color(UiArt.COL_SHADOW, 0.12), 18, Vector2(0, 8))
	)
	card.position = pos
	card.size = card_size
	host._content.add_child(card)
	## 我的页动效（profile-motion）：三张纸卡按序上浮入场（替换原整页 attach_rise(_content)）。
	UiMotionAnimator.attach_card_rise(card, host._card_index)
	host._card_index += 1
	return card


static func build_header(host) -> void:
	var header := Control.new()
	header.name = "ProfileHeader"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.position = HEADER_POS
	header.size = HEADER_SIZE
	host._content.add_child(header)

	var title := Label.new()
	title.name = "ProfileTitle"
	title.text = I18n.t("profile.title")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_font_override("font", HomeTabBar.bold_font())
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title.position = Vector2(0, 0)
	title.size = Vector2(text_width(title.text, 56), 74)
	header.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "ProfileSubtitle"
	subtitle.text = I18n.t("profile.subtitle")
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	subtitle.position = Vector2(0, 68)
	subtitle.size = Vector2(500, 30)
	header.add_child(subtitle)

	build_title_badge(host, header, title)


## 当前佩戴称号小纸胶囊（队列 `stall-title-wear`）：明文走 `StallOffers.equipped_title`（内容覆写 +
## 当前语言），只读传入 meta。未佩戴 / 佩戴 id 无效 → 不建节点不占位；文本超宽省略不越出 Header。
static func build_title_badge(host, header: Control, title: Label) -> void:
	var badge_text := StallOffers.equipped_title(host._meta)
	if badge_text == "":
		return
	var x := text_width(title.text, 56) + TITLE_BADGE_GAP
	var max_w := HEADER_SIZE.x - x
	if max_w < TITLE_BADGE_MIN_W:
		return
	var text_w := text_width(badge_text, TITLE_BADGE_FONT_SIZE)
	var badge_w := clampf(text_w + TITLE_BADGE_PAD * 2.0, TITLE_BADGE_MIN_W, max_w)
	var badge := Panel.new()
	badge.name = "ProfileTitleBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override(
		"panel",
		flat(
			UiArt.COL_PAPER_HI,
			int(TITLE_BADGE_H / 2.0),
			Color(UiArt.COL_SHADOW, 0.14),
			10,
			Vector2(0, 3)
		)
	)
	badge.position = Vector2(x, (74.0 - TITLE_BADGE_H) / 2.0)
	badge.size = Vector2(badge_w, TITLE_BADGE_H)
	header.add_child(badge)

	var label := Label.new()
	label.name = "ProfileTitleBadgeLabel"
	label.text = badge_text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", TITLE_BADGE_FONT_SIZE)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2(TITLE_BADGE_PAD, 0.0)
	label.size = Vector2(badge_w - TITLE_BADGE_PAD * 2.0, TITLE_BADGE_H)
	badge.add_child(label)


## 粗体正文文本宽度（Header 标题 / 称号胶囊排布用，纯测量不改布局）。
static func text_width(text: String, font_size: int) -> float:
	var font := HomeTabBar.bold_font()
	if font == null:
		return 0.0
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


static func section_title(card: Panel, node_name: String, text_key: String) -> void:
	var label := Label.new()
	label.name = node_name
	label.text = I18n.t(text_key)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	label.position = Vector2(24, 18)
	label.size = Vector2(card.size.x - 48.0, 34)
	card.add_child(label)


static func stat_tile(
	host, parent: Control, key: String, label_key: String, pos: Vector2, tile_size: Vector2
) -> void:
	var tile := Panel.new()
	tile.name = "ProfileTile_%s" % key
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", flat(Color(UiArt.COL_PAPER_MID, 0.55), TILE_RADIUS))
	tile.position = pos
	tile.size = tile_size
	parent.add_child(tile)

	var col := VBoxContainer.new()
	col.name = "ProfileStatCol_%s" % key
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(col)

	var value := Label.new()
	value.name = "ProfileStat_%s" % key
	var display_text := display_value(host, key)
	value.text = display_text
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.add_theme_font_size_override("font_size", 32)
	value.add_theme_font_override("font", HomeTabBar.bold_font())
	value.add_theme_color_override("font_color", UiArt.COL_INK)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(value)
	attach_roller(host, key, value, display_text)

	var caption := Label.new()
	caption.name = "ProfileStatLabel_%s" % key
	caption.text = I18n.t(label_key)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size", 20)
	caption.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.85))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(caption)


## 数值转 int（动态 host 取值的宽松解析，同 profile_screen._as_int）。
static func _as_int(value: Variant) -> int:
	match typeof(value):
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return int(value)
		TYPE_STRING:
			return int(str(value)) if str(value).is_valid_int() else 0
	return 0


## 数值块显示文本：会滚动的数值走千分位格式（1260 → 1,260），「—」/ journal 分数原样。
static func display_value(host, key: String) -> String:
	var raw := str(host._values.get(key, ""))
	if key in ROLL_KEYS and raw.is_valid_int():
		return HomeValueRoller.format_count(maxi(int(raw), 0))
	return raw


static func attach_roller(host, key: String, label: Label, final_text: String) -> void:
	## 首帧才从 0 滚到真实值（HomeValueRoller 契约）；「—」与 journal 不挂滚动器，
	## 0 值也不挂（不会闪）。时长读 motion.json `profile_roll.duration_ms`。
	if not key in ROLL_KEYS:
		return
	var to := maxi(_as_int(str(host._values.get(key, ""))), 0)
	if to <= 0:
		return
	var roller := HomeValueRoller.attach(
		label, func(n: int) -> String: return HomeValueRoller.format_count(n), "profile_roll"
	)
	roller.set_value(to, final_text)
	host._rollers[key] = roller


static func build_battle_card(host) -> void:
	var card_h := BATTLE_CARD_H
	var card := paper_card(
		host, "ProfileCard_battle", Vector2(CARD_POS_X, CARDS_TOP), Vector2(CARD_WIDTH, card_h)
	)
	section_title(card, "ProfileSection_battle", "profile.section_battle")
	var keys_by_col := [
		["runs_cleared", "runs_lost"],
		["runs_started", "best_round"],
	]
	var top := 64.0
	var tile_w := (CARD_WIDTH - 48.0 - TILE_GAP) / 2.0
	var tile_h := TILE_H_TWO_LINE
	for row in keys_by_col.size():
		for col in 2:
			var key := str(keys_by_col[row][col])
			stat_tile(
				host,
				card,
				key,
				"profile.stat_%s" % key,
				Vector2(
					24.0 + float(col) * (tile_w + TILE_GAP), top + float(row) * (tile_h + TILE_GAP)
				),
				Vector2(tile_w, tile_h)
			)


static func build_daily_card(host) -> void:
	var pos := Vector2(CARD_POS_X, CARDS_TOP + BATTLE_CARD_H + CARD_GAP)
	var card := paper_card(host, "ProfileCard_daily", pos, Vector2(CARD_WIDTH, DAILY_CARD_H))
	section_title(card, "ProfileSection_daily", "profile.section_daily")
	var keys := ["daily_cleared", "daily_streak"]
	var tile_w := (CARD_WIDTH - 48.0 - TILE_GAP) / 2.0
	for col in keys.size():
		var key := str(keys[col])
		stat_tile(
			host,
			card,
			key,
			"profile.stat_%s" % key,
			Vector2(24.0 + float(col) * (tile_w + TILE_GAP), 72.0),
			Vector2(tile_w, TILE_H_TWO_LINE)
		)


static func build_journal_card(host) -> void:
	var offset := BATTLE_CARD_H + CARD_GAP + DAILY_CARD_H + CARD_GAP
	var card := paper_card(
		host,
		"ProfileCard_journal",
		Vector2(CARD_POS_X, CARDS_TOP + offset),
		Vector2(CARD_WIDTH, JOURNAL_CARD_H)
	)
	section_title(card, "ProfileSection_journal", "profile.section_journal")
	stat_tile(
		host,
		card,
		"journal",
		"profile.stat_journal",
		Vector2(24.0, 64.0),
		Vector2(CARD_WIDTH - 48.0, TILE_H_TWO_LINE)
	)


static func build_tab_bar(host) -> void:
	var tab_bar := HomeTabBar.new()
	tab_bar.build(
		host._content,
		{
			"on_home": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_MAIN),
			"on_collection": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_COLLECTION),
			"on_profile": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_PROFILE),
			"on_stall": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_STALL),
		},
		"me"
	)
