extends GutTest

## 分场景 BGM：路由 / 关卡 → 曲目映射（纯函数）、同曲不重头播、异曲淡变切换（淡出 → 换流 → 淡入）、
## 缺文件回退默认曲、设置开关 / 音量对任意曲生效并落盘、路由页（BaseScene）与 app_shell 进对局 / 每日 /
## 回标题的切曲接线、headless 静默不崩。

const APP_SHELL := preload("res://view/app_shell.tscn")
const COLLECTION := preload("res://view/collection.tscn")

var _bgm: Bgm


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	_bgm = Bgm.shared()
	assert_not_null(_bgm, "常驻 Bgm 单例应可用")
	## shared() 是 deferred add_child：等一帧入树后才真正开始 play（_can_fade 需要有声在播）。
	await get_tree().process_frame
	_bgm.reload_settings()
	_bgm.set_track(Bgm.TRACK_MEADOW, false)


func after_each() -> void:
	if _bgm != null and is_instance_valid(_bgm):
		_bgm.set_track(Bgm.TRACK_MEADOW, false)
		_bgm.reload_settings()


func _settle(bgm: Bgm) -> void:
	## 把淡出 → 淡入走完（单测喂大 delta，确定性）。
	for i in 8:
		if not bgm.is_switching():
			break
		bgm.tick_fade(1.0)


func test_track_mapping_and_assets_exist() -> void:
	## 标题侧路由全是午后草垫；未知 / 调试页回落默认曲
	for route in ["main", "stage_select", "collection", "profile", "stall"]:
		assert_eq(Bgm.track_for_route(route), Bgm.TRACK_MEADOW, "路由 %s → 午后草垫" % route)
	assert_eq(Bgm.track_for_route("debug_vfx"), Bgm.TRACK_MEADOW, "调试页回落默认曲")
	assert_eq(Bgm.track_for_route("nope"), Bgm.TRACK_MEADOW, "未知路由回落默认曲")
	## 关卡：第一关午后草垫 / 第二关水洼拨弦 / 困难关林间摇椅 / 其余回落默认曲
	assert_eq(Bgm.track_for_stage("stage_1"), Bgm.TRACK_MEADOW, "第一关 → 午后草垫")
	assert_eq(Bgm.track_for_stage("stage_2"), Bgm.TRACK_PUDDLE, "第二关 → 水洼拨弦")
	assert_eq(Bgm.track_for_stage("stage_1_hard"), Bgm.TRACK_FOREST, "困难关 → 林间摇椅")
	assert_eq(Bgm.track_for_stage("stage_2_hard"), Bgm.TRACK_FOREST, "未登记困难关按后缀走林间摇椅")
	assert_eq(Bgm.track_for_stage(""), Bgm.TRACK_MEADOW, "空关卡回落默认曲")
	assert_eq(Bgm.track_for_stage("stage_99"), Bgm.TRACK_MEADOW, "未知关卡回落默认曲")
	assert_eq(
		Bgm.track_for_stage(DailyChallenge.stage_id()), Bgm.TRACK_MEADOW, "每日挑战（当日关卡 stage_1）走午后草垫"
	)
	## 三首曲都在包里、能加载、开循环、够长
	for path in [Bgm.TRACK_MEADOW, Bgm.TRACK_PUDDLE, Bgm.TRACK_FOREST]:
		assert_true(ResourceLoader.exists(path), "入包 BGM 文件存在：%s" % path)
		var stream := Bgm.load_stream(path)
		assert_not_null(stream, "BGM 能加载：%s" % path)
		assert_true(stream is AudioStreamOggVorbis, "OGG Vorbis：%s" % path)
		assert_true((stream as AudioStreamOggVorbis).loop, "打开循环：%s" % path)
		assert_gt(stream.get_length(), 25.0, "至少 25 秒：%s" % path)
	assert_eq(Bgm.STREAM_PATH, Bgm.TRACK_MEADOW, "STREAM_PATH 仍指向默认曲（旧引用兼容）")


func test_same_track_does_not_restart_and_different_track_fades() -> void:
	_bgm.set_track(Bgm.TRACK_MEADOW, false)
	var stream_before: AudioStream = _bgm.stream
	var db_before: float = _bgm.volume_db
	assert_eq(_bgm.track_path, Bgm.TRACK_MEADOW)
	## 同曲：不切换、不淡变、不换流
	assert_false(_bgm.set_track(Bgm.TRACK_MEADOW), "同曲返回 false")
	assert_false(_bgm.is_switching(), "同曲不触发淡变")
	assert_eq(_bgm.stream, stream_before, "同曲不换流（不重头播）")
	assert_eq(_bgm.volume_db, db_before)
	## 异曲：淡出 → 换流 → 淡入
	assert_true(_bgm.set_track(Bgm.TRACK_PUDDLE), "异曲返回 true")
	assert_true(_bgm.is_switching(), "进入淡变")
	assert_eq(_bgm.track_path, Bgm.TRACK_MEADOW, "淡出中仍指旧曲")
	_bgm.tick_fade(Bgm.FADE_OUT_SEC * 0.5)
	assert_lt(_bgm.volume_db, db_before - 1.0, "淡出中音量下降")
	_bgm.tick_fade(Bgm.FADE_OUT_SEC)
	assert_eq(_bgm.track_path, Bgm.TRACK_PUDDLE, "淡出结束换到新曲")
	assert_eq(_bgm.stream, Bgm.load_stream(Bgm.TRACK_PUDDLE), "装的是水洼拨弦")
	assert_true(_bgm.is_switching(), "换流后进入淡入")
	_settle(_bgm)
	assert_false(_bgm.is_switching(), "淡变结束")
	assert_eq(_bgm.track_path, Bgm.TRACK_PUDDLE)
	assert_almost_eq(_bgm.volume_db, percent_db(_bgm), 0.01, "淡入结束回到目标增益")
	assert_true(_bgm.playing, "仍在播")
	## 已在目标曲：再来一次不重头播
	var after: AudioStream = _bgm.stream
	assert_false(_bgm.set_track(Bgm.TRACK_PUDDLE))
	assert_eq(_bgm.stream, after)
	assert_false(_bgm.is_switching())


func test_missing_track_falls_back_to_default_without_crash() -> void:
	_bgm.set_track(Bgm.TRACK_PUDDLE, false)
	assert_eq(_bgm.track_path, Bgm.TRACK_PUDDLE)
	## 缺文件 / 空路径解析回落默认曲
	assert_eq(Bgm.resolve_track("res://art/audio/__missing__.ogg"), Bgm.TRACK_MEADOW)
	assert_eq(Bgm.resolve_track(""), Bgm.TRACK_MEADOW)
	assert_eq(Bgm.resolve_track(Bgm.TRACK_FOREST), Bgm.TRACK_FOREST)
	## 从别曲切到缺文件曲：回退默认曲，不崩
	assert_true(_bgm.set_track("res://art/audio/__missing__.ogg", false), "缺文件回退默认曲")
	assert_eq(_bgm.track_path, Bgm.TRACK_MEADOW)
	assert_not_null(_bgm.stream)
	assert_eq(_bgm.stream, Bgm.load_stream(Bgm.TRACK_MEADOW), "回退到午后草垫的流")
	## 已在默认曲时再点缺文件：不切换不崩
	assert_false(_bgm.set_track("res://art/audio/__missing__.ogg"))
	assert_eq(_bgm.track_path, Bgm.TRACK_MEADOW)
	## 淡变中的缺文件目标同样回退（走 fade 路径）
	_bgm.set_track(Bgm.TRACK_FOREST, false)
	assert_true(_bgm.set_track("res://art/audio/__missing__.ogg"))
	_settle(_bgm)
	assert_eq(_bgm.track_path, Bgm.TRACK_MEADOW, "淡变后也回退默认曲")


func test_settings_apply_to_any_track_and_persist() -> void:
	_bgm.set_track(Bgm.TRACK_FOREST, false)
	assert_eq(_bgm.track_path, Bgm.TRACK_FOREST)
	assert_eq(_bgm.stream, Bgm.load_stream(Bgm.TRACK_FOREST), "林间摇椅在播")
	## 关：立即静音并落盘，不动曲目
	_bgm.set_enabled(false)
	assert_false(_bgm.enabled)
	assert_eq(_bgm.volume_db, Bgm.SILENT_DB, "关掉即静音")
	assert_false(GameSave.new().bgm_enabled(), "关 BGM 落盘")
	assert_eq(_bgm.track_path, Bgm.TRACK_FOREST, "关掉不换曲")
	## 开：恢复目标增益并落盘
	_bgm.set_enabled(true)
	assert_true(GameSave.new().bgm_enabled())
	assert_almost_eq(_bgm.volume_db, percent_db(_bgm), 0.01, "打开恢复目标增益")
	## 音量：任意曲都生效并落盘
	_bgm.set_volume_percent(35)
	assert_eq(_bgm.volume_percent, 35)
	assert_eq(int(GameSave.new().bgm_volume()), 35, "音量落盘")
	assert_almost_eq(_bgm.volume_db, Bgm.percent_to_db(35), 0.01)
	assert_eq(_bgm.track_path, Bgm.TRACK_FOREST, "改音量不动曲目")
	## 淡变中途改音量：待切曲立刻落定并套新音量
	assert_true(_bgm.set_track(Bgm.TRACK_PUDDLE))
	assert_true(_bgm.is_switching())
	_bgm.set_volume_percent(48)
	assert_false(_bgm.is_switching(), "改设置时把待切曲落定")
	assert_eq(_bgm.track_path, Bgm.TRACK_PUDDLE)
	assert_almost_eq(_bgm.volume_db, Bgm.percent_to_db(48), 0.01)
	## 关着切曲：静默换流不播不崩
	_bgm.set_enabled(false)
	_bgm.set_track(Bgm.TRACK_FOREST, false)
	assert_eq(_bgm.track_path, Bgm.TRACK_FOREST)
	assert_eq(_bgm.stream, Bgm.load_stream(Bgm.TRACK_FOREST))
	assert_eq(_bgm.volume_db, Bgm.SILENT_DB)
	assert_false(_bgm.is_switching())


func test_route_pages_switch_track_back_to_default() -> void:
	## 模拟第二关对局中（水洼拨弦）：进图鉴 / 我的等路由页时 BaseScene 按路由切回午后草垫
	_bgm.set_track(Bgm.TRACK_PUDDLE, false)
	assert_eq(_bgm.track_path, Bgm.TRACK_PUDDLE)
	var page: Control = COLLECTION.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	_settle(_bgm)
	assert_eq(_bgm.track_path, Bgm.TRACK_MEADOW, "进图鉴路由 → 午后草垫")
	## 已在默认曲：进入页面不重启（流不变、不淡变）
	var stream_now: AudioStream = _bgm.stream
	var page2: Control = COLLECTION.instantiate()
	add_child_autofree(page2)
	await get_tree().process_frame
	assert_false(_bgm.is_switching(), "同曲不淡变")
	assert_eq(_bgm.stream, stream_now, "同曲不换流")


func test_app_shell_run_uses_stage_track_and_title_returns() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	## 第二关对局 → 水洼拨弦
	shell._pending_leader_id = "park_ranger"
	shell._pending_stage_id = "stage_2"
	shell._pending_daily_date = ""
	shell._pending_resume_snapshot = {}
	shell._enter_run()
	await get_tree().process_frame
	assert_true(shell.is_in_run(), "进 run")
	_settle(_bgm)
	assert_eq(_bgm.track_path, Bgm.TRACK_PUDDLE, "第二关对局 → 水洼拨弦")
	## 回标题 → 午后草垫
	shell._on_exit_to_title()
	await get_tree().process_frame
	_settle(_bgm)
	assert_eq(_bgm.track_path, Bgm.TRACK_MEADOW, "回标题 → 午后草垫")
	## 困难关对局 → 林间摇椅
	shell._pending_leader_id = "warm_pad_keeper"
	shell._pending_stage_id = "stage_1_hard"
	shell._enter_run()
	await get_tree().process_frame
	_settle(_bgm)
	assert_eq(_bgm.track_path, Bgm.TRACK_FOREST, "困难关对局 → 林间摇椅")
	## 再来一局（回带队人页）→ 午后草垫
	shell._on_replay_requested()
	await get_tree().process_frame
	_settle(_bgm)
	assert_eq(_bgm.track_path, Bgm.TRACK_MEADOW, "回带队人页 → 午后草垫")
	## 第一关对局 → 午后草垫
	shell._pending_leader_id = "bath_lifeguard"
	shell._pending_stage_id = "stage_1"
	shell._enter_run()
	await get_tree().process_frame
	_settle(_bgm)
	assert_eq(_bgm.track_path, Bgm.TRACK_MEADOW, "第一关对局 → 午后草垫")


func test_daily_challenge_and_resume_follow_stage_track() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	## 先把曲切到林间摇椅，验证每日挑战会切回当日关卡曲
	_bgm.set_track(Bgm.TRACK_FOREST, false)
	assert_eq(_bgm.track_path, Bgm.TRACK_FOREST)
	shell._on_open_daily_challenge()
	await get_tree().process_frame
	shell._on_leader_depart("park_ranger")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_in_run(), "每日挑战进对局")
	_settle(_bgm)
	assert_eq(
		_bgm.track_path, Bgm.track_for_stage(DailyChallenge.stage_id()), "每日挑战按当日关卡（stage_1）选曲"
	)
	assert_eq(_bgm.track_path, Bgm.TRACK_MEADOW, "每日挑战当前 → 午后草垫")
	## 每日局回标题 → 午后草垫
	shell._on_exit_to_title()
	await get_tree().process_frame
	_settle(_bgm)
	assert_eq(_bgm.track_path, Bgm.TRACK_MEADOW)
	## 续玩第二关断点：按快照 stage_id 选曲（水洼拨弦）
	_bgm.set_track(Bgm.TRACK_MEADOW, false)
	var snap: Dictionary = _stage2_snapshot()
	var save := GameSave.new()
	assert_eq(save.save_run(snap), OK)
	shell._on_continue_run()
	await get_tree().process_frame
	assert_true(shell.is_in_run(), "续玩进 run")
	_settle(_bgm)
	assert_eq(_bgm.track_path, Bgm.TRACK_PUDDLE, "续玩第二关断点 → 水洼拨弦")


func _stage2_snapshot() -> Dictionary:
	return {
		"phase": RunLoop.Phase.SHOP,
		"gold": 3,
		"hearts": 4,
		"wins": 1,
		"round_index": 2,
		"shop": [],
		"bench": [],
		"field": [],
		"leader_id": "park_ranger",
		"stage_id": "stage_2",
	}


func percent_db(bgm: Bgm) -> float:
	if not bgm.enabled:
		return Bgm.SILENT_DB
	return Bgm.percent_to_db(bgm.volume_percent)
