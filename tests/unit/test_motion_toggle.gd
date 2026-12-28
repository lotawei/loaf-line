extends GutTest

## 设置页「动效」开关（队列 `motion-toggle`）：关闭界面动效（复用 `UiMotion.enabled`）。
## ① GameSave settings 加 `motion`（默认 true；老存档缺字段/坏值回落 true；set 落盘）；
## ② 设置页卡片多一行 MotionToggle（label settings.motion + BtnMotionOn/BtnMotionOff），
##    按关 → UiMotion.enabled=false 且存档 motion=false；按开 → true；refresh 按存档回填；
## ③ app_shell 启动 `_load_saved_settings` 应用 settings.motion 到 UiMotion.enabled；
## ④ 双表 settings.motion（zh 动效 / en Motion，无 CJK 残留）；
## ⑤ UiMotion.enabled=false 时首页数值滚动直接落终值停手。

const APP_SHELL := preload("res://view/app_shell.tscn")
const GAME_SAVE_SRC := "res://platform/game_save.gd"
const GAME_SAVE_SETTINGS_SRC := "res://platform/game_save_settings.gd"


func before_each() -> void:
	UiMotion.enabled = true
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	UiMotion.enabled = true
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()


func _open_settings() -> Node:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	return shell


func _bg(btn: Button) -> Color:
	var sb := btn.get_theme_stylebox("normal") as StyleBoxFlat
	return sb.bg_color if sb != null else Color(0, 0, 0, 0)


func test_game_save_motion_defaults_and_roundtrip() -> void:
	var save := GameSave.new()
	assert_eq(GameSave.DEFAULT_SETTINGS.get("motion", null), true, "默认设置表含 motion=true")
	assert_true(save.motion_enabled(), "默认开启动效")
	assert_eq(save.load_settings().get("motion", null), true, "load_settings 返回 motion 键")
	save.set_motion_enabled(false)
	assert_false(save.motion_enabled(), "set_motion_enabled(false) 落盘")
	assert_eq(save.load_settings().get("motion", null), false)
	save.set_motion_enabled(true)
	assert_true(save.motion_enabled())


func test_game_save_motion_legacy_and_bad_values_fall_back_true() -> void:
	var store := MemorySaveStore.new()
	SaveStore.set_shared(store)
	store.save("settings", {"sfx_muted": true})
	assert_true(GameSave.new().motion_enabled(), "老存档无 motion 字段回落 true")
	store.save("settings", {"motion": "no"})
	assert_true(GameSave.new().motion_enabled(), "非 bool 坏值回落 true")
	store.save("settings", {"motion": false})
	assert_false(GameSave.new().motion_enabled(), "显式 false 生效")


func test_game_save_motion_delegates_and_public_method_budget() -> void:
	var save_src := FileAccess.get_file_as_string(GAME_SAVE_SRC)
	var settings_src := FileAccess.get_file_as_string(GAME_SAVE_SETTINGS_SRC)
	assert_true(save_src.find("func motion_enabled() -> bool:") >= 0, "GameSave.motion_enabled 薄委托")
	assert_true(
		save_src.find("func set_motion_enabled(enabled: bool) -> void:") >= 0,
		"GameSave.set_motion_enabled 薄委托"
	)
	assert_true(
		settings_src.find("static func motion_enabled(host: Variant) -> bool:") >= 0,
		"GameSaveSettings.motion_enabled"
	)
	assert_true(
		(
			settings_src.find(
				"static func set_motion_enabled(host: Variant, enabled: bool) -> void:"
			)
			>= 0
		),
		"GameSaveSettings.set_motion_enabled"
	)
	var public_count := 0
	for line in save_src.split("\n"):
		if str(line).begins_with("func ") and not str(line).begins_with("func _"):
			public_count += 1
	assert_true(public_count <= 40, "GameSave public 方法数 ≤40（实际 %d）" % public_count)


func test_settings_screen_motion_row_toggles_and_persists() -> void:
	var shell := await _open_settings()
	assert_true(shell.is_on_settings())
	var toggle := shell.find_child("MotionToggle", true, false) as HBoxContainer
	assert_not_null(toggle, "设置卡片含 MotionToggle 行")
	var on_btn := shell.find_child("BtnMotionOn", true, false) as Button
	var off_btn := shell.find_child("BtnMotionOff", true, false) as Button
	assert_not_null(on_btn, "BtnMotionOn")
	assert_not_null(off_btn, "BtnMotionOff")
	if toggle == null or on_btn == null or off_btn == null:
		return
	assert_eq(toggle.get_child_count(), 2, "开关行 = 开/关两枚胶囊")
	assert_eq(toggle.get_child(0), on_btn)
	assert_eq(toggle.get_child(1), off_btn)
	var label := toggle.get_parent().get_child(0) as Label
	assert_not_null(label)
	assert_eq(label.text, "动效", "行标签走 settings.motion（zh）")
	assert_true(UiMotion.enabled, "打开设置页默认动效开")
	assert_eq(_bg(on_btn), UiArt.COL_ACCENT, "开按钮选中 = 焦糖橙")
	off_btn.pressed.emit()
	assert_false(UiMotion.enabled, "按关 → 停用界面动效")
	assert_false(GameSave.new().motion_enabled(), "按关 → 存档 motion=false")
	assert_eq(_bg(off_btn), UiArt.COL_ACCENT, "关按钮选中 = 焦糖橙")
	assert_eq(_bg(on_btn), Color(UiArt.COL_PAPER_MID, 0.86), "开按钮回到纸中调")
	on_btn.pressed.emit()
	assert_true(UiMotion.enabled, "按开 → 恢复界面动效")
	assert_true(GameSave.new().motion_enabled(), "按开 → 存档 motion=true")


func test_settings_refresh_applies_saved_motion_and_pill_state() -> void:
	var save := GameSave.new()
	save.set_motion_enabled(false)
	UiMotion.enabled = true
	var shell := await _open_settings()
	assert_false(UiMotion.enabled, "打开设置页按存档回填 UiMotion.enabled=false")
	var on_btn := shell.find_child("BtnMotionOn", true, false) as Button
	var off_btn := shell.find_child("BtnMotionOff", true, false) as Button
	if on_btn == null or off_btn == null:
		fail_test("缺 BtnMotionOn/BtnMotionOff")
		return
	assert_eq(_bg(off_btn), UiArt.COL_ACCENT, "存档关 → 关按钮高亮")
	assert_eq(_bg(on_btn), Color(UiArt.COL_PAPER_MID, 0.86), "存档关 → 开按钮纸中调")


func test_motion_label_i18n_en_us_no_cjk() -> void:
	I18n.set_locale("en_US")
	var en := I18n.t("settings.motion")
	assert_eq(en, "Motion")
	for i in en.length():
		var code := en.unicode_at(i)
		assert_false(code >= 0x4E00 and code <= 0x9FFF, "en_US settings.motion 不含中文")
	I18n.set_locale("zh_CN")
	assert_eq(I18n.t("settings.motion"), "动效")


func test_app_shell_boot_applies_saved_motion_setting() -> void:
	GameSave.new().set_motion_enabled(false)
	UiMotion.enabled = true
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	assert_false(UiMotion.enabled, "外壳启动应用存档 motion=false → UiMotion.enabled=false")
	shell.queue_free()
	await get_tree().process_frame
	SaveStore.set_shared(MemorySaveStore.new())
	UiMotion.enabled = true
	var shell2: Node = APP_SHELL.instantiate()
	add_child_autofree(shell2)
	await get_tree().process_frame
	assert_true(UiMotion.enabled, "新存档默认 true → 启动保持动效开启")


func test_value_roller_settles_immediately_when_motion_disabled() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var label := Label.new()
	host.add_child(label)
	var roller := HomeValueRoller.attach(label, Callable(HomeValueRoller, "format_count"))
	roller.set_value(1260, "1,260")
	UiMotion.enabled = false
	roller._process(0.016)
	assert_true(roller.is_done(), "动效关闭：数值滚动直接结束")
	assert_eq(label.text, "1,260", "动效关闭：立刻显示真实值")
	assert_false(roller.is_processing(), "动效关闭：停 process")
