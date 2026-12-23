extends GutTest

## top-menu-extract：TopMenu 的设置面板 / 开关文案块拆到 TopMenuSettings 后的行为契约。
## 只验证原样搬迁（节点名 / 开关文案 / 开关与音量持久化 / 触觉读 host._demo._shell / 薄委托同源 / 源码红线）。

var _bgm: Bgm


class FakeShell:
	var haptic_enabled: bool = true


class FakeDemo:
	extends Node
	var _shell: FakeShell = null


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	_bgm = Bgm.shared()
	assert_not_null(_bgm, "常驻 Bgm 单例应可用")
	_bgm.reload_settings()
	Sfx.muted = false


func after_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	if _bgm != null and is_instance_valid(_bgm):
		_bgm.reload_settings()
	Sfx.muted = false


func _build_menu(demo: Node = null) -> TopMenu:
	var host := Control.new()
	add_child_autofree(host)
	var menu := TopMenu.new()
	if demo != null:
		menu.setup(demo)
	menu.build(host)
	return menu


func _fake_demo() -> FakeDemo:
	var demo := FakeDemo.new()
	demo.name = "FakeTopMenuDemo"
	demo._shell = FakeShell.new()
	add_child_autofree(demo)
	return demo


func test_build_settings_writes_the_same_settings_nodes() -> void:
	var menu := _build_menu()
	var root := menu.get_mask().get_parent() as Control
	assert_not_null(root)
	var layer := root.find_child("TopMenuSettings", true, false) as CenterContainer
	assert_not_null(layer, "设置层 TopMenuSettings 存在")
	assert_false(layer.visible, "起始隐藏")
	var card := layer.find_child("SettingsCard", true, false) as PanelContainer
	assert_not_null(card)
	assert_eq(card.custom_minimum_size, Vector2(440, 0))
	var body := card.find_child("SettingsBody", true, false) as VBoxContainer
	assert_not_null(body)
	var sound := body.find_child("BtnSettingsSound", true, false) as Button
	var bgm_btn := body.find_child("BtnSettingsBgm", true, false) as Button
	var haptic := body.find_child("BtnSettingsHaptics", true, false) as Button
	var close_btn := body.find_child("BtnSettingsClose", true, false) as Button
	var row := body.find_child("TopMenuBgmVolumeRow", true, false) as Control
	var slider := row.find_child("BgmVolumeSlider", true, false) as HSlider
	var value := row.find_child("BgmVolumeValue", true, false) as Label
	assert_not_null(sound)
	assert_not_null(bgm_btn)
	assert_not_null(haptic)
	assert_not_null(close_btn)
	assert_not_null(slider)
	assert_not_null(value)
	assert_eq(sound.text, TopMenuSettings.toggle_text("settings.sfx", not Sfx.muted))
	assert_eq(bgm_btn.text, TopMenuSettings.toggle_text("settings.bgm", _bgm.enabled))
	assert_eq(
		haptic.text,
		TopMenuSettings.toggle_text("settings.haptic", TopMenuSettings.haptics_on(menu))
	)
	assert_eq(close_btn.text, I18n.t("top_menu.close"))
	assert_eq(int(slider.value), _bgm.volume_percent, "滑条回填当前音量")
	assert_eq(value.text, "%d%%" % _bgm.volume_percent)
	assert_true(sound.pressed.is_connected(menu._on_toggle_sound), "音效开关接 top_menu 委托")
	assert_true(bgm_btn.pressed.is_connected(menu._on_toggle_bgm), "音乐开关接 top_menu 委托")
	assert_true(haptic.pressed.is_connected(menu._on_toggle_haptics), "触觉开关接 top_menu 委托")
	assert_true(slider.value_changed.is_connected(menu._on_bgm_volume_changed), "滑条接音量回调")
	assert_true(close_btn.pressed.is_connected(menu.close), "关闭钮接 close")


func test_toggle_copy_matches_i18n_template() -> void:
	assert_eq(
		TopMenuSettings.toggle_text("settings.sfx", true),
		I18n.t("top_menu.toggle", {"label": I18n.t("settings.sfx"), "state": I18n.t("settings.on")})
	)
	assert_eq(
		TopMenuSettings.toggle_text("settings.sfx", false),
		I18n.t(
			"top_menu.toggle", {"label": I18n.t("settings.sfx"), "state": I18n.t("settings.off")}
		)
	)
	assert_eq(
		TopMenuSettings.sound_text(), TopMenuSettings.toggle_text("settings.sfx", not Sfx.muted)
	)
	assert_eq(TopMenuSettings.bgm_text(), TopMenuSettings.toggle_text("settings.bgm", _bgm.enabled))


func test_toggle_sound_persists_and_updates_text() -> void:
	var menu := _build_menu()
	var root := menu.get_mask().get_parent() as Control
	var sound := root.find_child("BtnSettingsSound", true, false) as Button
	assert_false(Sfx.muted)
	sound.pressed.emit()
	assert_true(Sfx.muted, "音效开关切静音")
	assert_true(GameSave.new().sfx_muted(), "静音落盘")
	assert_eq(sound.text, TopMenuSettings.toggle_text("settings.sfx", false))
	sound.pressed.emit()
	assert_false(Sfx.muted)
	assert_false(GameSave.new().sfx_muted())
	assert_eq(sound.text, TopMenuSettings.toggle_text("settings.sfx", true))


func test_toggle_bgm_and_volume_persist() -> void:
	var menu := _build_menu()
	var root := menu.get_mask().get_parent() as Control
	var bgm_btn := root.find_child("BtnSettingsBgm", true, false) as Button
	var slider := root.find_child("BgmVolumeSlider", true, false) as HSlider
	var value := root.find_child("BgmVolumeValue", true, false) as Label
	assert_true(_bgm.enabled)
	bgm_btn.pressed.emit()
	assert_false(_bgm.enabled, "音乐开关可关")
	assert_false(GameSave.new().bgm_enabled(), "音乐开关落盘")
	assert_eq(bgm_btn.text, TopMenuSettings.toggle_text("settings.bgm", false))
	bgm_btn.pressed.emit()
	assert_true(_bgm.enabled)
	assert_true(GameSave.new().bgm_enabled())
	slider.value = 48.0
	assert_eq(_bgm.volume_percent, 48, "滑条即时生效")
	assert_eq(GameSave.new().bgm_volume(), 48, "音量落盘")
	assert_eq(value.text, "48%", "百分比文案同步")


func test_toggle_haptics_reads_demo_shell_and_persists() -> void:
	var demo := _fake_demo()
	demo._shell.haptic_enabled = true
	var menu := _build_menu(demo)
	var root := menu.get_mask().get_parent() as Control
	var haptic := root.find_child("BtnSettingsHaptics", true, false) as Button
	assert_true(menu._haptics_on(), "有 demo 时读 demo._shell.haptic_enabled")
	assert_eq(haptic.text, TopMenuSettings.toggle_text("settings.haptic", true))
	haptic.pressed.emit()
	assert_false(demo._shell.haptic_enabled, "写回 demo._shell")
	assert_false(GameSave.new().haptics_enabled(), "触觉开关落盘")
	assert_eq(haptic.text, TopMenuSettings.toggle_text("settings.haptic", false))
	haptic.pressed.emit()
	assert_true(demo._shell.haptic_enabled)
	assert_true(GameSave.new().haptics_enabled())
	## 没有 demo 时回落到存档
	var plain := _build_menu()
	assert_eq(TopMenuSettings.haptics_on(plain), GameSave.new().haptics_enabled())


func test_refresh_settings_syncs_with_current_values() -> void:
	var demo := _fake_demo()
	demo._shell.haptic_enabled = false
	var menu := _build_menu(demo)
	var root := menu.get_mask().get_parent() as Control
	var sound := root.find_child("BtnSettingsSound", true, false) as Button
	var bgm_btn := root.find_child("BtnSettingsBgm", true, false) as Button
	var haptic := root.find_child("BtnSettingsHaptics", true, false) as Button
	var slider := root.find_child("BgmVolumeSlider", true, false) as HSlider
	var value := root.find_child("BgmVolumeValue", true, false) as Label
	## 外部把真实值改掉，再打开设置卡应当同步
	Sfx.muted = true
	_bgm.set_enabled(false)
	_bgm.set_volume_percent(35)
	menu._on_option_pressed("settings")
	assert_true(menu.is_settings_open(), "设置卡已打开")
	var layer := root.find_child("TopMenuSettings", true, false) as Control
	assert_true(layer.visible)
	assert_eq(sound.text, TopMenuSettings.toggle_text("settings.sfx", false))
	assert_eq(bgm_btn.text, TopMenuSettings.toggle_text("settings.bgm", false))
	assert_eq(haptic.text, TopMenuSettings.toggle_text("settings.haptic", false))
	assert_eq(int(slider.value), 35, "滑条对齐真实音量")
	assert_eq(value.text, "35%")
	menu.close()
	assert_false(menu.is_settings_open())


func test_delegates_match_helper_and_source_contract() -> void:
	var demo := _fake_demo()
	demo._shell.haptic_enabled = true
	var menu := _build_menu(demo)
	assert_eq(
		menu._toggle_text("settings.sfx", true), TopMenuSettings.toggle_text("settings.sfx", true)
	)
	assert_eq(menu._sound_text(), TopMenuSettings.sound_text())
	assert_eq(menu._bgm_text(), TopMenuSettings.bgm_text())
	assert_eq(menu._haptics_on(), TopMenuSettings.haptics_on(menu))
	assert_eq(menu._haptic_text(), TopMenuSettings.haptic_text(menu))
	var menu_src := FileAccess.get_file_as_string("res://view/top_menu.gd")
	var helper_src := FileAccess.get_file_as_string("res://view/top_menu_settings.gd")
	assert_true(menu_src.contains("TopMenuSettings.build_settings(self)"), "build_settings 走薄委托")
	assert_true(
		menu_src.contains("TopMenuSettings.refresh_settings(self)"), "refresh_settings 走薄委托"
	)
	assert_true(menu_src.contains("TopMenuSettings.on_toggle_sound(self)"), "音效回调走薄委托")
	assert_true(menu_src.contains("TopMenuSettings.on_toggle_bgm(self)"), "音乐回调走薄委托")
	assert_true(menu_src.contains("TopMenuSettings.on_bgm_volume_changed(self, value)"), "音量回调走薄委托")
	assert_true(menu_src.contains("TopMenuSettings.on_toggle_haptics(self)"), "触觉回调走薄委托")
	assert_true(helper_src.contains("class_name TopMenuSettings"), "helper 声明 class_name")
	assert_false(helper_src.contains("extends TopMenu"), "helper 不反向引用 TopMenu")
	assert_false(helper_src.contains("as TopMenu"), "helper 不反向引用 TopMenu")
	assert_false(helper_src.contains(": TopMenu"), "helper 不反向引用 TopMenu")
	var lines := menu_src.split("\n")
	while lines.size() > 0 and (lines[lines.size() - 1] == "" or lines[lines.size() - 1] == "\n"):
		lines.remove_at(lines.size() - 1)
	assert_true(lines.size() <= 470, "top_menu.gd ≤470 行（实际 %d）" % lines.size())
