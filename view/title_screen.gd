class_name TitleScreen
extends RefCounted

## 首页（设计稿 docs/design/ui-redesign/home.png / home-codex-redesign.md §2）：
## TopBar（头像+等级 / 金币胶囊 / 设置）+ 老板娘·阿橘（BossLady 自绘）+ 气泡 + 名牌 +
## 主 CTA「开始冒险」+ 次按钮行（继续上一局 / 今日挑战 + 连签天数）+ 三格数据条 + HomeTabBar。
## 文案全部走 I18n key；数值由 app_shell 的 refresh_home(data) 填真实存档数据。
## 老流程节点名保持：TitleMain / TitleSub / TitlePlaque / BtnStartAdventure / BtnSettings /
## BtnCollection（由 HomeTabBar 的图鉴 tab 承载）/ BtnDailyChallenge / BtnContinueRun。

const DESIGN_SIZE := Vector2(720, 1560)
const CTA_POS := Vector2(48, 1004)
const CTA_SIZE := Vector2(624, 132)

var _root: Control
var _hooks: Dictionary = {}
var _tab_bar: HomeTabBar
var _boss: BossLady
var _level_label: Label
var _coins_label: Label
var _stage_tag_label: Label
var _wins_label: Label
var _codex_label: Label
var _deepest_label: Label
var _streak_badge: Control
var _streak_label: Label
var _bubble_label: Label
var _bubble_anim: UiMotionAnimator
var _coins_roller: HomeValueRoller
var _wins_roller: HomeValueRoller
var _codex_roller: HomeValueRoller
var _deepest_roller: HomeValueRoller
var _codex_total: int = 0


func build(parent: Control, hooks: Dictionary, home_data: Dictionary = {}) -> Control:
	_hooks = hooks
	var root := Control.new()
	root.name = "TitleScreen"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(root)
	_root = root

	root.add_child(UiArt.make_background())
	## 设计稿首页：森林底图上罩一层暖纸洗色（让顶部墨字 / 纸卡在浅底上可读，底部纸感更明显）。
	var scrim := ColorRect.new()
	scrim.name = "HomeScrim"
	scrim.color = Color(UiArt.COL_PAPER, 0.68)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(scrim)

	var canvas := LogicalCanvas.new()
	canvas.name = "HomeCanvas"
	root.add_child(canvas)
	canvas.set_safe_insets(DisplayLayout.current_insets())
	var vp := root.get_viewport()
	if vp != null and not vp.size_changed.is_connected(_reapply_insets):
		vp.size_changed.connect(_reapply_insets.bind(canvas))

	var content := Control.new()
	content.name = "HomeContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(content)

	_build_top_bar(content)
	_build_title_plaque(content)
	_build_boss(content)
	_build_bubble(content)
	_build_cta(content)
	_build_secondary(content)
	_build_stats(content)
	_tab_bar = HomeTabBar.new()
	_tab_bar.build(content, hooks, "house", "BtnCollection")
	refresh_home(home_data)
	## 切页入场：整屏上浮 12px + 淡入 0.24s（首帧才应用起始态，golden 暂停态保持稳态）。
	UiMotionAnimator.attach_rise(content)
	return root


func _reapply_insets(canvas: LogicalCanvas) -> void:
	if canvas != null and is_instance_valid(canvas):
		canvas.set_safe_insets(DisplayLayout.current_insets())


static func _flat(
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


static func _transparent_button_style(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	return sb


func _place(parent: Control, node: Control, pos: Vector2, node_size: Vector2) -> void:
	node.position = pos
	node.size = node_size
	parent.add_child(node)


func _build_top_bar(content: Control) -> void:
	var bar := Control.new()
	bar.name = "HomeTopBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(content, bar, Vector2(28, 44), Vector2(664, 72))

	## 头像：66 圆纸底 + 矢量猫脸。
	var avatar := Panel.new()
	avatar.name = "HomeAvatar"
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.add_theme_stylebox_override(
		"panel", _flat(UiArt.COL_PAPER_HI, 33, Color(UiArt.COL_SHADOW, 0.12), 8, Vector2(0, 3))
	)
	_place(bar, avatar, Vector2(0, 3), Vector2(66, 66))
	var cat := TextureRect.new()
	cat.name = "HomeAvatarIcon"
	cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cat.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cat.texture = UiIcons.texture("cat", UiArt.COL_WOOD_DK)
	_place(avatar, cat, Vector2(16, 16), Vector2(34, 34))

	_level_label = Label.new()
	_level_label.name = "HomeLevelLabel"
	_level_label.add_theme_font_size_override("font_size", 24)
	_level_label.add_theme_color_override("font_color", UiArt.COL_INK)
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(bar, _level_label, Vector2(78, 14), Vector2(240, 42))

	## 金币胶囊：coin 图标 + 数字（数字为真实存档值，缺省 0）。
	var coin_pill := Panel.new()
	coin_pill.name = "HomeCoinPill"
	coin_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_pill.add_theme_stylebox_override(
		"panel",
		_flat(Color(UiArt.COL_PAPER_HI, 0.92), 24, Color(UiArt.COL_SHADOW, 0.12), 8, Vector2(0, 3))
	)
	_place(bar, coin_pill, Vector2(392, 12), Vector2(156, 48))
	var coin_icon := TextureRect.new()
	coin_icon.name = "HomeCoinIcon"
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	coin_icon.texture = UiIcons.texture("coin", Color("D99A1E"))
	_place(coin_pill, coin_icon, Vector2(14, 10), Vector2(28, 28))
	## 金币弹起 + 旋转 360°（motion.json → coin_pop）：绕图标自身中心转，只动 position/rotation。
	coin_icon.pivot_offset = coin_icon.size * 0.5
	UiMotionAnimator.attach_coin(coin_icon)
	_coins_label = Label.new()
	_coins_label.name = "HomeCoinsLabel"
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_coins_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coins_label.add_theme_font_size_override("font_size", 24)
	_coins_label.add_theme_color_override("font_color", UiArt.COL_INK)
	_coins_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(coin_pill, _coins_label, Vector2(46, 4), Vector2(96, 40))
	_coins_roller = HomeValueRoller.attach(
		_coins_label, func(n: int) -> String: return format_count(n)
	)

	var settings := Button.new()
	settings.name = "BtnSettings"
	settings.text = I18n.t("title.settings")
	settings.focus_mode = Control.FOCUS_NONE
	settings.add_theme_font_size_override("font_size", 16)
	UiArt.set_button_icon(settings, "settings")
	UiArt.style_button(settings, "paper")
	settings.pressed.connect(hooks_callback("on_settings"))
	_place(bar, settings, Vector2(560, 12), Vector2(104, 48))
	_fit_settings_row(bar, coin_pill, settings)


func _fit_settings_row(bar: Control, coin_pill: Control, settings: Control) -> void:
	## 设置钮只有 104 宽，「设置」放得下但英文「Settings」最小宽被撑到 137 → 右缘出屏。
	## 仅当按钮右缘越出屏幕 4px 安全边时才把设置钮 + 金币胶囊整组左移，zh_CN 坐标不变（首页 golden 零差异）。
	var content_right := bar.position.x + settings.position.x + settings.size.x
	if content_right <= DESIGN_SIZE.x - 4.0:
		return
	var shift := settings.position.x + settings.size.x - bar.size.x
	settings.position.x -= shift
	coin_pill.position.x -= shift


func _build_title_plaque(content: Control) -> void:
	## 木牌标题（沿用旧标题牌契约：TitlePlaque + wood_frame_style / radius lg / 无描边）。
	var plaque := PanelContainer.new()
	plaque.name = "TitlePlaque"
	plaque.add_theme_stylebox_override("panel", UiArt.wood_frame_style(10, 1.0))
	_place(content, plaque, Vector2(222, 120), Vector2(276, 88))

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	plaque.add_child(col)

	var title_l := Label.new()
	title_l.name = "TitleMain"
	title_l.text = I18n.t("title.main")
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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


func _build_boss(content: Control) -> void:
	_boss = BossLady.new()
	_boss.name = "BossLady"
	_place(content, _boss, Vector2(158, 214), BossLady.DESIGN_SIZE)
	_boss.tapped.connect(_on_boss_tapped)

	var plate := Panel.new()
	plate.name = "BossNamePlate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", _flat(Color(UiArt.COL_INK, 0.85), 20))
	_place(content, plate, Vector2(210, 688), Vector2(196, 40))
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


func _build_bubble(content: Control) -> void:
	var bubble := Panel.new()
	bubble.name = "BossBubble"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_theme_stylebox_override(
		"panel",
		_flat(Color(UiArt.COL_PAPER_HI, 0.96), 32, Color(UiArt.COL_SHADOW, 0.12), 10, Vector2(0, 4))
	)
	_place(content, bubble, Vector2(404, 212), Vector2(280, 128))
	_bubble_label = Label.new()
	_bubble_label.name = "BossBubbleLabel"
	_bubble_label.text = I18n.t("home.bubble")
	_bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bubble_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.add_theme_font_size_override("font_size", 28)
	_bubble_label.add_theme_color_override("font_color", UiArt.COL_INK)
	_bubble_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble_label.add_theme_font_override("font", HomeTabBar.bold_font())
	_place(bubble, _bubble_label, Vector2(16, 12), Vector2(248, 104))
	_bubble_anim = UiMotionAnimator.attach_pop(bubble)
	## 3 句轮流（motion.json → bubble_rotate.period_ms，6s）：切句并复用上面的 pop 重弹。
	HomeBubbleRotator.attach(_bubble_label, _bubble_anim)


## 点老板娘：BossLady 自己播 squash/尾巴摆，气泡重新弹一下（scale 0.86→1 + fade）。
func _on_boss_tapped() -> void:
	if _bubble_anim != null and is_instance_valid(_bubble_anim):
		_bubble_anim.restart()


func _build_cta(content: Control) -> void:
	var cta := Control.new()
	cta.name = "HomeCta"
	cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(content, cta, CTA_POS, CTA_SIZE)

	var bg := UiGradientRect.new()
	bg.name = "HomeCtaGradient"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.setup(
		UiArt.COL_ACCENT_LT,
		UiArt.COL_ACCENT,
		40,
		Color(UiArt.COL_ACCENT_DK, 0.33),
		Vector2(0, 12),
		28
	)
	cta.add_child(bg)

	var start := Button.new()
	start.name = "BtnStartAdventure"
	start.text = I18n.t("title.start")
	start.focus_mode = Control.FOCUS_NONE
	start.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		start.add_theme_stylebox_override(state, _transparent_button_style(40))
	start.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	start.add_theme_color_override("font_hover_color", UiArt.COL_PAPER_HI)
	start.add_theme_color_override("font_pressed_color", Color(UiArt.COL_PAPER_HI, 0.86))
	start.add_theme_color_override("font_focus_color", UiArt.COL_PAPER_HI)
	start.add_theme_font_size_override("font_size", 40)
	start.icon = UiIcons.texture("swords", UiArt.COL_PAPER_HI)
	start.add_theme_constant_override("icon_max_width", 40)
	start.add_theme_constant_override("h_separation", 16)
	start.pressed.connect(hooks_callback("on_start"))
	cta.add_child(start)

	var tag := Panel.new()
	tag.name = "HomeStageTag"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel", _flat(Color(UiArt.COL_PAPER_HI, 0.24), 20))
	_place(cta, tag, Vector2(500, 46), Vector2(104, 40))
	_stage_tag_label = Label.new()
	_stage_tag_label.name = "HomeStageTagLabel"
	_stage_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stage_tag_label.add_theme_font_size_override("font_size", 20)
	_stage_tag_label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	_stage_tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_tag_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tag.add_child(_stage_tag_label)


func _secondary_visual(
	btn: Button, icon_name: String, icon_color: Color, label_text: String
) -> void:
	## 次按钮可见内容用子节点图画：Button.text 保留完整契约文案（供测试/无障碍）但颜色透明，
	## 避免中文摘要 / 英文长句撑破 300 宽的按钮。
	for color_key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(color_key, Color(0, 0, 0, 0))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(30, 30)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = UiIcons.texture(icon_name, icon_color)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.text = label_text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)


func _build_secondary(content: Control) -> void:
	var cont := Button.new()
	cont.name = "BtnContinueRun"
	cont.text = I18n.t("title.continue")
	cont.visible = false
	cont.focus_mode = Control.FOCUS_NONE
	cont.add_theme_stylebox_override("normal", _flat(Color(UiArt.COL_PAPER_HI, 0.9), 40))
	cont.add_theme_stylebox_override("hover", _flat(UiArt.COL_PAPER_HI, 40))
	cont.add_theme_stylebox_override("pressed", _flat(UiArt.COL_PAPER, 40))
	cont.add_theme_stylebox_override("focus", _transparent_button_style(40))
	cont.pressed.connect(hooks_callback("on_continue"))
	_place(content, cont, Vector2(48, 1158), Vector2(316, 80))
	_secondary_visual(cont, "rotate_ccw", UiArt.COL_WOOD_DK, I18n.t("title.continue"))

	var daily := Button.new()
	daily.name = "BtnDailyChallenge"
	daily.text = DailyChallenge.title()
	daily.focus_mode = Control.FOCUS_NONE
	daily.add_theme_stylebox_override("normal", _flat(Color("FFE3CC"), 40))
	daily.add_theme_stylebox_override("hover", _flat(UiArt.COL_PAPER_HI, 40))
	daily.add_theme_stylebox_override("pressed", _flat(Color(UiArt.COL_ACCENT_LT, 0.7), 40))
	daily.add_theme_stylebox_override("focus", _transparent_button_style(40))
	daily.pressed.connect(hooks_callback("on_daily"))
	_place(content, daily, Vector2(372, 1158), Vector2(300, 80))
	_secondary_visual(daily, "flame", UiArt.COL_ACCENT, DailyChallenge.title())

	_streak_badge = Panel.new()
	_streak_badge.name = "HomeStreakBadge"
	_streak_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streak_badge.add_theme_stylebox_override("panel", _flat(UiArt.COL_ACCENT, 16))
	_streak_badge.visible = false
	_place(content, _streak_badge, Vector2(590, 1148), Vector2(76, 32))
	_streak_label = Label.new()
	_streak_label.name = "HomeStreakLabel"
	_streak_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_streak_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_streak_label.add_theme_font_size_override("font_size", 18)
	_streak_label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	_streak_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streak_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_streak_badge.add_child(_streak_label)


func _build_stats(content: Control) -> void:
	var defs := [
		{"id": "wins", "caption_key": "home.stat.wins"},
		{"id": "codex", "caption_key": "home.stat.codex"},
		{"id": "deepest", "caption_key": "home.stat.deepest"},
	]
	for i in defs.size():
		var def: Dictionary = defs[i]
		var card := Panel.new()
		card.name = "HomeStatCard_%s" % str(def["id"])
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override(
			"panel",
			_flat(
				Color(UiArt.COL_PAPER_HI, 0.86), 22, Color(UiArt.COL_SHADOW, 0.10), 8, Vector2(0, 4)
			)
		)
		_place(content, card, Vector2(32.0 + 228.0 * float(i), 1282), Vector2(200, 92))
		var caption := Label.new()
		caption.name = "HomeStatCaption_%s" % str(def["id"])
		caption.text = I18n.t(str(def["caption_key"]))
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size", 19)
		caption.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(card, caption, Vector2(0, 8), Vector2(200, 28))
		var value := Label.new()
		value.name = "HomeStatValue_%s" % str(def["id"])
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.add_theme_font_size_override("font_size", 28)
		value.add_theme_color_override("font_color", UiArt.COL_INK)
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(card, value, Vector2(0, 40), Vector2(200, 40))
		match str(def["id"]):
			"wins":
				_wins_label = value
				_wins_roller = HomeValueRoller.attach(value, func(n: int) -> String: return str(n))
			"codex":
				_codex_label = value
				_codex_roller = HomeValueRoller.attach(
					value, func(n: int) -> String: return "%d / %d" % [n, _codex_total]
				)
			"deepest":
				_deepest_label = value
				_deepest_roller = HomeValueRoller.attach(
					value,
					func(n: int) -> String: return I18n.t("home.stat.deepest_value", {"n": n})
				)


func refresh_home(data: Dictionary) -> void:
	## 首页真实数据（app_shell 从 GameSave meta / 池子读）：缺字段逐项回退零值，不写死任何统计数字。
	if _level_label == null:
		return
	var level := maxi(int(data.get("level", 1)), 1)
	_level_label.text = I18n.t("home.level", {"level": level})
	var coins := int(data.get("coins", 0))
	_roll_value(_coins_roller, _coins_label, coins, format_count(coins))
	_stage_tag_label.text = I18n.t("home.stage_tag", {"n": maxi(int(data.get("stage_no", 1)), 1)})
	var wins := maxi(int(data.get("wins", 0)), 0)
	_roll_value(_wins_roller, _wins_label, wins, str(wins))
	var codex_done := maxi(int(data.get("codex_done", 0)), 0)
	_codex_total = maxi(int(data.get("codex_total", 0)), 0)
	_roll_value(_codex_roller, _codex_label, codex_done, "%d / %d" % [codex_done, _codex_total])
	var deepest := maxi(int(data.get("deepest", 0)), 0)
	var deepest_text := "—" if deepest <= 0 else I18n.t("home.stat.deepest_value", {"n": deepest})
	_roll_value(_deepest_roller, _deepest_label, deepest, deepest_text)
	var streak := maxi(int(data.get("daily_streak", 0)), 0)
	_streak_badge.visible = streak > 0
	_streak_label.text = I18n.t("home.streak_days", {"n": streak})


func _roll_value(roller: HomeValueRoller, label: Label, value: int, final_text: String) -> void:
	## 稳态先写真实值；滚动器首帧才从 0 滚到 value（滚动中/结束后刷新直接落终值）。
	label.text = final_text
	if roller != null and is_instance_valid(roller):
		roller.set_value(value, final_text)


static func format_count(value: int) -> String:
	## 数字千分位（1260 → 1,260）；负数保留符号。
	var n := absi(value)
	var digits := str(n)
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	out = digits + out
	return ("-" + out) if value < 0 else out


func hooks_callback(key: String) -> Callable:
	## 统一 hooks 调用：缺回调或空 Callable 时 no-op（直接单测 TitleScreen 不传全 hooks 也不报错）。
	return func() -> void:
		var cb: Variant = _hooks.get(key, null)
		if cb is Callable and (cb as Callable).is_valid():
			(cb as Callable).call()
