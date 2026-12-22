extends GutTest

## 首页同风格设置页 + 预热协程离开场景树保护：
## ① `_prewarm_run_assets()` 在外壳被切走（标题页点图鉴/切路由）后必须停手，不再 await 空 tree。
## ② 设置页 = 森林底图 + 暖纸洗色 + 纸卡 + 焦糖橙胶囊开关 + 首页同款渐变主按钮；
##    行为/节点名/双语布局契约保持不变。

const APP_SHELL := preload("res://view/app_shell.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func _open_settings() -> Node:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	return shell


func _style_bg(btn: Button, state: String = "normal") -> Color:
	var sb := btn.get_theme_stylebox(state) as StyleBoxFlat
	return sb.bg_color if sb != null else Color(0, 0, 0, 0)


func test_prewarm_alive_guard_is_false_when_shell_leaves_tree() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child(shell)
	await get_tree().process_frame
	assert_true(shell._prewarm_alive(), "挂在树上的外壳允许继续预热")
	remove_child(shell)
	assert_false(shell._prewarm_alive(), "离开场景树（切路由）后预热协程必须停手")
	shell.free()


func test_prewarm_run_assets_noop_when_detached() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child(shell)
	await get_tree().process_frame
	remove_child(shell)
	shell.prewarm_done = false
	shell._prewarm_run_assets()
	await get_tree().process_frame
	assert_false(shell.prewarm_done, "被切走的已分离外壳不继续预热/不建 run_demo")
	shell.free()


func test_settings_uses_home_style_scrim_canvas_and_card() -> void:
	var shell := await _open_settings()
	assert_true(shell.is_on_settings())
	var scrim := shell.find_child("SettingsScrim", true, false) as ColorRect
	assert_not_null(scrim, "设置页用首页同款暖纸洗色层")
	assert_eq(scrim.color, Color(UiArt.COL_PAPER, 0.68))
	assert_not_null(shell.find_child("SettingsCanvas", true, false) as LogicalCanvas, "逻辑画布安全区")
	var title := shell.find_child("SettingsTitle", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, I18n.t("settings.title"))
	assert_eq(title.get_theme_font_size("font_size"), 56, "大号粗标题（与图鉴页同一层级）")
	var card := shell.find_child("SettingsCard", true, false) as PanelContainer
	assert_not_null(card, "纸卡容器")
	var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb)
	assert_eq(sb.border_width_left, 0, "无描边")
	assert_eq(sb.corner_radius_top_left, SettingsScreen.CARD_RADIUS)
	assert_eq(sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "高光纸底")
	assert_true(sb.shadow_size > 0, "柔和投影")


func test_settings_pill_toggles_reflect_state_and_are_borderless() -> void:
	var was_muted := Sfx.muted
	Sfx.muted = false
	var shell := await _open_settings()
	var on_btn := shell.find_child("BtnSfxOn", true, false) as Button
	var off_btn := shell.find_child("BtnSfxOff", true, false) as Button
	assert_not_null(on_btn)
	assert_not_null(off_btn)
	assert_eq(_style_bg(on_btn), UiArt.COL_ACCENT, "选中开 = 焦糖橙实心")
	assert_eq(_style_bg(off_btn), Color(UiArt.COL_PAPER_MID, 0.86), "未选关 = 纸中调")
	var on_sb := on_btn.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(on_sb.border_width_top, 0, "胶囊无描边")
	assert_eq(on_sb.corner_radius_top_left, SettingsScreen.PILL_RADIUS)
	off_btn.pressed.emit()
	await get_tree().process_frame
	assert_true(Sfx.muted)
	assert_eq(_style_bg(on_btn), Color(UiArt.COL_PAPER_MID, 0.86), "关音效后开变未选")
	assert_eq(_style_bg(off_btn), UiArt.COL_ACCENT, "关变选中橙")
	on_btn.pressed.emit()
	await get_tree().process_frame
	assert_false(Sfx.muted)
	Sfx.muted = was_muted


func test_settings_back_cta_and_slider_are_themed() -> void:
	var shell := await _open_settings()
	var cta := shell.find_child("SettingsBackCta", true, false) as Control
	assert_not_null(cta, "底部返回走首页同款 CTA 容器")
	assert_not_null(cta.find_child("SettingsBackGradient", true, false) as UiGradientRect)
	var back := shell.find_child("BtnSettingsBack", true, false) as Button
	assert_eq(back.text, I18n.t("settings.back"))
	var slider := shell.find_child("BgmVolumeSlider", true, false) as HSlider
	assert_not_null(slider)
	var track := slider.get_theme_stylebox("slider") as StyleBoxFlat
	assert_not_null(track, "滑条自定义轨道样式")
	assert_eq(track.bg_color, Color(UiArt.COL_PAPER_MID, 0.88))
	var fill := slider.get_theme_stylebox("grabber_area") as StyleBoxFlat
	assert_not_null(fill)
	assert_eq(fill.bg_color, UiArt.COL_ACCENT, "已填段焦糖橙")
	assert_not_null(slider.get_theme_icon("grabber"), "程序化圆形滑块存在")
	var card := shell.find_child("SettingsCard", true, false) as Control
	var card_rect := card.get_global_rect()
	var cta_rect := cta.get_global_rect()
	assert_true(card_rect.size.y > 300.0, "卡片按内容撑高（%.1f）" % card_rect.size.y)
	assert_true(card_rect.end.y <= cta_rect.position.y + 1.0, "纸卡不压底部返回按钮")


func test_settings_language_row_uses_same_pills() -> void:
	GameSave.new().set_locale("zh_CN")
	var shell := await _open_settings()
	var zh_btn := shell.find_child("BtnLocale_zh_CN", true, false) as Button
	var en_btn := shell.find_child("BtnLocale_en_US", true, false) as Button
	assert_not_null(zh_btn)
	assert_not_null(en_btn)
	assert_eq(_style_bg(zh_btn), UiArt.COL_ACCENT, "当前语言胶囊选中橙")
	assert_eq(_style_bg(en_btn), Color(UiArt.COL_PAPER_MID, 0.86))
	assert_true(zh_btn.size.x >= SettingsScreen.LOCALE_BUTTON_MIN_WIDTH - 0.5)
	assert_true(zh_btn.size.y >= SettingsScreen.TOGGLE_BUTTON_SIZE.y - 0.5)
