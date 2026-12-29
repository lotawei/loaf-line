class_name TitleScreenBadge
extends RefCounted

## 首页 TopBar 的「当前佩戴称号」纸胶囊（队列 `stall-title-wear-visible`，规格 docs/design/stall/wear-effects.md §3）。
## 全 static：host 为首页宿主实例，动态读写 host._title_badge / _title_badge_label / _coin_pill 并读
## host._level_label；不反向引用 TitleScreen（避免 class_name 循环，同 view/title_screen_bar.gd）。
## 文案 = host._home_data()["title"]（GameSave.stall_equipped_title()，当前语言内容覆写）；
## 空串（未佩戴）隐藏不占位；有明文时优先放在昵称行右侧，放不下（en_US 长昵称 + 长称号）落到昵称下方第二行；
## 扁平纸胶囊无描边；文本超宽才省略（emoji 尾剪），正常 zh/en 称号完整显示。

const TITLE_BADGE_H := 28.0
const TITLE_BADGE_FONT_SIZE := 16
const TITLE_BADGE_PAD := 10.0
const TITLE_BADGE_GAP := 10.0
const TITLE_BADGE_MIN_W := 56.0
const TITLE_BADGE_SIDE_Y := 20.0
const TITLE_BADGE_ROW_Y := 48.0
const LEVEL_X := 78.0
const BAR_W := 664.0


static func build(host, bar: Control) -> void:
	var badge := Panel.new()
	badge.name = "HomeTitleBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	badge.add_theme_stylebox_override(
		"panel",
		TitleScreenBar.flat(
			UiArt.COL_PAPER_HI,
			int(TITLE_BADGE_H / 2.0),
			Color(UiArt.COL_SHADOW, 0.14),
			8,
			Vector2(0, 2)
		)
	)
	bar.add_child(badge)
	var label := Label.new()
	label.name = "HomeTitleBadgeLabel"
	label.text = ""
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", TITLE_BADGE_FONT_SIZE)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2(TITLE_BADGE_PAD, 0.0)
	label.size = Vector2(0.0, TITLE_BADGE_H)
	badge.add_child(label)
	host._title_badge = badge
	host._title_badge_label = label


static func refresh(host, data: Dictionary) -> void:
	var badge: Panel = host._title_badge
	if badge == null or not is_instance_valid(badge):
		return
	var text := str(data.get("title", ""))
	host._title_badge_label.text = text
	badge.visible = text != ""
	if not badge.visible:
		badge.size = Vector2.ZERO
		host._title_badge_label.size = Vector2.ZERO
		return
	var level_w := _level_text_width(host._level_label)
	var coin_left := BAR_W
	if host._coin_pill != null and is_instance_valid(host._coin_pill):
		coin_left = float((host._coin_pill as Control).position.x)
	var text_w := text_width(text, TITLE_BADGE_FONT_SIZE)
	var lay := title_badge_layout(level_w, coin_left, text_w)
	var badge_size: Vector2 = lay["size"]
	badge.position = lay["pos"]
	badge.size = badge_size
	host._title_badge_label.position = Vector2(TITLE_BADGE_PAD, 0.0)
	host._title_badge_label.size = Vector2(
		maxf(badge_size.x - TITLE_BADGE_PAD * 2.0, 0.0), badge_size.y
	)


static func title_badge_layout(level_text_w: float, coin_left: float, text_w: float) -> Dictionary:
	## 优先放在昵称右侧；放不下落到昵称下方第二行（整栏宽，不压标题木牌 x=222 之前留白）。
	var natural_w := maxf(text_w + TITLE_BADGE_PAD * 2.0, TITLE_BADGE_MIN_W)
	var side_x := LEVEL_X + level_text_w + TITLE_BADGE_GAP
	if side_x + natural_w <= coin_left - TITLE_BADGE_GAP:
		return {
			"pos": Vector2(side_x, TITLE_BADGE_SIDE_Y),
			"size": Vector2(natural_w, TITLE_BADGE_H),
		}
	var row_w := minf(natural_w, BAR_W - LEVEL_X)
	return {
		"pos": Vector2(LEVEL_X, TITLE_BADGE_ROW_Y),
		"size": Vector2(row_w, TITLE_BADGE_H),
	}


static func text_width(text: String, font_size: int) -> float:
	var font := HomeTabBar.bold_font()
	if font == null:
		return 0.0
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


static func _level_text_width(level_label: Label) -> float:
	if level_label == null or not is_instance_valid(level_label):
		return 0.0
	var font := level_label.get_theme_font("font")
	if font == null:
		font = HomeTabBar.regular_font()
	if font == null:
		return 0.0
	var font_size := level_label.get_theme_font_size("font_size")
	if font_size <= 0:
		font_size = 24
	return font.get_string_size(level_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
