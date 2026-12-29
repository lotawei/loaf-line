extends GutTest

## game-save-meta-extract 契约：platform/game_save.gd（340 行，锁 ≤340 零余量）的 13 个 meta 元进度函数
## 迁到 GameSaveMeta（platform/game_save_meta.gd，全 static、host 为 GameSave 实例动态读 host.store
## 并调 host.load_meta/save_meta/clear_run、不反向引用 GameSave）；DEFAULT_META/SLOT_META 真值迁 helper、
## 宿主留 const 别名；宿主保留 13 个同名薄委托、stall_*、run 块与 5 个 `_as_*` 薄委托，340 → ≤270 行
## （helper ≤160）。拆前拆后探针 PROBE_SHA 逐字节一致。

const SAVE_SRC := "res://platform/game_save.gd"
const META_SRC := "res://platform/game_save_meta.gd"
const PROGRESS_SRC := "res://platform/game_save_progress.gd"

const META_METHODS: Array[String] = [
	"load_meta",
	"save_meta",
	"tutorial_done",
	"mark_tutorial_done",
	"record_run_started",
	"finish_run",
	"add_coins",
	"spend_coins",
	"daily_best",
	"record_daily_result",
	"sync_unlocks",
	"unlocked_content",
	"is_stage_unlocked",
]


func test_source_contract_thin_delegates_and_line_locks() -> void:
	var save_text := FileAccess.get_file_as_string(SAVE_SRC)
	var meta_text := FileAccess.get_file_as_string(META_SRC)
	assert_lte(save_text.split("\n").size() - 1, 270, "game_save.gd 必须 ≤270 行")
	var progress_text := FileAccess.get_file_as_string(PROGRESS_SRC)
	assert_lte(meta_text.split("\n").size() - 1, 105, "game_save_meta.gd 必须 ≤105 行")
	assert_lte(progress_text.split("\n").size() - 1, 65, "game_save_progress.gd 必须 ≤65 行")
	for name in META_METHODS:
		assert_true(save_text.find("GameSaveMeta.%s(" % name) >= 0, "%s 需薄委托到 GameSaveMeta" % name)
		assert_true(
			meta_text.find("static func %s(" % name) >= 0, "GameSaveMeta 需有 static %s" % name
		)
	assert_true(save_text.find("GameSaveMeta.SLOT_META") >= 0, "SLOT_META 走别名")
	assert_true(save_text.find("GameSaveMeta.DEFAULT_META") >= 0, "DEFAULT_META 走别名")
	assert_true(meta_text.find('const SLOT_META := "meta"') >= 0, "SLOT_META 真值在 helper")
	assert_true(meta_text.find("const DEFAULT_META := {") >= 0, "DEFAULT_META 真值在 helper")
	assert_true(save_text.find("store.save(SLOT_META") < 0, "save_meta 实现已迁出宿主")
	assert_true(save_text.find("host.store") < 0)
	assert_true(meta_text.find("host.store.load(SLOT_META)") >= 0, "helper 动态读 host.store")
	assert_true(
		progress_text.find("host.clear_run()") >= 0, "finish_run 走 host.clear_run（progress helper）"
	)
	assert_true(meta_text.find("GameSave.") < 0, "GameSaveMeta 不得反向引用 GameSave")
	assert_true(meta_text.find("GameSave(") < 0, "GameSaveMeta 不实例化 GameSave")
	assert_true(meta_text.find("Node") < 0, "GameSaveMeta 不碰节点")
	assert_true(meta_text.find("\nfunc ") < 0, "GameSaveMeta 只能有 static func")
	# 宿主保留其余区块：摊位 / run / 归一化薄委托
	for fn in [
		"stall_owned", "stall_buy", "stall_equipped_title", "save_run", "load_run", "clear_run"
	]:
		assert_true(save_text.find("func %s(" % fn) >= 0, "宿主保留 %s" % fn)
	assert_eq(GameSave.SLOT_META, "meta", "SLOT_META 别名")
	assert_eq(GameSave.SLOT_META, GameSaveMeta.SLOT_META, "SLOT_META 同源")
	assert_eq(GameSave.DEFAULT_META, GameSaveMeta.DEFAULT_META, "DEFAULT_META 同源")
	assert_eq(
		GameSave.DEFAULT_META.keys(),
		[
			"tutorial_done",
			"runs_started",
			"runs_cleared",
			"runs_lost",
			"best_round",
			"unlocked_stages",
			"cleared_stages",
			"daily_best",
			"unlocks",
			"coins",
			"stall_owned",
			"stall_equipped",
			"seen_units",
			"star3_units",
			"seen_items",
		],
		"DEFAULT_META 键顺序不变"
	)


func test_load_meta_and_save_meta_normalization_baseline() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	# 空存档 → 默认
	assert_eq(save.load_meta(), GameSave.DEFAULT_META, "空存档 → 默认 meta")
	# 脏存档：逐字段规范化，未知键丢弃
	(
		store
		. save(
			"meta",
			{
				"tutorial_done": "yes",
				"runs_started": "5",
				"runs_cleared": -3,
				"runs_lost": 2.9,
				"best_round": "oops",
				"unlocked_stages": ["stage_1", " stage_2 ", "", "stage_1", 7],
				"daily_best":
				{
					"2026-12-28":
					{"cleared": true, "rounds": 6, "stars": 3, "leader": "x", "score": "12"}
				},
				"unlocks": "bad",
				"coins": "40",
				"stall_owned": ["title_shop_legend", " title_nap_master ", "title_shop_legend", ""],
				"stall_equipped": " title_nap_master ",
				"garbage": 123,
			}
		)
	)
	var meta := save.load_meta()
	assert_eq(meta, GameSaveMeta.load_meta(save), "宿主薄委托与 helper 直调同源")
	assert_false(bool(meta["tutorial_done"]), "非 bool 回落 false")
	assert_eq(int(meta["runs_started"]), 5, "字符串数字收")
	assert_eq(int(meta["runs_cleared"]), 0, "负数夹 0")
	assert_eq(int(meta["runs_lost"]), 2, "float 截断")
	assert_eq(int(meta["best_round"]), 0, "垃圾值回落 0")
	assert_eq(meta["unlocked_stages"], ["stage_1", "stage_2", "7"], "去空白/去重/保序")
	assert_eq(int(meta["coins"]), 40, "coins 字符串数字收")
	assert_eq(meta["unlocks"], [], "非数组 → []")
	assert_eq(meta["stall_owned"], ["title_nap_master", "title_shop_legend"], "owned 规范化排序")
	assert_eq(str(meta["stall_equipped"]), "title_nap_master", "equipped 去空白且在 owned")
	assert_false(meta.has("garbage"), "未知键丢弃")
	assert_eq(meta.keys(), GameSave.DEFAULT_META.keys(), "键顺序与 DEFAULT_META 一致")
	# save_meta 落盘规范化 + 丢弃垃圾键
	var save_ret: Error = save.save_meta(
		{
			"coins": "99",
			"runs_cleared": "2",
			"stall_owned": ["title_nap_master", " title_nap_master ", " "],
			"stall_equipped": " title_nap_master ",
			"junk": true
		}
	)
	assert_eq(save_ret, OK)
	var raw: Dictionary = store.load("meta")
	assert_eq(raw.keys(), GameSave.DEFAULT_META.keys(), "落盘键收敛为 15 个")
	assert_eq(int(raw["coins"]), 99)
	assert_eq(int(raw["runs_cleared"]), 2)
	assert_eq(int(raw["runs_started"]), 0, "缺字段回落 0")
	assert_eq(raw["stall_owned"], ["title_nap_master"])
	assert_eq(str(raw["stall_equipped"]), "title_nap_master", "在 owned 且商品存在保留")
	assert_eq(save.save_meta({"tutorial_done": 1, "best_round": -4}), OK)
	raw = store.load("meta")
	assert_false(bool(raw["tutorial_done"]), "非 bool 回落 false")
	assert_eq(int(raw["best_round"]), 0, "负 best_round 夹 0")


func test_tutorial_and_run_started_counters() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_false(save.tutorial_done(), "默认未完成引导")
	save.mark_tutorial_done()
	assert_true(save.tutorial_done(), "标记后完成")
	assert_eq(GameSaveMeta.tutorial_done(save), true, "helper 直调同源")
	save.record_run_started()
	save.record_run_started()
	assert_eq(int(store.load("meta")["runs_started"]), 2, "开局计数累计")
	GameSaveMeta.record_run_started(save)
	assert_eq(int(save.load_meta()["runs_started"]), 3, "helper 直调落盘")


func test_finish_run_counts_unlocks_coins_and_clear_run() -> void:
	StageCatalog.new().load_stage_index()
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	save.save_run({"seed": 1})
	assert_true(save.has_run(), "先有进行中的一趟")
	var new_ids: Array = save.finish_run(true, 4, "stage_1", 5)
	var meta := store.load("meta")
	assert_eq(int(meta["runs_cleared"]), 1, "通关计数 +1")
	assert_eq(int(meta["runs_lost"]), 0)
	assert_eq(int(meta["best_round"]), 4, "最深回合取大")
	assert_eq(int(meta["coins"]), 8, "5 胜*1 + 通关 3 = 8 金（StallCoins.run_reward）")
	assert_true(meta["unlocked_stages"].has("stage_2"), "通关 stage_1 解锁 stage_2")
	assert_true(meta["unlocked_stages"].has("stage_1_hard"), "通关 stage_1 解锁加练场")
	assert_true(new_ids is Array, "返回新解锁 id 列表")
	assert_false(save.has_run(), "结束清掉 run 槽")
	assert_eq(store.load("run"), {}, "run 槽已清")
	# 失败：runs_lost +1，best_round 只升不降，不解锁
	var before_unlocked: Array = meta["unlocked_stages"].duplicate()
	var fail_ids: Array = save.finish_run(false, 2, "stage_2")
	meta = store.load("meta")
	assert_eq(int(meta["runs_lost"]), 1, "失败计数 +1")
	assert_eq(int(meta["runs_cleared"]), 1, "失败不动通关数")
	assert_eq(int(meta["best_round"]), 4, "best_round 不被较小回合拉低")
	assert_eq(meta["unlocked_stages"], before_unlocked, "失败不解锁")
	assert_eq(fail_ids, [], "失败无新解锁")
	# 旧调用方（stage_id 空 / wins 缺省）：通关仍拿 clear_bonus（3），不解锁
	save.finish_run(true, 0)
	meta = store.load("meta")
	assert_eq(int(meta["coins"]), 11, "旧调用方 0 胜 + clear_bonus 3")
	assert_eq(meta["unlocked_stages"], before_unlocked, "stage_id 空不解锁")
	# helper 直调与宿主同源
	save.save_run({"seed": 2})
	var direct: Array = GameSaveMeta.finish_run(save, false, 6, "stage_1", 1)
	var after_direct := store.load("meta")
	assert_eq(int(after_direct["runs_lost"]), 2, "helper 直调失败计数")
	assert_eq(int(after_direct["coins"]), 12, "失败 1 胜 +1 金")
	assert_eq(int(after_direct["best_round"]), 6, "helper 直调 best_round 推进")
	assert_eq(direct is Array, true)
	assert_false(save.has_run(), "helper 直调也清 run 槽")


func test_add_coins_and_spend_coins_boundaries() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(save.add_coins(5), 5, "入账返余额")
	assert_eq(save.add_coins(-3), 5, "负数忽略不改余额")
	assert_eq(save.add_coins(0), 5, "0 不改不落盘")
	assert_eq(int(store.load("meta")["coins"]), 5)
	assert_eq(save.spend_coins(-1), false, "负数不扣返 false")
	assert_eq(save.spend_coins(0), true, "0 返 true")
	assert_eq(save.spend_coins(999), false, "余额不足返 false")
	assert_eq(int(store.load("meta")["coins"]), 5, "失败不改余额")
	assert_eq(save.spend_coins(2), true, "足够则扣")
	assert_eq(int(store.load("meta")["coins"]), 3)
	assert_eq(save.spend_coins(3), true, "恰好扣完")
	assert_eq(int(store.load("meta")["coins"]), 0)
	assert_eq(save.spend_coins(1), false, "余额 0 再扣失败")
	# 脏存档 coins 先经 load_meta 规范化
	store.save("meta", {"coins": -7})
	assert_eq(save.add_coins(-2), 0, "脏负数 coins 规范化为 0")
	store.save("meta", {"coins": "oops"})
	assert_eq(save.add_coins(4), 4, "垃圾 coins 规范化为 0 后入账")
	assert_eq(GameSaveMeta.add_coins(save, 1), 5, "helper 直调 add")
	assert_eq(GameSaveMeta.spend_coins(save, 5), true, "helper 直调 spend")
	assert_eq(GameSaveMeta.spend_coins(save, 1), false, "helper 直调不足")


func test_daily_best_and_unlocks_and_stage_gate() -> void:
	StageCatalog.new().load_stage_index()
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(save.daily_best(""), {}, "空键 → {}")
	assert_eq(save.daily_best("2026-12-28"), {}, "缺记录 → {}")
	assert_eq(save.record_daily_result("", {"cleared": true}), {}, "空键不写")
	var r1: Dictionary = save.record_daily_result(
		"2026-12-28", {"cleared": true, "rounds": 4, "stars": 2, "leader": "warm", "score": 10}
	)
	assert_true(bool(r1["cleared"]), "首次记录落盘")
	assert_eq(int(r1["rounds"]), 4)
	var r2: Dictionary = save.record_daily_result(
		"2026-12-28", {"cleared": false, "rounds": 2, "stars": 0, "leader": "park", "score": 3}
	)
	assert_eq(int(r2["rounds"]), 4, "较差不覆盖（只升不降）")
	assert_eq(save.daily_best("2026-12-28"), r2, "读回与返回值一致")
	var r3: Dictionary = save.record_daily_result(
		"2026-12-28", {"cleared": true, "rounds": 6, "stars": 3, "leader": "bath", "score": 20}
	)
	assert_eq(int(r3["rounds"]), 6, "更好记录替换")
	assert_eq(str(r3["leader"]), "bath")
	assert_eq(
		GameSaveMeta.daily_best(save, "2026-12-28"), save.daily_best("2026-12-28"), "helper 直调同源"
	)
	# 脏 daily_best 存档：load_meta 规范化成 {}/{坏条目剔除}
	var dirty := GameSave.new(MemorySaveStore.new())
	dirty.store.save("meta", {"daily_best": {"2026-12-28": "bad", "x": 1}})
	assert_eq(dirty.daily_best("2026-12-28"), {}, "坏条目 → {}")
	# sync_unlocks / unlocked_content / is_stage_unlocked
	var s2 := GameSave.new(MemorySaveStore.new())
	assert_eq(s2.sync_unlocks(), [], "无新增不解锁")
	assert_eq(s2.unlocked_content(), [], "老存档缺 unlocks → []")
	assert_eq(s2.is_stage_unlocked("stage_1"), true, "stage_1 默认解锁")
	assert_eq(s2.is_stage_unlocked("stage_2"), false, "stage_2 默认锁定")
	s2.store.save(
		"meta", {"runs_cleared": 1, "runs_lost": 2, "runs_started": 3, "daily_cleared": 1}
	)
	var new_ids: Array = s2.sync_unlocks()
	assert_true(new_ids.size() > 0, "满足计数登记新解锁")
	assert_eq(s2.unlocked_content(), new_ids, "unlocked_content 读回登记")
	assert_eq(s2.sync_unlocks(), [], "再次调用无新增（幂等）")
	assert_eq(s2.is_stage_unlocked("stage_2"), false, "sync_unlocks 只登记局外内容，不解锁关卡")
	assert_eq(s2.is_stage_unlocked("unknown_stage"), false, "未知关卡 false")
	assert_eq(GameSaveMeta.unlocked_content(s2), s2.unlocked_content(), "helper 直调同源")
	assert_eq(GameSaveMeta.is_stage_unlocked(s2, "stage_1"), true, "helper 直调关卡解锁")
