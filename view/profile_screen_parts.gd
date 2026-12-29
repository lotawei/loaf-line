class_name ProfileScreenParts
extends RefCounted

## 我的页 v2（队列 `ux-profile-v2`；设计 docs/design/ui-redesign/ux-refresh.md §3）卡片 / 数值块构建与静态样式 helper。
## 四张纸卡（战绩 392 / 每日挑战 300 / 手记 204 / 我的称号 248）填满 168→1372，Header 带 72 圆头像；
## 数值块 = 标签在上 + 42 号值 + 右侧 48 圆底图标；每日挑战带连签条 `ProfileDailyStreakStrip`；
## 手记改为 `ProfileJournalValue` + `ProfileJournalProgress` 进度条 + 余量提示；称号卡三态 `ProfileTitleTile_<id>`。
## 全 static，`host` 为宿主实例：动态读写 `_content` / `_meta` / `_values` / `_card_index` / `_rollers`
## 并调 host 既有方法；不反向引用宿主类（避免 class_name 循环，同 settings_screen_parts.gd）。

const HEADER_POS := Vector2(28, 44)
const HEADER_SIZE := Vector2(664, 108)
const HEADER_AVATAR_SIZE := 72.0
const HEADER_AVATAR_GAP := 12.0
const CARD_POS_X := 28.0
const CARD_WIDTH := 664.0
const CARDS_TOP := 168.0
const CARD_GAP := 20.0
const CARD_RADIUS := 32
const CARD_PAD := 24.0
const TILE_RADIUS := 24
const TILE_GAP := 16.0
const TILE_H := 142.0
## Header 佩戴称号胶囊（stall-title-wear）：标题文本右侧的小纸胶囊，未佩戴不建节点不占位。
const TITLE_BADGE_GAP := 16.0
const TITLE_BADGE_H := 40.0
const TITLE_BADGE_FONT_SIZE := 20
const TITLE_BADGE_PAD := 18.0
const TITLE_BADGE_MIN_W := 96.0
const BATTLE_CARD_H := 392.0
const DAILY_CARD_H := 300.0
const JOURNAL_CARD_H := 204.0
const TITLES_CARD_H := 248.0
const SECTION_FONT_SIZE := 28
const SECTION_NOTE_FONT_SIZE := 18
const SECTION_ICON_SIZE := 36.0
const SECTION_ICON_GLYPH := 20.0
const SECTION_NOTE_W := 240.0
const STAT_ICON_SIZE := 48.0
const STAT_ICON_GLYPH := 24.0
const STAT_VALUE_FONT_SIZE := 42
const STAT_LABEL_FONT_SIZE := 20
const STAT_PAD := 14.0
const JOURNAL_VALUE_FONT_SIZE := 44
const JOURNAL_PROGRESS_H := 14.0
const JOURNAL_PROGRESS_RADIUS := 7
const STREAK_STRIP_H := 48.0
const STREAK_STRIP_RADIUS := 18
const TITLE_TILE_H := 100.0
const TITLE_TILE_RADIUS := 22
const TITLE_TILE_GAP := 14.0
const TITLE_TILE_GLYPH := 28.0
## 设计稿局部色（暖橙纸 / 水青纸 / 玫红纸 / 橙深字），不新起主题 token。
const COL_WARM := Color("FFE3CC")
const COL_ROSE_TINT := Color("F9DDE4")
const COL_TEAL_TINT := Color("DCEBE8")
const COL_ACCENT_DEEP := Color("8F3D0C")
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
		flat(
			Color(UiArt.COL_PAPER_HI, 0.95),
			CARD_RADIUS,
			Color(UiArt.COL_SHADOW, 0.12),
			18,
			Vector2(0, 8)
		)
	)
	card.position = pos
	card.size = card_size
	host._content.add_child(card)
	## 我的页动效（profile-motion）：四张纸卡按序上浮入场。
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
	build_avatar(header)


## Header 右侧 72×72 圆头像（纸底 + cat 36 矢量图标；不占位文字区）。
static func build_avatar(header: Control) -> void:
	var avatar := Panel.new()
	avatar.name = "ProfileAvatar"
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.add_theme_stylebox_override(
		"panel",
		flat(
			Color(UiArt.COL_PAPER_HI, 0.9),
			int(HEADER_AVATAR_SIZE / 2.0),
			Color(UiArt.COL_SHADOW, 0.12),
			10,
			Vector2(0, 3)
		)
	)
	avatar.position = Vector2(
		HEADER_SIZE.x - HEADER_AVATAR_SIZE, (HEADER_SIZE.y - HEADER_AVATAR_SIZE) / 2.0
	)
	avatar.size = Vector2(HEADER_AVATAR_SIZE, HEADER_AVATAR_SIZE)
	header.add_child(avatar)
	icon_texture(avatar, "ProfileAvatarIcon", Vector2(18, 18), 36.0, "cat", UiArt.COL_WOOD)


## 当前佩戴称号小纸胶囊（队列 `stall-title-wear`）：明文走 `StallOffers.equipped_title`（内容覆写 +
## 当前语言），只读传入 meta。未佩戴 / 佩戴 id 无效 → 不建节点不占位；超宽省略且不压右侧头像。
static func build_title_badge(host, header: Control, title: Label) -> void:
	var badge_text := StallOffers.equipped_title(host._meta)
	if badge_text == "":
		return
	var x := text_width(title.text, 56) + TITLE_BADGE_GAP
	var max_w := HEADER_SIZE.x - HEADER_AVATAR_SIZE - HEADER_AVATAR_GAP - x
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


## 矢量图标 TextureRect（无描边、保持比例、线性 mipmap）。
static func icon_texture(
	parent: Control, node_name: String, pos: Vector2, icon_size: float, glyph: String, fg: Color
) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = node_name
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = UiIcons.texture(glyph, fg)
	icon.position = pos
	icon.size = Vector2(icon_size, icon_size)
	parent.add_child(icon)
	return icon


## 圆形图标底 + 图标（数据块 48 / 分节标题 36）。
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
	var panel := Panel.new()
	panel.name = bg_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", flat(bg, int(circle / 2.0)))
	panel.position = pos
	panel.size = Vector2(circle, circle)
	parent.add_child(panel)
	var off := (circle - glyph_size) / 2.0
	icon_texture(panel, icon_name, Vector2(off, off), glyph_size, glyph, fg)
	return panel


## 数据块图标配色：key → [glyph, 前景, 圆底色]。
static func stat_icon(key: String) -> Array:
	match key:
		"runs_cleared":
			return ["accept", UiArt.COL_ACCENT, COL_WARM]
		"runs_lost":
			return ["rotate_ccw", UiArt.COL_PINK, COL_ROSE_TINT]
		"runs_started":
			return ["go", UiArt.COL_TEAL_DK, COL_TEAL_TINT]
		"best_round":
			return ["deploy", UiArt.COL_WOOD, COL_WARM]
		"daily_cleared":
			return ["accept", UiArt.COL_TEAL_DK, COL_TEAL_TINT]
		"daily_streak":
			return ["flame", UiArt.COL_ACCENT, COL_WARM]
	return ["accept", UiArt.COL_WOOD_DK, COL_WARM]


## 分节标题行：左 28 号粗标题 + 右侧 18 号说明 + 36 圆底图标（图标贴右缘）。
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
	var title := Label.new()
	title.name = "ProfileSection_%s" % section
	title.text = I18n.t(title_key)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", SECTION_FONT_SIZE)
	title.add_theme_font_override("font", HomeTabBar.bold_font())
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title.position = Vector2(CARD_PAD, 20.0)
	title.size = Vector2(220.0, 38.0)
	card.add_child(title)

	var note := Label.new()
	note.name = note_name
	note.text = I18n.t(note_key)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_theme_font_size_override("font_size", SECTION_NOTE_FONT_SIZE)
	note.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.9))
	note.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_LEFT if note_left else HORIZONTAL_ALIGNMENT_RIGHT
	)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.clip_text = true
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if note_left:
		## 手记卡：说明文字跟标题下方左对齐（右侧 44 号分数占位，不压）。
		note.position = Vector2(CARD_PAD, 58.0)
	else:
		note.position = Vector2(
			CARD_WIDTH - CARD_PAD - SECTION_ICON_SIZE - 12.0 - SECTION_NOTE_W, 26.0
		)
	note.size = Vector2(SECTION_NOTE_W, 26.0)
	card.add_child(note)

	icon_badge(
		card,
		"ProfileSectionIconBg_%s" % section,
		"ProfileSectionIcon_%s" % section,
		Vector2(CARD_WIDTH - CARD_PAD - SECTION_ICON_SIZE, 18.0),
		SECTION_ICON_SIZE,
		icon,
		fg,
		bg,
		SECTION_ICON_GLYPH
	)


static func stat_tile(
	host, parent: Control, key: String, label_key: String, pos: Vector2, tile_size: Vector2
) -> void:
	var tile := Panel.new()
	tile.name = "ProfileTile_%s" % key
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", flat(Color(UiArt.COL_PAPER_MID, 0.4), TILE_RADIUS))
	tile.position = pos
	tile.size = tile_size
	parent.add_child(tile)

	var text_w := tile_size.x - STAT_PAD * 2.0 - STAT_ICON_SIZE - 10.0
	var caption := Label.new()
	caption.name = "ProfileStatLabel_%s" % key
	caption.text = I18n.t(label_key)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size", STAT_LABEL_FONT_SIZE)
	caption.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.95))
	caption.clip_text = true
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.position = Vector2(STAT_PAD, 14.0)
	caption.size = Vector2(text_w, 30.0)
	tile.add_child(caption)

	var value := Label.new()
	value.name = "ProfileStat_%s" % key
	var display_text := display_value(host, key)
	value.text = display_text
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.add_theme_font_size_override("font_size", STAT_VALUE_FONT_SIZE)
	value.add_theme_font_override("font", HomeTabBar.bold_font())
	value.add_theme_color_override("font_color", UiArt.COL_INK)
	value.clip_text = true
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value.position = Vector2(STAT_PAD, 50.0)
	value.size = Vector2(text_w, 60.0)
	tile.add_child(value)
	attach_roller(host, key, value, display_text)

	var spec := stat_icon(key)
	icon_badge(
		tile,
		"ProfileStatIconBg_%s" % key,
		"ProfileStatIcon_%s" % key,
		Vector2(tile_size.x - STAT_PAD - STAT_ICON_SIZE, (tile_size.y - STAT_ICON_SIZE) / 2.0),
		STAT_ICON_SIZE,
		str(spec[0]),
		spec[1],
		spec[2],
		STAT_ICON_GLYPH
	)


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


## 数值块格式器：连签走 `profile.stat_days`（`{days} 天`），其余千分位。
static func format_value(key: String, value: int) -> String:
	if key == "daily_streak":
		return I18n.t("profile.stat_days", {"days": HomeValueRoller.format_count(value)})
	return HomeValueRoller.format_count(value)


## 数值块显示文本：会滚动的数值走 format_value，「—」/ journal 分数原样。
static func display_value(host, key: String) -> String:
	var raw := str(host._values.get(key, ""))
	if key in ROLL_KEYS and raw.is_valid_int():
		return format_value(key, maxi(int(raw), 0))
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
		label, func(n: int) -> String: return format_value(key, n), "profile_roll"
	)
	roller.set_value(to, final_text)
	host._rollers[key] = roller


static func build_battle_card(host) -> void:
	var card := paper_card(
		host,
		"ProfileCard_battle",
		Vector2(CARD_POS_X, CARDS_TOP),
		Vector2(CARD_WIDTH, BATTLE_CARD_H)
	)
	section_header(
		card,
		"battle",
		"profile.section_battle",
		"profile.battle_note",
		"ProfileSectionNote_battle",
		"swords",
		UiArt.COL_ACCENT,
		COL_WARM
	)
	var keys_by_col := [
		["runs_cleared", "runs_lost"],
		["runs_started", "best_round"],
	]
	var top := 68.0
	var tile_w := (CARD_WIDTH - CARD_PAD * 2.0 - TILE_GAP) / 2.0
	for row in keys_by_col.size():
		for col in 2:
			var key := str(keys_by_col[row][col])
			stat_tile(
				host,
				card,
				key,
				"profile.stat_%s" % key,
				Vector2(
					CARD_PAD + float(col) * (tile_w + TILE_GAP),
					top + float(row) * (TILE_H + TILE_GAP)
				),
				Vector2(tile_w, TILE_H)
			)


static func build_daily_card(host) -> void:
	var pos := Vector2(CARD_POS_X, CARDS_TOP + BATTLE_CARD_H + CARD_GAP)
	var card := paper_card(host, "ProfileCard_daily", pos, Vector2(CARD_WIDTH, DAILY_CARD_H))
	section_header(
		card,
		"daily",
		"profile.section_daily",
		"profile.daily_note",
		"ProfileSectionNote_daily",
		"flame",
		UiArt.COL_ACCENT,
		COL_WARM
	)
	var keys := ["daily_cleared", "daily_streak"]
	var tile_w := (CARD_WIDTH - CARD_PAD * 2.0 - TILE_GAP) / 2.0
	for col in keys.size():
		var key := str(keys[col])
		stat_tile(
			host,
			card,
			key,
			"profile.stat_%s" % key,
			Vector2(CARD_PAD + float(col) * (tile_w + TILE_GAP), 68.0),
			Vector2(tile_w, TILE_H)
		)
	build_streak_strip(host, card, DAILY_CARD_H - CARD_PAD - STREAK_STRIP_H)


## 每日挑战底部连签条 `ProfileDailyStreakStrip`（48 高暖橙纸胶囊 + flame 22 + 19 号 600）。
## 连签 0 天显示引导文案 `profile.daily_streak_empty`，不编造数字。
static func build_streak_strip(host, card: Panel, y: float) -> void:
	var strip := Panel.new()
	strip.name = "ProfileDailyStreakStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", flat(COL_WARM, STREAK_STRIP_RADIUS))
	strip.position = Vector2(CARD_PAD, y)
	strip.size = Vector2(CARD_WIDTH - CARD_PAD * 2.0, STREAK_STRIP_H)
	card.add_child(strip)
	icon_texture(strip, "ProfileDailyStreakIcon", Vector2(16, 13), 22.0, "flame", UiArt.COL_ACCENT)

	var days := maxi(_as_int(str(host._values.get("daily_streak_days", "0"))), 0)
	var label := Label.new()
	label.name = "ProfileDailyStreakLabel"
	if days > 0:
		label.text = I18n.t("profile.daily_streak_strip", {"days": days})
	else:
		label.text = I18n.t("profile.daily_streak_empty")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", COL_ACCENT_DEEP)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.position = Vector2(48.0, 0.0)
	label.size = Vector2(CARD_WIDTH - CARD_PAD * 2.0 - 64.0, STREAK_STRIP_H)
	strip.add_child(label)


static func build_journal_card(host) -> void:
	var offset := BATTLE_CARD_H + CARD_GAP + DAILY_CARD_H + CARD_GAP
	var card := paper_card(
		host,
		"ProfileCard_journal",
		Vector2(CARD_POS_X, CARDS_TOP + offset),
		Vector2(CARD_WIDTH, JOURNAL_CARD_H)
	)
	section_header(
		card,
		"journal",
		"profile.section_journal",
		"profile.journal_sub",
		"ProfileSectionNote_journal",
		"book_open",
		UiArt.COL_TEAL_DK,
		COL_TEAL_TINT,
		true
	)
	var unlocked := maxi(_as_int(str(host._values.get("journal_unlocked", "0"))), 0)
	var total := maxi(_as_int(str(host._values.get("journal_total", "0"))), 0)

	var value := Label.new()
	value.name = "ProfileJournalValue"
	value.text = str(host._values.get("journal", ""))
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.add_theme_font_size_override("font_size", JOURNAL_VALUE_FONT_SIZE)
	value.add_theme_font_override("font", HomeTabBar.bold_font())
	value.add_theme_color_override("font_color", UiArt.COL_INK)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	## 右侧让出 36 圆底图标位（图标贴右缘），44 号分数右对齐到图标左侧。
	value.position = Vector2(CARD_WIDTH - CARD_PAD - SECTION_ICON_SIZE - 12.0 - 220.0, 14.0)
	value.size = Vector2(220.0, 56.0)
	card.add_child(value)

	var bar_w := CARD_WIDTH - CARD_PAD * 2.0
	var track := Panel.new()
	track.name = "ProfileJournalProgress"
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_theme_stylebox_override(
		"panel", flat(Color(UiArt.COL_PAPER_MID, 0.6), JOURNAL_PROGRESS_RADIUS)
	)
	track.position = Vector2(CARD_PAD, 104.0)
	track.size = Vector2(bar_w, JOURNAL_PROGRESS_H)
	card.add_child(track)
	var ratio := 0.0
	if total > 0:
		ratio = clampf(float(unlocked) / float(total), 0.0, 1.0)
	var fill := Panel.new()
	fill.name = "ProfileJournalFill"
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_theme_stylebox_override("panel", flat(UiArt.COL_ACCENT, JOURNAL_PROGRESS_RADIUS))
	fill.position = Vector2.ZERO
	fill.size = Vector2(bar_w * ratio, JOURNAL_PROGRESS_H)
	fill.visible = ratio > 0.0
	track.add_child(fill)

	var hint := Label.new()
	hint.name = "ProfileJournalHint"
	if total > 0 and unlocked >= total:
		hint.text = I18n.t("profile.journal_all_done")
	else:
		hint.text = I18n.t("profile.journal_hint", {"n": maxi(total - unlocked, 0)})
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.85))
	hint.clip_text = true
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.position = Vector2(CARD_PAD, 132.0)
	hint.size = Vector2(bar_w, 26.0)
	card.add_child(hint)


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


static func build_title_tile(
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
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
