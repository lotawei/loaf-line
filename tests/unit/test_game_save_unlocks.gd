extends GutTest

## game-save-meta-daily-extract 契约：platform/game_save_meta.gd 的每日最佳 / 解锁登记 5 函数
## （sync_unlocks / unlocked_content / is_stage_unlocked / daily_best / record_daily_result）迁到
## GameSaveUnlocks（platform/game_save_unlocks.gd，全 static、host 为 GameSave 实例动态读 host.store
## 并调 host.load_meta()/save_meta()、不反向引用 GameSave/GameSaveMeta）；宿主 GameSaveMeta 保留
## 5 个同名 static 薄委托（GameSave 的 13 个薄委托仍指 GameSaveMeta.*，public API 不变），
## 133 行（验收原估 ≤115 不可达：160−41+18 薄委托 = 137 行理论下限，再删 4 行注释 → 133），锁 ≤135；
## helper ≤60 行。

const SAVE_SRC := "res://platform/game_save.gd"
const META_SRC := "res://platform/game_save_meta.gd"
const UNLOCKS_SRC := "res://platform/game_save_unlocks.gd"

const UNLOCK_METHODS: Array[String] = [
	"sync_unlocks",
	"unlocked_content",
	"is_stage_unlocked",
	"daily_best",
	"record_daily_result",
]


func test_source_contract_thin_delegates_and_line_locks() -> void:
	var save_text := FileAccess.get_file_as_string(SAVE_SRC)
	var meta_text := FileAccess.get_file_as_string(META_SRC)
	var unlocks_text := FileAccess.get_file_as_string(UNLOCKS_SRC)
	assert_lte(save_text.split("\n").size() - 1, 270, "game_save.gd 必须 ≤270 行")
	assert_lte(meta_text.split("\n").size() - 1, 135, "game_save_meta.gd 必须 ≤135 行")
	assert_lte(unlocks_text.split("\n").size() - 1, 60, "game_save_unlocks.gd 必须 ≤60 行")
	for name in UNLOCK_METHODS:
		assert_true(
			meta_text.find("static func %s(" % name) >= 0, "GameSaveMeta 需有 static %s 薄委托" % name
		)
		assert_true(
			meta_text.find("return GameSaveUnlocks.%s(" % name) >= 0,
			"%s 需委托到 GameSaveUnlocks" % name
		)
		assert_true(
			unlocks_text.find("static func %s(" % name) >= 0, "GameSaveUnlocks 需有 static %s" % name
		)
		assert_true(save_text.find("GameSaveMeta.%s(" % name) >= 0, "GameSave 仍薄委托到 GameSaveMeta")
	# 实现已迁出 GameSaveMeta
	assert_true(meta_text.find("DailyChallenge.merge_best") < 0, "record_daily_result 实现已迁出")
	assert_true(meta_text.find("if not new_ids.is_empty():") < 0, "sync_unlocks 实现已迁出")
	assert_true(meta_text.find("StageService.is_unlocked") < 0, "is_stage_unlocked 实现已迁出")
	assert_true(meta_text.find("GameSaveUnlocks.") >= 0, "宿主经 GameSaveUnlocks 薄委托")
	assert_true(meta_text.find("GameSave.") < 0, "GameSaveMeta 不得反向引用 GameSave")
	# helper 纯静态 + 不反向引用
	assert_true(unlocks_text.find("class_name GameSaveUnlocks") >= 0)
	assert_true(unlocks_text.find("host.load_meta()") >= 0, "helper 调 host.load_meta")
	assert_true(unlocks_text.find("host.save_meta(meta)") >= 0, "helper 调 host.save_meta")
	assert_true(unlocks_text.find("GameSaveMeta") >= 0, "helper 头注说明宿主薄委托")
	assert_true(unlocks_text.find("GameSaveMeta.") < 0, "helper 不得反向引用 GameSaveMeta 类")
	assert_true(unlocks_text.find("GameSave.") < 0, "helper 不得反向引用 GameSave")
	assert_true(unlocks_text.find("Node") < 0, "helper 不碰节点")
	assert_true(unlocks_text.find("\nfunc ") < 0, "helper 只能有 static func")
	assert_true(meta_text.find("\nfunc ") < 0, "GameSaveMeta 只能有 static func")
	# 槽位常量仍在 GameSaveMeta，宿主别名同源
	assert_eq(GameSave.SLOT_META, "meta")
	assert_eq(GameSave.SLOT_META, GameSaveMeta.SLOT_META, "SLOT_META 同源")
	assert_eq(GameSave.DEFAULT_META, GameSaveMeta.DEFAULT_META, "DEFAULT_META 同源")


func test_sync_unlocks_registers_new_and_saves_only_when_added() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(save.sync_unlocks(), [], "无计数不登记")
	assert_false(store.load("meta").has("unlocks"), "无新增不落盘（不写 meta 槽）")
	assert_eq(GameSaveUnlocks.sync_unlocks(save), [], "helper 直调同样不登记")
	# 满足计数条件 → 登记并落盘
	store.save("meta", {"runs_cleared": 1, "runs_lost": 2, "runs_started": 3, "daily_cleared": 1})
	var new_ids: Array = save.sync_unlocks()
	assert_true(new_ids.size() > 0, "满足计数登记新解锁")
	var raw: Dictionary = store.load("meta")
	assert_eq(raw.get("unlocks", []), new_ids, "新登记 id 已落盘")
	assert_eq(save.sync_unlocks(), [], "再次调用幂等无新增")
	assert_eq(GameSaveUnlocks.sync_unlocks(save), [], "helper 直调幂等")


func test_unlocked_content_and_stage_gate_on_legacy_save() -> void:
	StageCatalog.new().load_stage_index()
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(save.unlocked_content(), [], "老存档缺 unlocks → []")
	assert_eq(save.is_stage_unlocked("stage_1"), true, "stage_1 默认解锁")
	assert_eq(save.is_stage_unlocked("stage_2"), false, "stage_2 默认锁定")
	assert_eq(save.is_stage_unlocked("unknown_stage"), false, "未知关卡 false")
	# 老存档旧字段结构（只有计数，无 unlocks / unlocked_stages）
	store.save("meta", {"runs_cleared": 1})
	assert_eq(save.unlocked_content(), [], "无 unlocks 字段仍 []")
	assert_eq(save.is_stage_unlocked("stage_2"), false, "sync 之前 stage_2 仍锁")
	save.sync_unlocks()
	assert_true(save.unlocked_content().size() > 0, "sync 后 unlocked_content 读回")
	assert_eq(save.is_stage_unlocked("stage_2"), false, "sync_unlocks 不解锁关卡")
	# 脏 unlocks 经 load_meta 规范化
	store.save("meta", {"unlocks": ["a", " a ", "b", ""], "unlocked_stages": [" stage_2 "]})
	assert_eq(save.unlocked_content(), ["a", "b"], "unlocks 规范化去重保序")
	assert_eq(save.is_stage_unlocked("stage_2"), true, "unlocked_stages 规范化后解锁")
	assert_eq(GameSaveUnlocks.unlocked_content(save), save.unlocked_content(), "helper 直调同源")
	assert_eq(GameSaveUnlocks.is_stage_unlocked(save, "stage_2"), true, "helper 直调关卡解锁")


func test_daily_best_empty_and_bad_data() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(save.daily_best(""), {}, "空键 → {}")
	assert_eq(save.daily_best("2026-12-28"), {}, "缺记录 → {}")
	assert_eq(GameSaveUnlocks.daily_best(save, ""), {}, "helper 空键 → {}")
	# 坏条目：非字典 / 非法日期键在 load_meta 规范化时剔除
	var dirty := GameSave.new(MemorySaveStore.new())
	dirty.store.save("meta", {"daily_best": {"2026-12-28": "bad", "x": 1}})
	assert_eq(dirty.daily_best("2026-12-28"), {}, "坏条目 → {}")
	assert_eq(dirty.daily_best("x"), {}, "非日期键 → {}")
	dirty.store.save("meta", {"daily_best": "oops"})
	assert_eq(dirty.daily_best("2026-12-28"), {}, "daily_best 非字典 → {}")
	# 合法记录：读回归一化结果
	dirty.store.save(
		"meta",
		{
			"daily_best":
			{
				"2026-12-28":
				{"cleared": true, "rounds": 6, "stars": 2, "leader": "warm", "score": 12}
			}
		}
	)
	var got: Dictionary = dirty.daily_best("2026-12-28")
	assert_eq(
		got, {"cleared": true, "rounds": 6, "stars": 2, "leader": "warm", "score": 12}, "记录字段归一化"
	)
	assert_eq(GameSaveUnlocks.daily_best(dirty, "2026-12-28"), got, "helper 直调同源")


func test_record_daily_result_never_downgrades() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(save.record_daily_result("", {"cleared": true}), {}, "空键不写")
	assert_false(store.load("meta").has("daily_best"), "空键不落盘")
	var r1: Dictionary = save.record_daily_result(
		"2026-12-28", {"cleared": true, "rounds": 4, "stars": 2, "leader": "warm", "score": 10}
	)
	assert_eq(
		r1, {"cleared": true, "rounds": 4, "stars": 2, "leader": "warm", "score": 10}, "首次记录落盘"
	)
	var r2: Dictionary = save.record_daily_result(
		"2026-12-28", {"cleared": false, "rounds": 2, "stars": 0, "leader": "park", "score": 3}
	)
	assert_eq(r2, r1, "较差记录不覆盖（只升不降）")
	assert_eq(save.daily_best("2026-12-28"), r1, "读回与返回值一致")
	var r3: Dictionary = GameSaveUnlocks.record_daily_result(
		save,
		"2026-12-28",
		{"cleared": true, "rounds": 6, "stars": 3, "leader": "bath", "score": 20}
	)
	assert_eq(int(r3["rounds"]), 6, "更好记录替换")
	assert_eq(str(r3["leader"]), "bath")
	assert_eq(save.daily_best("2026-12-28"), r3, "helper 直调落盘且读回一致")
	var raw: Dictionary = store.load("meta")
	assert_eq(int(raw["daily_best"]["2026-12-28"]["score"]), 20, "落盘分数是更优值")


func test_host_delegates_and_helper_direct_same_source() -> void:
	var a := GameSave.new(MemorySaveStore.new())
	var b := GameSave.new(MemorySaveStore.new())
	for save in [a, b]:
		save.record_daily_result(
			"2026-12-28", {"cleared": true, "rounds": 5, "stars": 1, "leader": "park", "score": 9}
		)
	assert_eq(a.daily_best("2026-12-28"), GameSaveUnlocks.daily_best(b, "2026-12-28"))
	a.record_daily_result(
		"2026-12-28", {"cleared": false, "rounds": 6, "stars": 3, "leader": "x", "score": 9}
	)
	GameSaveUnlocks.record_daily_result(
		b, "2026-12-28", {"cleared": false, "rounds": 6, "stars": 3, "leader": "x", "score": 9}
	)
	assert_eq(a.daily_best("2026-12-28"), b.daily_best("2026-12-28"), "同分同胜场按 rounds/stars 只升不降一致")
	assert_eq(a.unlocked_content(), GameSaveUnlocks.unlocked_content(b))
	assert_eq(a.is_stage_unlocked("stage_2"), GameSaveUnlocks.is_stage_unlocked(b, "stage_2"))
	assert_eq(a.sync_unlocks(), GameSaveUnlocks.sync_unlocks(b), "sync_unlocks 同源同结果")
