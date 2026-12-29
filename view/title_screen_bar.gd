class_name TitleScreenBar
extends RefCounted

## 首页顶栏 / 标题木牌 / 老板娘 / 气泡 构建与静态样式 helper（从 view/title_screen_parts.gd 原样迁出）。
## 节点名 / 文案 key / 坐标 / 配色 / 字号 / 无描边样式 / 信号接线逐字不变。
## 全 static：host 为首页宿主实例，动态写 host._level_label / _coins_label / _stage_tag_label /
## _streak_badge / _streak_label / _bubble_label / _bubble_anim / _coins_roller / _boss
## 并调 host.hooks_callback / host._on_boss_tapped；本文件不反向引用宿主类（避免 class_name 双向引用）。

const DESIGN_SIZE := Vector2(720, 1560)
const CTA_POS := Vector2(48, 1004)
const CTA_SIZE := Vector2(624, 132)
## 首页 v2 顶栏「一把尺」（ux-refresh.md §1.1）：三件统一 64 高、胶囊圆角 32、右组 gap 12 贴右。
const TOP_BAR_POS := Vector2(28, 44)
const TOP_BAR_SIZE := Vector2(664, 72)
const TOP_ROW_H := 64.0
const PILL_PAD_X := 16.0
const AVATAR_SIZE := 52.0
const AVATAR_ICON := 28.0
const PROFILE_GAP := 10.0
const COIN_PAD_X := 18.0
const COIN_ICON := 28.0
const COIN_GAP := 8.0
const RIGHT_GAP := 12.0
const SETTINGS_SIZE := 64.0
const SETTINGS_ICON := 30.0
const LEVEL_FONT_SIZE := 22
const COINS_FONT_SIZE := 26
const TOP_ROW_TEXT_H := 30.0
const PILL_RADIUS := 32
const PILL_ALPHA := 0.90
const PILL_SHADOW_ALPHA := 0.10
const PILL_SHADOW_BLUR := 12
const PILL_SHADOW_OFFSET := Vector2(0, 4)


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


static func transparent_button_style(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	return sb


static func place(parent: Control, node: Control, pos: Vector2, node_size: Vector2) -> void:
	node.position = pos
	node.size = node_size
	parent.add_child(node)


static func build_top_bar(host, content: Control) -> void:
	## 首页 v2 顶栏：HomeProfilePill（纸胶囊 + 52 头像 + 22 号等级）/ HomeTopRight（HomeCoinPill +
	## 64×64 设置圆钮），三件统一 64 高、垂直居中，右侧组 gap 12 贴右（en_US 不再撑宽）。
	var bar := Control.new()
	bar.name = "HomeTopBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(content, bar, TOP_BAR_POS, TOP_BAR_SIZE)
	host._top_bar = bar

	var pill := Panel.new()
	pill.name = "HomeProfilePill"
	## 可点跳转「我的」：左键 / 触摸松开才触发（与统计卡同一套点击风格）。
	pill.mouse_filter = Control.MOUSE_FILTER_STOP
	pill.gui_input.connect(TitleScreenBar.on_pill_gui_input.bind(host, "on_profile"))
	pill.add_theme_stylebox_override("panel", pill_style(Color(UiArt.COL_PAPER_HI, PILL_ALPHA)))
	place(bar, pill, Vector2(0, 4), Vector2(220, TOP_ROW_H))
	host._profile_pill = pill

	var avatar := Panel.new()
	avatar.name = "HomeAvatar"
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.add_theme_stylebox_override("panel", flat(UiArt.COL_PAPER_HI, 26))
	place(pill, avatar, Vector2(PILL_PAD_X, 6), Vector2(AVATAR_SIZE, AVATAR_SIZE))
	var cat := TextureRect.new()
	cat.name = "HomeAvatarIcon"
	cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cat.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cat.texture = UiIcons.texture("cat", UiArt.COL_WOOD)
	place(avatar, cat, Vector2(12, 12), Vector2(AVATAR_ICON, AVATAR_ICON))

	host._level_label = Label.new()
	host._level_label.name = "HomeLevelLabel"
	host._level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._level_label.add_theme_font_override("font", HomeTabBar.bold_font())
	host._level_label.add_theme_font_size_override("font_size", LEVEL_FONT_SIZE)
	host._level_label.add_theme_color_override("font_color", UiArt.COL_INK)
	host._level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(pill, host._level_label, Vector2(78, 17), Vector2(120, TOP_ROW_TEXT_H))

	var right := Control.new()
	right.name = "HomeTopRight"
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(bar, right, Vector2(432, 4), Vector2(232, TOP_ROW_H))
	host._top_right = right

	var coin_pill := Panel.new()
	coin_pill.name = "HomeCoinPill"
	## 可点跳转「摊位」：左键 / 触摸松开才触发（与统计卡同一套点击风格）。
	coin_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	coin_pill.gui_input.connect(TitleScreenBar.on_pill_gui_input.bind(host, "on_stall"))
	coin_pill.add_theme_stylebox_override(
		"panel", pill_style(Color(UiArt.COL_PAPER_HI, PILL_ALPHA))
	)
	place(right, coin_pill, Vector2(0, 0), Vector2(156, TOP_ROW_H))
	host._coin_pill = coin_pill
	var coin_icon := TextureRect.new()
	coin_icon.name = "HomeCoinIcon"
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	coin_icon.texture = UiIcons.texture("coin", Color("D99A1E"))
	place(coin_pill, coin_icon, Vector2(COIN_PAD_X, 18), Vector2(COIN_ICON, COIN_ICON))
	## 金币弹起 + 旋转 360°（motion.json → coin_pop）：绕图标自身中心转，只动 position/rotation。
	coin_icon.pivot_offset = coin_icon.size * 0.5
	UiMotionAnimator.attach_coin(coin_icon)
	host._coins_label = Label.new()
	host._coins_label.name = "HomeCoinsLabel"
	host._coins_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._coins_label.add_theme_font_override("font", HomeTabBar.bold_font())
	host._coins_label.add_theme_font_size_override("font_size", COINS_FONT_SIZE)
	host._coins_label.add_theme_color_override("font_color", UiArt.COL_INK)
	host._coins_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(coin_pill, host._coins_label, Vector2(54, 17), Vector2(92, TOP_ROW_TEXT_H))
	host._coins_roller = HomeValueRoller.attach(
		host._coins_label, func(n: int) -> String: return HomeValueRoller.format_count(n)
	)

	var settings := Button.new()
	settings.name = "BtnSettings"
	settings.text = I18n.t("title.settings")
	settings.tooltip_text = settings.text
	settings.focus_mode = Control.FOCUS_NONE
	## 文案仅供契约/无障碍（en_US「Settings」不参与量宽，白字透明 + clip_text 保 64 圆钮不被撑宽）。
	settings.clip_text = true
	settings.add_theme_font_size_override("font_size", 16)
	for color_key in [
		"font_color",
		"font_hover_color",
		"font_pressed_color",
		"font_focus_color",
		"font_disabled_color",
	]:
		settings.add_theme_color_override(color_key, Color(0, 0, 0, 0))
	settings.add_theme_stylebox_override(
		"normal", pill_style(Color(UiArt.COL_PAPER_HI, PILL_ALPHA))
	)
	settings.add_theme_stylebox_override("hover", pill_style(UiArt.COL_PAPER_HI))
	settings.add_theme_stylebox_override("pressed", pill_style(UiArt.COL_PAPER))
	settings.add_theme_stylebox_override("focus", transparent_button_style(PILL_RADIUS))
	settings.pressed.connect(host.hooks_callback("on_settings"))
	place(right, settings, Vector2(168, 0), Vector2(SETTINGS_SIZE, SETTINGS_SIZE))
	host._settings_btn = settings
	var sicon := TextureRect.new()
	sicon.name = "SettingsIcon"
	sicon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sicon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sicon.texture = UiIcons.texture("settings", UiArt.COL_INK)
	place(settings, sicon, Vector2(17, 17), Vector2(SETTINGS_ICON, SETTINGS_ICON))

	## 当前佩戴称号纸胶囊（未佩戴隐藏不占位）：昵称行右侧、贴等级胶囊之后。
	TitleScreenBadge.build(host, bar)
	layout_top_bar(host)


static func on_pill_gui_input(event: InputEvent, host, hook_key: String) -> void:
	## 顶栏胶囊点击跳转：左键 / 触摸松开才触发（按下不拦事件、右键无效），走 host.hooks_callback(key)。
	if not is_tap_release(event):
		return
	host.hooks_callback(hook_key).call()


static func is_tap_release(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed
	if event is InputEventScreenTouch:
		return not (event as InputEventScreenTouch).pressed
	return false


static func pill_style(fill: Color) -> StyleBoxFlat:
	## 首页 v2 顶栏纸胶囊 / 圆钮统一皮肤：圆角 32、无描边、柔影 (0,4) blur 12 alpha .10。
	return flat(
		fill,
		PILL_RADIUS,
		Color(UiArt.COL_SHADOW, PILL_SHADOW_ALPHA),
		PILL_SHADOW_BLUR,
		PILL_SHADOW_OFFSET
	)


static func text_width(label: Label, text: String) -> float:
	if label == null:
		return 0.0
	var font := label.get_theme_font("font")
	if font == null:
		return 0.0
	var font_size := label.get_theme_font_size("font_size")
	if font_size <= 0:
		font_size = 16
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


static func layout_top_bar(host) -> void:
	## 按当前真实文案（等级 / 金币 / en_US 长句）量宽并重排：等级胶囊 + 右侧组贴右，不越界不重叠。
	var bar: Control = host._top_bar
	var pill: Control = host._profile_pill
	var right: Control = host._top_right
	if bar == null or pill == null or right == null:
		return
	var level: Label = host._level_label
	var level_w := ceilf(text_width(level, level.text)) + 2.0
	pill.size = Vector2(PILL_PAD_X * 2.0 + AVATAR_SIZE + PROFILE_GAP + level_w, TOP_ROW_H)
	var text_y := (TOP_ROW_H - TOP_ROW_TEXT_H) * 0.5
	level.position = Vector2(PILL_PAD_X + AVATAR_SIZE + PROFILE_GAP, text_y)
	level.size = Vector2(level_w, TOP_ROW_TEXT_H)

	var coin_pill: Control = host._coin_pill
	var coins: Label = host._coins_label
	var coins_w := ceilf(text_width(coins, coins.text)) + 2.0
	var coin_w := COIN_PAD_X * 2.0 + COIN_ICON + COIN_GAP + coins_w
	coin_pill.size = Vector2(coin_w, TOP_ROW_H)
	coins.position = Vector2(COIN_PAD_X + COIN_ICON + COIN_GAP, text_y)
	coins.size = Vector2(coins_w, TOP_ROW_TEXT_H)

	var settings: Control = host._settings_btn
	var right_w := coin_w + RIGHT_GAP + SETTINGS_SIZE
	right.size = Vector2(right_w, TOP_ROW_H)
	right.position = Vector2(bar.size.x - right_w, (bar.size.y - TOP_ROW_H) * 0.5)
	settings.position = Vector2(coin_w + RIGHT_GAP, 0.0)
	## 极长等级文案（异常存档）时压缩文字区并省略，绝不压右侧组。
	var max_pill_w := bar.size.x - right_w - RIGHT_GAP
	if pill.size.x > max_pill_w:
		pill.size.x = maxf(max_pill_w, 0.0)
		var label_w := maxf(max_pill_w - PILL_PAD_X * 2.0 - AVATAR_SIZE - PROFILE_GAP, 0.0)
		level.size.x = label_w
		level.clip_text = true
		level.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


static func build_title_plaque(content: Control) -> void:
	## 首页 v2 标题纸卡（ux-refresh.md §1.3）：#FFF6E6F2 圆角 26 + 柔影 (0,6) blur 16，替代重木框。
	var plaque := PanelContainer.new()
	plaque.name = "TitlePlaque"
	plaque.add_theme_stylebox_override(
		"panel",
		flat(Color(UiArt.COL_PAPER_HI, 0.95), 26, Color(UiArt.COL_SHADOW, 0.14), 16, Vector2(0, 6))
	)
	place(content, plaque, Vector2(222, 120), Vector2(276, 88))

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	plaque.add_child(col)

	var title_l := Label.new()
	title_l.name = "TitleMain"
	title_l.text = I18n.t("title.main")
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.add_theme_font_override("font", HomeTabBar.bold_font())
	title_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("title"))
	title_l.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(title_l)

	var sub := Label.new()
	sub.name = "TitleSub"
	sub.text = I18n.t("title.sub")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	col.add_child(sub)


static func build_boss(host, content: Control) -> void:
	host._boss = BossLady.new()
	host._boss.name = "BossLady"
	place(content, host._boss, Vector2(158, 214), BossLady.DESIGN_SIZE)
	host._boss.tapped.connect(host._on_boss_tapped)

	var plate := Panel.new()
	plate.name = "BossNamePlate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", flat(Color(UiArt.COL_INK, 0.85), 20))
	place(content, plate, Vector2(210, 688), Vector2(196, 40))
	var name_label := Label.new()
	name_label.name = "BossNameLabel"
	name_label.text = I18n.t("home.boss_name")
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.add_child(name_label)


static func build_bubble(host, content: Control) -> void:
	var bubble := Panel.new()
	bubble.name = "BossBubble"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_theme_stylebox_override(
		"panel",
		flat(Color(UiArt.COL_PAPER_HI, 0.96), 32, Color(UiArt.COL_SHADOW, 0.12), 10, Vector2(0, 4))
	)
	place(content, bubble, Vector2(404, 212), Vector2(280, 128))
	host._bubble_label = Label.new()
	host._bubble_label.name = "BossBubbleLabel"
	host._bubble_label.text = I18n.t("home.bubble")
	host._bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host._bubble_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host._bubble_label.add_theme_font_size_override("font_size", 28)
	host._bubble_label.add_theme_color_override("font_color", UiArt.COL_INK)
	host._bubble_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._bubble_label.add_theme_font_override("font", HomeTabBar.bold_font())
	place(bubble, host._bubble_label, Vector2(16, 12), Vector2(248, 104))
	host._bubble_anim = UiMotionAnimator.attach_pop(bubble)
	## 3 句轮流（motion.json → bubble_rotate.period_ms，6s）：切句并复用上面的 pop 重弹。
	HomeBubbleRotator.attach(host._bubble_label, host._bubble_anim)
