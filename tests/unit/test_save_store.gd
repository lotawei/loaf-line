extends GutTest

## 本地存档：user:// JSON 往返、版本信封、原子写无残留、损坏/缺字段安全默认；
## 内存实现可注入（headless 默认），设置 / 引导标记 / 断点快照往返与战斗中断恢复策略。

const TEST_DIR_PREFIX := "user://_test_save_store_"

var _dir := ""


func before_each() -> void:
	_dir = "%s%d_%d" % [TEST_DIR_PREFIX, OS.get_process_id(), Time.get_ticks_usec()]


func after_each() -> void:
	_cleanup_dir(_dir)


func test_save_store_roundtrip_corrupt_and_memory_injection() -> void:
	var store := SaveStore.new(_dir)
	assert_false(store.has("run"))
	assert_eq(store.load("run"), {})
	var payload := {
		"round_index": 3,
		"hearts": 4,
		"bench": [{"unit_id": "otter_towel", "star": 2}],
		"flags": {"a": true},
	}
	assert_eq(store.save("run", payload), OK)
	assert_true(store.has("run"))
	var loaded := store.load("run")
	assert_eq(int(loaded.get("round_index", 0)), 3, "JSON 往返后数值可读")
	assert_eq(int(loaded.get("hearts", 0)), 4)
	var bench: Array = loaded.get("bench", [])
	assert_eq(bench.size(), 1)
	assert_eq(str((bench[0] as Dictionary).get("unit_id", "")), "otter_towel")
	assert_eq(int((bench[0] as Dictionary).get("star", 0)), 2)
	assert_true(bool((loaded.get("flags") as Dictionary).get("a", false)), "布尔值保持")
	assert_false(FileAccess.file_exists(store.tmp_path_for("run")), "原子写不留临时文件")
	var env: Variant = JSON.parse_string(FileAccess.get_file_as_string(store.path_for("run")))
	assert_true(typeof(env) == TYPE_DICTIONARY, "落盘是 JSON 对象")
	assert_eq(
		int((env as Dictionary).get("version", 0)), SaveStore.SCHEMA_VERSION, "存档带 schema version"
	)
	assert_eq(store.save("../evil", {}), ERR_INVALID_PARAMETER, "槽名挡路径穿越")
	_write_text(store.path_for("corrupt"), "{not valid json")
	assert_eq(store.load("corrupt"), {}, "损坏 JSON 返回安全默认")
	_write_text(store.path_for("nodata"), '{"version": 1}')
	assert_eq(store.load("nodata"), {}, "缺失 data 返回安全默认")
	_write_text(store.path_for("future"), '{"version": 999, "data": {"a": 1}}')
	assert_eq(store.load("future"), {}, "未知未来版本安全拒绝")
	_write_text(store.path_for("empty"), "")
	assert_eq(store.load("empty"), {})
	## GameSave：设置 / 引导标记 / 进行中的一趟（内存实现注入，不碰真实 user://）
	var memory := MemorySaveStore.new()
	var game_save := GameSave.new(memory)
	assert_false(game_save.sfx_muted())
	assert_true(game_save.haptics_enabled())
	assert_false(game_save.tutorial_done())
	game_save.mark_tutorial_done()
	game_save.set_sfx_muted(true)
	game_save.set_haptics(false)
	assert_true(game_save.tutorial_done(), "引导标记落盘")
	assert_true(game_save.sfx_muted(), "音效开关落盘")
	assert_false(game_save.haptics_enabled(), "震动开关落盘")
	game_save.save_run({"phase": RunLoop.Phase.SHOP, "round_index": 2})
	assert_true(game_save.has_run())
	assert_eq(int(game_save.load_run().get("round_index", 0)), 2)
	assert_eq(game_save.clear_run(), OK)
	assert_false(game_save.has_run())
	assert_eq(store.clear("run"), OK)
	assert_false(store.has("run"))
	assert_eq(store.clear("run"), OK, "clear 幂等")


func test_run_loop_snapshot_roundtrip_and_battle_resume_policy() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(7)
	assert_true(run.apply_leader("warm_pad_keeper"))
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	assert_true(run.place_from_bench(run.bench_count() - 1, Board.Slot.FRONT_LEFT))
	assert_true(run.go_to_lineup())
	var state := RunSnapshot.capture(run)
	var game_save := GameSave.new(MemorySaveStore.new())
	assert_eq(game_save.save_run(state), OK)
	var loaded := game_save.load_run()
	assert_true(RunSnapshot.can_resume(loaded))
	var resumed := RunLoop.new(catalog)
	assert_true(RunSnapshot.restore(resumed, loaded))
	assert_eq(
		JSON.stringify(RunSnapshot.capture(resumed)),
		JSON.stringify(state),
		"断点快照往返后状态一致（含 rng、阵容、商店、事件）"
	)
	assert_eq(int(resumed.snapshot()["phase"]), RunLoop.Phase.LINEUP)
	assert_eq(str(resumed.snapshot()["leader_id"]), "warm_pad_keeper")
	assert_eq(resumed.shop_offers(), run.shop_offers(), "货架与已售格一致")
	assert_eq(resumed.field_piece(Board.Slot.FRONT_LEFT), run.field_piece(Board.Slot.FRONT_LEFT))
	assert_eq(resumed.bench_count(), run.bench_count())
	## 战斗中被打断：读档回到本回合布阵相位（LINEUP），开战前阵容保持，玩家重新点开战
	var battle_state := state.duplicate(true)
	battle_state["phase"] = RunLoop.Phase.BATTLE
	var from_battle := RunLoop.new(catalog)
	assert_true(RunSnapshot.restore(from_battle, battle_state))
	assert_eq(int(from_battle.snapshot()["phase"]), RunLoop.Phase.LINEUP, "战斗中断恢复回本回合布阵相位")
	assert_eq(from_battle.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel")
	## 结算/整趟结束不可续；关键字段缺失 / 垃圾数据安全拒绝
	var ended := state.duplicate(true)
	ended["phase"] = RunLoop.Phase.RUN_OVER
	assert_false(RunSnapshot.can_resume(ended))
	assert_false(RunSnapshot.restore(from_battle, ended))
	assert_false(RunSnapshot.restore(from_battle, {"phase": 0}))
	assert_false(RunSnapshot.restore(from_battle, "garbage"))


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	if file == null:
		return
	file.store_string(text)
	file.close()


func _cleanup_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var dir := DirAccess.open(path)
	if dir != null:
		for name in dir.get_files():
			dir.remove(name)
	DirAccess.remove_absolute(path)
