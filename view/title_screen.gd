class_name TitleScreen
extends RefCounted

## 首页（设计稿 docs/design/ui-redesign/home.png / home-codex-redesign.md §2）：
## TopBar（头像+等级 / 金币胶囊 / 设置）+ 老板娘·阿橘（BossLady 自绘）+ 气泡 + 名牌 +
## 主 CTA「开始冒险」+ 次按钮行（继续上一局 / 今日挑战 + 连签天数）+ 三格数据条 + HomeTabBar。
## 文案全部走 I18n key；数值由 app_shell 的 refresh_home(data) 填真实存档数据。
## 老流程节点名保持：TitleMain / TitleSub / TitlePlaque / BtnStartAdventure / BtnSettings /
## BtnCollection（由 HomeTabBar 的图鉴 tab 承载）/ BtnDailyChallenge / BtnContinueRun。
## 块构建与静态样式真值在 view/title_screen_parts.gd（TitleScreenParts），本文件保留同名薄委托。

const DESIGN_SIZE := TitleScreenParts.DESIGN_SIZE
const CTA_POS := TitleScreenParts.CTA_POS
const CTA_SIZE := TitleScreenParts.CTA_SIZE

var _root: Control
var _hooks: Dictionary = {}
var _tab_bar: HomeTabBar
var _boss: BossLady
var _level_label: Label
var _coins_label: Label
var _coin_pill: Control
var _top_bar: Control
var _profile_pill: Control
var _top_right: Control
var _settings_btn: Control
var _title_badge: Panel
var _title_badge_label: Label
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
	return TitleScreenParts.flat(fill, radius, shadow_color, shadow_size, shadow_offset)


static func _transparent_button_style(radius: int) -> StyleBoxFlat:
	return TitleScreenParts.transparent_button_style(radius)


func _place(parent: Control, node: Control, pos: Vector2, node_size: Vector2) -> void:
	TitleScreenParts.place(parent, node, pos, node_size)


func _build_top_bar(content: Control) -> void:
	TitleScreenParts.build_top_bar(self, content)


func _layout_top_bar() -> void:
	TitleScreenParts.layout_top_bar(self)


func _build_title_plaque(content: Control) -> void:
	TitleScreenParts.build_title_plaque(content)


func _build_boss(content: Control) -> void:
	TitleScreenParts.build_boss(self, content)


func _build_bubble(content: Control) -> void:
	TitleScreenParts.build_bubble(self, content)


## 点老板娘：BossLady 自己播 squash/尾巴摆，气泡重新弹一下（scale 0.86→1 + fade）。
func _on_boss_tapped() -> void:
	if _bubble_anim != null and is_instance_valid(_bubble_anim):
		_bubble_anim.restart()


func _build_cta(content: Control) -> void:
	TitleScreenParts.build_cta(self, content)


func _secondary_visual(
	btn: Button, icon_name: String, icon_color: Color, label_text: String
) -> void:
	TitleScreenParts.secondary_visual(btn, icon_name, icon_color, label_text)


func _build_secondary(content: Control) -> void:
	TitleScreenParts.build_secondary(self, content)


func _build_stats(content: Control) -> void:
	TitleScreenParts.build_stats(self, content)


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
	## 等级 / 金币文案变了要按新文字宽重排顶栏（胶囊量宽自动伸缩、右侧组仍贴右），再摆称号胶囊。
	_layout_top_bar()
	TitleScreenBadge.refresh(self, data)


func _roll_value(roller: HomeValueRoller, label: Label, value: int, final_text: String) -> void:
	## 稳态先写真实值；滚动器首帧才从 0 滚到 value（滚动中/结束后刷新直接落终值）。
	label.text = final_text
	if roller != null and is_instance_valid(roller):
		roller.set_value(value, final_text)


static func format_count(value: int) -> String:
	## 数字千分位（1260 → 1,260）；负数保留符号。实现共用 HomeValueRoller.format_count。
	return HomeValueRoller.format_count(value)


func hooks_callback(key: String) -> Callable:
	## 统一 hooks 调用：缺回调或空 Callable 时 no-op（直接单测 TitleScreen 不传全 hooks 也不报错）。
	return func() -> void:
		var cb: Variant = _hooks.get(key, null)
		if cb is Callable and (cb as Callable).is_valid():
			(cb as Callable).call()
