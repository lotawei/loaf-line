extends GutTest

## game-save-meta-progress-split 契约：platform/game_save_meta.gd（133 行，测锁 ≤135 仅余 2 行）
## 的局外金币/战绩记数块（mark_tutorial_done / record_run_started / finish_run / add_coins /
## spend_coins）迁到 GameSaveProgress（platform/game_save_progress.gd，全 static、host 为 GameSave
## 实例动态读 host.store 并调 host.load_meta/save_meta/clear_run、不反向引用 GameSave/GameSaveMeta）；
## 宿主保留 5 个同名 static 薄委托、GameSave 既有薄委托路径不变，133 → ≤105 行、helper ≤60 行；
## 拆前拆后探针 PROBE_SHA e1419fc3… 逐字节一致。

const SAVE_SRC := "res://platform/game_save.gd"
const META_SRC := "res://platform/game_save_meta.gd"
const PROGRESS_SRC := "res://platform/game_save_progress.gd"

const PROGRESS_METHODS: Array[String] = [
	"mark_tutorial_done",
	"record_run_started",
	"finish_run",
	"add_coins",
	"spend_coins",
]


func test_source_contract_thin_delegates_and_line_locks() -> void:
	var save_text := FileAccess.get_file_as_string(SAVE_SRC)
	var meta_text := FileAccess.get_file_as_string(META_SRC)
	var progress_text := FileAccess.get_file_as_string(PROGRESS_SRC)
	assert_lte(meta_text.split("\n").size() - 1, 105, "game_save_meta.gd 必须 ≤105 行")
	assert_lte(progress_text.split("\n").size() - 1, 60, "game_save_progress.gd 必须 ≤60 行")
	for name in PROGRESS_METHODS:
		assert_true(
			save_text.find("GameSaveMeta.%s(" % name) >= 0, "GameSave 薄委托仍指 GameSaveMeta.%s" % name
		)
		assert_true(
			meta_text.find("GameSaveProgress.%s(" % name) >= 0,
			"GameSaveMeta 薄委托需转 GameSaveProgress.%s" % name
		)
		assert_true(
			progress_text.find("static func %s(" % name) >= 0,
			"GameSaveProgress 需有 static %s" % name
		)
	# 实现已迁出宿主：meta 里不再有金币/战绩实现体
	assert_true(meta_text.find('meta["runs_cleared"] = int') < 0, "finish_run 实现已迁出 meta")
	assert_true(meta_text.find('meta["runs_lost"] = int') < 0, "finish_run 实现已迁出 meta")
	assert_true(meta_text.find('meta["coins"] = int') < 0, "finish_run 金币入账已迁出 meta")
	assert_true(meta_text.find('meta["tutorial_done"] = true') < 0, "mark_tutorial_done 实现已迁出")
	assert_true(meta_text.find('meta["runs_started"] = int') < 0, "record_run_started 实现已迁出")
	assert_true(meta_text.find("StageService.unlock_stage(") < 0, "解锁逻辑已迁出 meta")
	assert_true(meta_text.find("StallCoins.run_reward(") < 0, "金币结算已迁出 meta")
	assert_true(meta_text.find("host.clear_run()") < 0, "host.clear_run 只在 progress helper")
	assert_true(progress_text.find("host.clear_run()") >= 0, "finish_run 走 host.clear_run")
	assert_true(progress_text.find("host.load_meta()") >= 0, "helper 走 host.load_meta")
	assert_true(progress_text.find("host.save_meta(") >= 0, "helper 走 host.save_meta")
	assert_true(progress_text.find("GameSave.") < 0, "GameSaveProgress 不得反向引用 GameSave")
	assert_true(progress_text.find("GameSave(") < 0, "GameSaveProgress 不实例化 GameSave")
	assert_true(progress_text.find("GameSaveMeta") < 0, "GameSaveProgress 不引用 GameSaveMeta")
	assert_true(progress_text.find("Node") < 0, "GameSaveProgress 不碰节点")
	assert_true(progress_text.find("\nfunc ") < 0, "GameSaveProgress 只能有 static func")
	# 迁入的 helper 仍按 StageService → StallCoins → UnlockTable → save_meta → clear_run 顺序
	var fr_at := progress_text.find("static func finish_run(")
	var fr_text := progress_text.substr(fr_at, progress_text.find("static func add_coins(") - fr_at)
	var unlock_at := fr_text.find("StageService.unlock_stage(")
	var coin_at := fr_text.find("StallCoins.run_reward(")
	var sync_at := fr_text.find("UnlockTable.sync(")
	var save_at := fr_text.find("host.save_meta(meta)")
	var clear_at := fr_text.find("host.clear_run()")
	assert_true(
		(
			unlock_at >= 0
			and coin_at > unlock_at
			and sync_at > coin_at
			and save_at > sync_at
			and clear_at > save_at
		),
		"finish_run 执行顺序逐字不变（解锁 → 金币 → UnlockTable.sync → 落盘 → 清 run）"
	)


func test_tutorial_done_and_run_started() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_false(save.tutorial_done(), "默认未完成引导")
	GameSaveProgress.mark_tutorial_done(save)
	assert_true(bool(store.load("meta")["tutorial_done"]), "helper 标记落盘")
	save.record_run_started()
	GameSaveProgress.record_run_started(save)
	assert_eq(int(store.load("meta")["runs_started"]), 2, "宿主后 helper 直调累计 2")
	# 宿主薄委托与 helper 同源
	var a := GameSave.new(MemorySaveStore.new())
	var b := GameSave.new(MemorySaveStore.new())
	GameSaveMeta.mark_tutorial_done(a)
	GameSaveProgress.mark_tutorial_done(b)
	GameSaveMeta.record_run_started(a)
	GameSaveProgress.record_run_started(b)
	GameSaveMeta.record_run_started(a)
	GameSaveProgress.record_run_started(b)
	assert_eq(a.load_meta(), b.load_meta(), "宿主委托与 helper 直调落盘逐字段一致")


func test_finish_run_cleared_lost_stage_unlock_and_clear_run() -> void:
	StageCatalog.new().load_stage_index()
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	save.save_run({"seed": 1})
	var ids: Array = GameSaveProgress.finish_run(save, true, 4, "stage_1", 5)
	var meta: Dictionary = store.load("meta")
	assert_eq(int(meta["runs_cleared"]), 1, "通关计数 +1")
	assert_eq(int(meta["runs_lost"]), 0)
	assert_eq(int(meta["best_round"]), 4)
	assert_eq(int(meta["coins"]), 8, "5 胜*1 + 通关 3 = 8 金")
	assert_true(meta["unlocked_stages"].has("stage_2"), "通关 stage_1 解锁 stage_2")
	assert_true(meta["unlocked_stages"].has("stage_1_hard"), "通关 stage_1 解锁加练场")
	assert_true(ids is Array, "返回新解锁 id 列表")
	assert_false(save.has_run(), "清 run 槽")
	assert_eq(store.load("run"), {}, "run 槽已空")
	var before_unlocked: Array = meta["unlocked_stages"].duplicate()
	var fail_ids: Array = GameSaveProgress.finish_run(save, false, 2, "stage_2")
	meta = store.load("meta")
	assert_eq(int(meta["runs_lost"]), 1, "失败计数 +1")
	assert_eq(int(meta["runs_cleared"]), 1, "失败不动通关数")
	assert_eq(int(meta["best_round"]), 4, "best_round 只升不降")
	assert_eq(meta["unlocked_stages"], before_unlocked, "失败不解锁")
	assert_eq(fail_ids, [], "失败无新解锁")
	# 宿主委托与 helper 直调同源
	var a := GameSave.new(MemorySaveStore.new())
	var b := GameSave.new(MemorySaveStore.new())
	var ra: Array = a.finish_run(true, 3, "stage_1", 2)
	var rb: Array = GameSaveProgress.finish_run(b, true, 3, "stage_1", 2)
	assert_eq(a.load_meta(), b.load_meta(), "宿主委托与 helper 落盘一致")
	assert_eq(ra, rb, "返回新解锁 id 一致")


func test_finish_run_empty_stage_id_and_default_wins() -> void:
	StageCatalog.new().load_stage_index()
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	var unlocked_before: Array = save.load_meta()["unlocked_stages"].duplicate()
	GameSaveProgress.finish_run(save, true, 0)
	var meta: Dictionary = store.load("meta")
	assert_eq(int(meta["coins"]), 3, "旧调用方 0 胜 + clear_bonus 3")
	assert_eq(meta["unlocked_stages"], unlocked_before, "stage_id 空不解锁")
	assert_eq(int(meta["runs_cleared"]), 1)
	assert_eq(int(meta["best_round"]), 0)
	GameSaveProgress.finish_run(save, false, 6, "", 1)
	meta = store.load("meta")
	assert_eq(int(meta["runs_lost"]), 1)
	assert_eq(int(meta["coins"]), 4, "失败 1 胜 +1 金")
	assert_eq(int(meta["best_round"]), 6, "best_round 推进")
	assert_eq(meta["unlocked_stages"], unlocked_before, "失败即使有 stage_id 也不解锁")


func test_add_coins_and_spend_coins_boundaries() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(GameSaveProgress.add_coins(save, 5), 5, "入账返余额")
	assert_eq(GameSaveProgress.add_coins(save, -3), 5, "负数忽略不改余额")
	assert_eq(GameSaveProgress.add_coins(save, 0), 5, "0 不改不落盘")
	assert_eq(int(store.load("meta")["coins"]), 5)
	assert_eq(GameSaveProgress.spend_coins(save, -1), false, "负数不扣返 false")
	assert_eq(GameSaveProgress.spend_coins(save, 0), true, "0 返 true")
	assert_eq(GameSaveProgress.spend_coins(save, 999), false, "余额不足返 false")
	assert_eq(int(store.load("meta")["coins"]), 5, "失败不改余额")
	assert_eq(GameSaveProgress.spend_coins(save, 2), true, "足够则扣")
	assert_eq(int(store.load("meta")["coins"]), 3)
	assert_eq(GameSaveProgress.spend_coins(save, 3), true, "恰好扣完")
	assert_eq(int(store.load("meta")["coins"]), 0)
	assert_eq(GameSaveProgress.spend_coins(save, 1), false, "余额 0 再扣失败")
	# 脏存档 coins 先经 load_meta 规范化
	store.save("meta", {"coins": -7})
	assert_eq(GameSaveProgress.add_coins(save, -2), 0, "脏负数 coins 规范化为 0")
	store.save("meta", {"coins": "oops"})
	assert_eq(GameSaveProgress.add_coins(save, 4), 4, "垃圾 coins 规范化为 0 后入账")
	# 宿主与 helper 同源
	var a := GameSave.new(MemorySaveStore.new())
	var b := GameSave.new(MemorySaveStore.new())
	var xa: Array = [a.add_coins(7), a.spend_coins(3), a.spend_coins(99), a.spend_coins(-1)]
	var xb: Array = [
		GameSaveProgress.add_coins(b, 7),
		GameSaveProgress.spend_coins(b, 3),
		GameSaveProgress.spend_coins(b, 99),
		GameSaveProgress.spend_coins(b, -1),
	]
	assert_eq(xa, xb, "宿主委托与 helper 返回值一致")
	assert_eq(a.load_meta(), b.load_meta(), "宿主委托与 helper 落盘一致")
