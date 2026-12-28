extends GutTest

## 背景音乐（BGM）：设置默认值 / 持久化 / 旧存档缺字段安全默认；常驻 Bgm 能加载循环 ogg、
## 缺文件静默兜底；标题设置页与局内环形菜单都有 BGM 开关 + 音量滑条，改动即时生效并落盘。

const APP_SHELL := preload("res://view/app_shell.tscn")
const RUN_DEMO := preload("res://view/run_demo.tscn")

var _bgm: Bgm


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	_bgm = Bgm.shared()
	assert_not_null(_bgm, "常驻 Bgm 单例应可用")
	## 分场景曲可能被别的用例切走：每个用例从默认曲「午后草垫」起，断言稳定。
	_bgm.set_track(Bgm.TRACK_MEADOW, false)
	_bgm.reload_settings()


func after_each() -> void:
	if _bgm != null and is_instance_valid(_bgm):
		_bgm.set_track(Bgm.TRACK_MEADOW, false)
		_bgm.reload_settings()


func test_bgm_settings_defaults_persist_and_old_save_falls_back() -> void:
	var store := MemorySaveStore.new()
	var game_save := GameSave.new(store)
	var defaults := game_save.load_settings()
	assert_true(bool(defaults.get("bgm_enabled", false)), "默认开 BGM")
	assert_eq(int(defaults.get("bgm_volume", 0)), GameSave.DEFAULT_BGM_VOLUME, "默认音量 60%")
	assert_true(GameSave.DEFAULT_BGM_VOLUME < 100, "默认音量比音效 0 dB / 100% 小")
	## 旧存档只有音效 / 震动两个字段：bgm 字段缺省落默认，旧值不丢
	store.save("settings", {"sfx_muted": true, "haptics": false})
	var old_loaded := game_save.load_settings()
	assert_true(bool(old_loaded.get("sfx_muted", false)), "旧字段保留")
	assert_false(bool(old_loaded.get("haptics", true)), "旧字段保留")
	assert_true(bool(old_loaded.get("bgm_enabled", false)), "旧存档缺 bgm_enabled → 默认开")
	assert_eq(
		int(old_loaded.get("bgm_volume", 0)), GameSave.DEFAULT_BGM_VOLUME, "旧存档缺 bgm_volume → 默认 60"
	)
	## save_settings 只写旧字段时，bgm 字段也按默认补齐落盘
	assert_eq(game_save.save_settings({"sfx_muted": true}), OK)
	assert_eq(
		int(game_save.load_settings().get("bgm_volume", 0)),
		GameSave.DEFAULT_BGM_VOLUME,
		"只写旧字段也不会丢 BGM 默认值"
	)
	## 开关 / 音量落盘
	game_save.set_bgm_enabled(false)
	game_save.set_bgm_volume(35)
	assert_false(game_save.bgm_enabled(), "BGM 开关落盘")
	assert_eq(game_save.bgm_volume(), 35, "BGM 音量落盘")
	game_save.set_bgm_enabled(true)
	assert_true(game_save.bgm_enabled())
	## 越界夹到 0~100
	game_save.set_bgm_volume(999)
	assert_eq(game_save.bgm_volume(), 100, "音量上限 100")
	game_save.set_bgm_volume(-5)
	assert_eq(game_save.bgm_volume(), 0, "音量下限 0")


func test_bgm_stream_loads_loops_and_is_quieter_than_sfx() -> void:
	assert_true(ResourceLoader.exists(Bgm.STREAM_PATH), "入包 BGM 文件存在：%s" % Bgm.STREAM_PATH)
	var stream: AudioStream = Bgm.load_stream(Bgm.STREAM_PATH)
	assert_not_null(stream, "BGM 能加载")
	assert_true(stream is AudioStreamOggVorbis, "BGM 是 OGG Vorbis 流")
	var ogg := stream as AudioStreamOggVorbis
	assert_true(ogg.loop, "BGM 打开循环")
	assert_gt(ogg.get_length(), 25.0, "BGM 至少 25 秒（长循环曲）")
	## 缺文件 / 空路径静默兜底，不崩
	assert_null(Bgm.load_stream(""), "空路径返回 null")
	assert_null(Bgm.load_stream("res://art/audio/__missing__.ogg"), "缺文件静默返回 null")
	## 默认音量低于音效：60%（55~65% 区间）映射后小于 0 dB
	assert_true(Bgm.DEFAULT_VOLUME >= 55 and Bgm.DEFAULT_VOLUME <= 65, "默认音量在 55~65%（比音效轻）")
	assert_lt(Bgm.percent_to_db(Bgm.DEFAULT_VOLUME), -1.0, "默认 BGM 增益比音效 0 dB 小")
	assert_eq(Bgm.percent_to_db(0), Bgm.SILENT_DB, "0% 静音")
	assert_eq(Bgm.percent_to_db(100), 0.0, "100% 不抬增益")
	## 常驻节点应用设置：装着循环流、默认增益 < 0 dB，开关即时生效
	_bgm.reload_settings()
	assert_not_null(_bgm.stream, "常驻 Bgm 节点已装 BGM 流")
	assert_eq(_bgm.stream, stream, "装的就是入包那一首")
	assert_lt(_bgm.volume_db, 0.0, "默认增益 < 0 dB（比音效轻）")
	assert_eq(_bgm.volume_percent, Bgm.DEFAULT_VOLUME)
	_bgm.set_enabled(false)
	assert_false(_bgm.enabled)
	assert_eq(_bgm.volume_db, Bgm.SILENT_DB, "关掉即静音")
	assert_false(GameSave.new().bgm_enabled(), "关 BGM 落盘")
	_bgm.set_enabled(true)
	assert_true(_bgm.enabled)
	assert_lt(_bgm.volume_db, -1.0, "打开恢复默认背景音量")
	assert_true(GameSave.new().bgm_enabled())


func test_bgm_starts_even_when_shared_is_called_during_root_ready() -> void:
	## 回归：真实启动时 app_shell 在 root 的 _ready 里调 Bgm.shared()，此时 root 正在忙设置子节点。
	## 旧实现直接 add_child 会失败（Parent node is busy setting up children）→ 节点不入树 → play 报错 → 全程没音乐。
	var old: Bgm = Bgm._shared
	if old != null and is_instance_valid(old):
		## 先等一帧把 before_each 里 shared() 的 deferred add_child 冲刷掉，否则 free 掉「待入树」的旧 Bgm
		## 会让延迟 add_child 拿到已释放节点（Required object "rp_child" is null，单跑本脚本时必现）。
		await get_tree().process_frame
		old.free()
	Bgm._shared = null
	var shell: Node = APP_SHELL.instantiate()
	get_tree().root.add_child(shell)
	await get_tree().process_frame
	await get_tree().process_frame
	var bgm := Bgm.shared()
	assert_not_null(bgm, "shared() 应返回常驻 Bgm")
	assert_true(bgm.is_inside_tree(), "Bgm 必须真正进入场景树（deferred add 生效）")
	assert_true(bgm.playing, "入树后 BGM 应开始播放")
	shell.free()


func test_bgm_controls_in_settings_screen_and_ring_menu() -> void:
	## 标题页设置：BGM 开关 + 0~100% 滑条，改动即时生效并落盘
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var on_btn := shell.find_child("BtnBgmOn", true, false) as Button
	var off_btn := shell.find_child("BtnBgmOff", true, false) as Button
	var slider := shell.find_child("BgmVolumeSlider", true, false) as HSlider
	var value_label := shell.find_child("BgmVolumeValue", true, false) as Label
	assert_not_null(on_btn, "设置页须有 BGM 开")
	assert_not_null(off_btn, "设置页须有 BGM 关")
	assert_not_null(slider, "设置页须有 BGM 音量滑条")
	assert_not_null(value_label, "设置页须有 BGM 音量数值")
	assert_eq(slider.min_value, 0.0, "音量滑条下限 0%")
	assert_eq(slider.max_value, 100.0, "音量滑条上限 100%")
	assert_eq(int(slider.value), GameSave.DEFAULT_BGM_VOLUME, "滑条初值 = 默认音量")
	assert_eq(value_label.text, "60%")
	off_btn.pressed.emit()
	await get_tree().process_frame
	assert_false(_bgm.enabled, "点关即时生效")
	assert_eq(_bgm.volume_db, Bgm.SILENT_DB, "关掉即静音")
	assert_false(GameSave.new().bgm_enabled(), "关 BGM 落盘")
	slider.value = 35.0
	await get_tree().process_frame
	assert_eq(_bgm.volume_percent, 35, "滑条改动即时生效")
	assert_eq(int(GameSave.new().bgm_volume()), 35, "音量落盘")
	assert_eq(value_label.text, "35%")
	(shell.find_child("BtnSettingsBack", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(int(slider.value), 35, "重开设置页保持刚才的音量")
	on_btn.pressed.emit()
	await get_tree().process_frame
	assert_true(_bgm.enabled)
	assert_true(GameSave.new().bgm_enabled())
	assert_eq(_bgm.volume_percent, 35)
	assert_almost_eq(_bgm.volume_db, Bgm.percent_to_db(35), 0.01, "恢复后按 35% 增益播")

	## 局内环形菜单 → 设置卡：同样有 BGM 开关 + 滑条
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	(demo.find_child("BtnTopMenu", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(demo.find_child("TopMenuItem_settings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var ring_bgm := demo.find_child("BtnSettingsBgm", true, false) as Button
	var ring_slider := demo.find_child("BgmVolumeSlider", true, false) as HSlider
	var ring_value := demo.find_child("BgmVolumeValue", true, false) as Label
	assert_not_null(ring_bgm, "环形菜单设置卡须有 BGM 开关")
	assert_not_null(ring_slider, "环形菜单设置卡须有 BGM 音量滑条")
	assert_true(ring_bgm.text.begins_with("音乐"), "环形菜单按钮文案")
	assert_eq(int(ring_slider.value), _bgm.volume_percent, "打开时滑条回填当前音量")
	var before := _bgm.enabled
	ring_bgm.pressed.emit()
	assert_ne(_bgm.enabled, before, "环形菜单 BGM 开关可切换")
	ring_bgm.pressed.emit()
	assert_eq(_bgm.enabled, before, "再点切回，别污染其它用例")
	ring_slider.value = 48.0
	await get_tree().process_frame
	assert_eq(_bgm.volume_percent, 48, "环形菜单滑条即时生效")
	assert_eq(int(GameSave.new().bgm_volume()), 48, "环形菜单音量落盘")
	assert_eq(ring_value.text, "48%")
