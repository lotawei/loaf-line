class_name ProfileScreenChrome
extends RefCounted

## 我的页 v2 样式 / Header / 数据块块（队列 `profile-parts-split`，从 view/profile_screen_parts.gd 拆出）：
## 常量真值（Header / 卡片 / 数据块 / 连签条 / 称号小卡尺寸与配色）+ flat（无描边 StyleBoxFlat）+
## paper_card / build_header / build_avatar / build_title_badge / text_width / icon_texture / icon_badge /
## stat_icon / section_header / stat_tile / _as_int / format_value / display_value / attach_roller。
## 全 static，`host` 为宿主实例：动态读写 `_content` / `_meta` / `_values` / `_card_index` / `_rollers`
## 并调 host 既有方法；不反向引用宿主类（避免 class_name 循环，同 profile_screen_cards.gd）。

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


## 纸卡点击（队列 `profile-journal-tap`）：与称号牌 / 首页统计卡 / 顶栏胶囊同一点击风格——
## 左键 / 触摸松开才触发（复用 TitleScreenBar.is_tap_release 单一判定），右键·按下·中键·非指针无效；
## host 为空 / method 未实现安全 no-op；`method` 是宿主实例上的回调方法名（动态 call，不写宿主类名）。
static func on_card_tap(event: InputEvent, host, method: String) -> void:
	if not TitleScreenBar.is_tap_release(event):
		return
	if host == null or not host.has_method(method):
		return
	host.call(method)
