extends SceneTree

## BGM 设置截图 + 自检（真渲染）：
##   godot --path . -s scripts/capture_bgm.gd -- --out=DIR
## 截图：标题设置页 BGM 开（60%）→ 音量滑条拖到 35% → BGM 关；重启外壳后保持（关 + 35%）；
##       重新打开后进一局，局内环形菜单 → 设置卡的 BGM 开关/滑条 → 关掉。
## 全程用 MemorySaveStore 注入，不读写真实 user:// 存档目录。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const DEFAULT_OUT := "/Users/work/loaf-line-artifacts/bgm"
const APP_SHELL_SCENE := preload("res://view/app_shell.tscn")

var _out_dir := DEFAULT_OUT
var _memory: MemorySaveStore
var _bgm: Bgm
var _failures: Array = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_memory = MemorySaveStore.new()
	SaveStore.set_shared(_memory)
	Sfx.muted = true
	CaptureWindow.configure(root, Vector2i(720, 1560))
	Engine.time_scale = 0.0
	paused = true
	_bgm = Bgm.shared()
	_expect(_bgm != null, "常驻 Bgm 单例可用")
	if _bgm == null:
		_finish()
		return

	var shell: Control = await _new_shell()
	_expect(_bgm.stream != null, "启动后常驻 Bgm 已装 BGM 流")
	var as_ogg := _bgm.stream as AudioStreamOggVorbis
	_expect(as_ogg != null and as_ogg.loop, "BGM 是打开循环的 OGG Vorbis 流")
	_expect(_bgm.playing, "启动后 BGM 正在播放")
	_expect(not _bgm.stream_paused, "启动后 BGM 未暂停")
	_expect(_bgm.enabled, "默认开 BGM")
	_expect(_bgm.volume_percent == GameSave.DEFAULT_BGM_VOLUME, "默认音量 60%")
	_expect(_bgm.volume_db < -1.0, "默认 BGM 增益小于音效 0 dB")
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await _frames(2)
	await _shot(shell, "01-settings-bgm-on-60")
	var _slider_frame := _find_first(shell, "BgmVolumeSlider") as HSlider
	var value_label := shell.find_child("BgmVolumeValue", true, false) as Label
	_expect(value_label != null and value_label.text == "60%", "设置页显示 60%")

	## 音量滑条拖到 35%：即时生效 + 落盘 + 数值跟着变
	if _slider_frame != null:
		_slider_frame.value = 35.0
	await _frames(2)
	_expect(_bgm.volume_percent == 35, "滑条改到 35% 即时生效")
	_expect(int(GameSave.new().bgm_volume()) == 35, "音量 35 落盘")
	_expect(value_label != null and value_label.text == "35%", "数值标签跟着变 35%")
	_expect(is_equal_approx(_bgm.volume_db, Bgm.percent_to_db(35)), "增益跟着变 35%")
	await _shot(shell, "02-settings-bgm-volume-35")

	## BGM 关：按钮切到「关」选中态，Bgm 立即静音并落盘
	(shell.find_child("BtnBgmOff", true, false) as Button).pressed.emit()
	await _frames(2)
	_expect(not _bgm.enabled, "点关 BGM 即时生效")
	_expect(_bgm.volume_db == Bgm.SILENT_DB, "关 BGM 即静音")
	_expect(not GameSave.new().bgm_enabled(), "BGM 关落盘")
	await _shot(shell, "03-settings-bgm-off")
	shell.queue_free()
	await _frames(2)

	## 重启外壳：存档里「关 + 35%」保持，设置页回填同样的状态
	var shell2: Control = await _new_shell()
	_expect(not _bgm.enabled, "重启后 BGM 关保持")
	_expect(_bgm.volume_percent == 35, "重启后音量 35 保持")
	(shell2.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await _frames(2)
	var slider2 := shell2.find_child("BgmVolumeSlider", true, false) as HSlider
	var label2 := shell2.find_child("BgmVolumeValue", true, false) as Label
	_expect(slider2 != null and int(slider2.value) == 35, "重启后滑条回填 35")
	_expect(label2 != null and label2.text == "35%", "重启后数值显示 35%")
	var off_btn2 := shell2.find_child("BtnBgmOff", true, false) as Button
	_expect(
		off_btn2.get_theme_stylebox("normal") == UiArt.button_styles("primary")["normal"],
		"重启后 BGM 关处于选中态"
	)
	await _shot(shell2, "04-settings-bgm-persisted-after-restart")

	## 打开 BGM（保持 35%），返回标题 → 选带队人 → 进一局（跨场景不重头播）
	(shell2.find_child("BtnBgmOn", true, false) as Button).pressed.emit()
	await _frames(1)
	_expect(_bgm.enabled and _bgm.volume_percent == 35, "重新打开保持 35%")
	(shell2.find_child("BtnSettingsBack", true, false) as Button).pressed.emit()
	await _frames(2)
	(shell2.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await _frames(2)
	var card := shell2.find_child("LeaderCard_warm_pad_keeper", true, false) as Control
	if card != null:
		card.gui_input.emit(_fake_click())
	await _frames(2)
	(shell2.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await _frames(2)
	var stage_card := shell2.find_child("StageCard_stage_1", true, false) as Control
	if stage_card != null:
		stage_card.gui_input.emit(_fake_click())
	await _frames(1)
	(shell2.find_child("BtnStageGo", true, false) as Button).pressed.emit()
	await _frames(3)
	_expect(shell2.is_in_run(), "已进入一局")
	_expect(_bgm.enabled and _bgm.volume_percent == 35, "跨场景（标题→带队人→局内）BGM 设置保持")
	_expect(_bgm.stream != null, "跨场景后 BGM 流还在（常驻不重头播）")
	var demo: Node = shell2.find_child("RunDemo", true, false)
	_expect(demo != null, "run_demo 已挂载")

	## 局内环形菜单 → 设置卡：BGM 开关 + 音量滑条
	(shell2.find_child("BtnTopMenu", true, false) as Button).pressed.emit()
	await _frames(2)
	(shell2.find_child("TopMenuItem_settings", true, false) as Button).pressed.emit()
	await _frames(2)
	var ring_bgm := shell2.find_child("BtnSettingsBgm", true, false) as Button
	var ring_slider := shell2.find_child("BgmVolumeSlider", true, false) as HSlider
	var ring_value := shell2.find_child("BgmVolumeValue", true, false) as Label
	_expect(ring_bgm != null and ring_bgm.text.begins_with("音乐"), "环形菜单设置卡有音乐开关")
	_expect(ring_slider != null and int(ring_slider.value) == 35, "环形菜单滑条回填 35")
	_expect(ring_value != null and ring_value.text == "35%", "环形菜单显示 35%")
	if ring_slider != null:
		ring_slider.value = 48.0
	await _frames(2)
	_expect(_bgm.volume_percent == 48, "环形菜单滑条改 48% 即时生效")
	await _shot(shell2, "05-ring-menu-settings-bgm-on-48")
	if ring_bgm != null:
		ring_bgm.pressed.emit()
	await _frames(2)
	_expect(not _bgm.enabled, "环形菜单关 BGM 即时生效")
	_expect(ring_bgm != null and ring_bgm.text == "音乐：关", "环形菜单按钮文案变「音乐：关」")
	await _shot(shell2, "06-ring-menu-settings-bgm-off")
	shell2.queue_free()
	await _frames(2)
	_finish()


func _new_shell() -> Control:
	var shell: Control = APP_SHELL_SCENE.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await _frames(2)
	return shell


func _find_first(node: Node, name_part: String) -> Node:
	## 按节点名后缀/包含在整棵子树里找第一个（BgmVolumeSlider 只有一个）。
	for child in node.get_children():
		if str(child.name) == name_part:
			return child
		var found := _find_first(child, name_part)
		if found != null:
			return found
	return null


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(10, 10)
	return ev


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(control: Control, name: String) -> void:
	await _frames(8)
	var img: Image = control.get_viewport().get_texture().get_image()
	if img == null:
		_failures.append("screenshot failed: %s" % name)
		return
	var path := "%s/%s.png" % [_out_dir, name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _expect(cond: bool, message: String) -> void:
	if not cond:
		_failures.append(message)
		print("FAIL: ", message)
	else:
		print("ok: ", message)


func _finish() -> void:
	if _failures.is_empty():
		print("bgm capture: ALL OK")
		quit(0)
	else:
		print("bgm capture: ", _failures.size(), " failures")
		quit(1)
