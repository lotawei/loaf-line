class_name TitleScreenBadge
extends RefCounted

## 首页 TopBar 的「当前佩戴称号」纸胶囊（队列 `stall-title-wear-visible`，规格 docs/design/stall/wear-effects.md §3）。
## 全 static：host 为首页宿主实例，动态读写 host._title_badge / _title_badge_label 并读
## host._profile_pill / host._top_right；不反向引用 TitleScreen（避免 class_name 循环，同 view/title_screen_bar.gd）。
## 文案 = host._home_data()["title"]（GameSave.stall_equipped_title()，当前语言内容覆写）；
## 空串（未佩戴）隐藏不占位；有明文时优先贴在 HomeProfilePill 右侧（与顶栏 64 高中心同线），
## 放不下（异常长称号）落到顶栏下方、标题纸卡左侧（x=222）留白内，宽截断省略；
## 扁平纸胶囊无描边；文本超宽才省略，正常 zh/en 称号完整显示。

const TITLE_BADGE_H := 28.0
const TITLE_BADGE_FONT_SIZE := 16
const TITLE_BADGE_PAD := 10.0
const TITLE_BADGE_GAP := 10.0
const TITLE_BADGE_MIN_W := 56.0
const BAR_H := 72.0
const FALLBACK_Y := 76.0
## 落第二行时给标题纸卡（x=222 → 顶栏本地 194）左边留 8px。
const FALLBACK_MAX_W := 186.0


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
	var pill: Control = host._profile_pill
	var pill_end := 0.0
	if pill != null and is_instance_valid(pill):
		pill_end = pill.position.x + pill.size.x
	var right: Control = host._top_right
	var right_left := 664.0
	if right != null and is_instance_valid(right):
		right_left = right.position.x
	var text_w := text_width(text, TITLE_BADGE_FONT_SIZE)
	var lay := title_badge_layout(pill_end, right_left, text_w)
	var badge_size: Vector2 = lay["size"]
	badge.position = lay["pos"]
	badge.size = badge_size
	host._title_badge_label.size = Vector2(
		maxf(badge_size.x - TITLE_BADGE_PAD * 2.0, 0.0), badge_size.y
	)


static func title_badge_layout(pill_end: float, right_left: float, text_w: float) -> Dictionary:
	## 优先贴在等级胶囊右侧（与顶栏三件同垂直中心 y=22）；放不下落到顶栏下方标题纸卡左侧留白。
	var natural_w := maxf(text_w + TITLE_BADGE_PAD * 2.0, TITLE_BADGE_MIN_W)
	var side_x := pill_end + TITLE_BADGE_GAP
	if side_x + natural_w <= right_left - TITLE_BADGE_GAP:
		return {
			"pos": Vector2(side_x, (BAR_H - TITLE_BADGE_H) * 0.5),
			"size": Vector2(natural_w, TITLE_BADGE_H),
		}
	return {
		"pos": Vector2(0.0, FALLBACK_Y),
		"size": Vector2(minf(natural_w, FALLBACK_MAX_W), TITLE_BADGE_H),
	}


static func text_width(text: String, font_size: int) -> float:
	var font := HomeTabBar.bold_font()
	if font == null:
		return 0.0
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
