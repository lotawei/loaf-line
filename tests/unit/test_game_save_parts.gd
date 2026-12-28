extends GutTest

## game-save-parts-extract 契约：platform/game_save.gd 的设置块 12 个方法迁到
## GameSaveSettings（platform/game_save_settings.gd，全 static、host 为 GameSave 实例动态读
## host.store / host.load_settings 等、不反向引用 GameSave）；规范化 helper 迁到
## GameSaveNormalize（platform/game_save_normalize.gd，全 static 纯函数）；宿主保留
## 12 个同名薄委托、5 个 `_as_*` static 薄委托与常量别名，401 → ≤340 行。

const SAVE_SRC := "res://platform/game_save.gd"
const SETTINGS_SRC := "res://platform/game_save_settings.gd"
const NORMALIZE_SRC := "res://platform/game_save_normalize.gd"

const SETTINGS_METHODS: Array[String] = [
	"load_settings",
	"save_settings",
	"sfx_muted",
	"set_sfx_muted",
	"haptics_enabled",
	"set_haptics",
	"bgm_enabled",
	"set_bgm_enabled",
	"bgm_volume",
	"set_bgm_volume",
	"locale",
	"set_locale",
]

const NORMALIZE_METHODS: Array[String] = [
	"as_id_list",
	"as_bool",
	"as_locale",
	"as_volume",
	"as_int",
]


func test_const_aliases_same_source() -> void:
	assert_eq(GameSave.SLOT_SETTINGS, GameSaveSettings.SLOT_SETTINGS, "SLOT_SETTINGS 别名同源")
	assert_eq(GameSave.SLOT_SETTINGS, "settings")
	assert_eq(GameSave.DEFAULT_BGM_VOLUME, GameSaveSettings.DEFAULT_BGM_VOLUME, "音量默认同源")
	assert_eq(GameSave.DEFAULT_BGM_VOLUME, 60)
	assert_eq(GameSave.DEFAULT_LOCALE, GameSaveSettings.DEFAULT_LOCALE, "语言默认同源")
	assert_eq(GameSave.DEFAULT_LOCALE, "zh_CN")
	assert_eq(GameSave.DEFAULT_SETTINGS, GameSaveSettings.DEFAULT_SETTINGS, "默认设置表同源")
	assert_eq(
		GameSave.DEFAULT_SETTINGS.keys(),
		["sfx_muted", "haptics", "bgm_enabled", "bgm_volume", "locale", "motion"]
	)
	assert_eq(int(GameSave.DEFAULT_SETTINGS["bgm_volume"]), 60)
	assert_eq(str(GameSave.DEFAULT_SETTINGS["locale"]), "zh_CN")
	assert_eq(GameSave.SLOT_META, "meta", "meta 槽仍留宿主")
	assert_eq(GameSave.SLOT_RUN, "run", "run 槽仍留宿主")
	assert_eq(GameSave.RUN_SCHEMA, 1)
	assert_eq(GameSave.DEFAULT_META.get("stall_equipped", null), "", "DEFAULT_META 仍留宿主")


func test_normalize_boundaries_baseline() -> void:
	assert_eq(GameSaveNormalize.as_id_list("oops"), [], "非数组 → []")
	assert_eq(GameSaveNormalize.as_id_list(null), [])
	assert_eq(GameSaveNormalize.as_id_list([]), [])
	assert_eq(
		GameSaveNormalize.as_id_list(["a", " a ", "", " b ", "a", 3]),
		["a", "b", "3"],
		"去空白/去重/保序（数字按字符串收）"
	)
	assert_true(GameSaveNormalize.as_bool(true, false))
	assert_false(GameSaveNormalize.as_bool(false, true))
	assert_true(GameSaveNormalize.as_bool(1, true), "非 bool 回落 fallback")
	assert_false(GameSaveNormalize.as_bool("true", false))
	assert_eq(GameSaveNormalize.as_locale(" en_US ", "zh_CN"), "en_US", "去首尾空白")
	assert_eq(GameSaveNormalize.as_locale("   ", "zh_CN"), "zh_CN", "空白 → fallback")
	assert_eq(GameSaveNormalize.as_locale(5, "zh_CN"), "zh_CN", "非字符串 → fallback")
	assert_eq(GameSaveNormalize.as_volume(150, 0), 100, "上限夹 100")
	assert_eq(GameSaveNormalize.as_volume(-5, 0), 0, "下限夹 0")
	assert_eq(GameSaveNormalize.as_volume("42", 0), 42)
	assert_eq(GameSaveNormalize.as_volume("abc", 60), 60)
	assert_eq(GameSaveNormalize.as_volume(3.9, 0), 3, "float 截断取整")
	assert_eq(GameSaveNormalize.as_int(7, 0), 7)
	assert_eq(GameSaveNormalize.as_int(7.9, 0), 7)
	assert_eq(GameSaveNormalize.as_int("12", 0), 12)
	assert_eq(GameSaveNormalize.as_int(" 12", 0), 0, "is_valid_int 不认前导空白 → fallback")
	assert_eq(GameSaveNormalize.as_int(true, 5), 5)
	assert_eq(GameSaveNormalize.as_int([], 5), 5)


func test_host_normalize_delegates_match() -> void:
	assert_eq(GameSave._as_id_list(["a", "a", ""]), GameSaveNormalize.as_id_list(["a", "a", ""]))
	assert_eq(GameSave._as_bool("x", true), true)
	assert_eq(GameSave._as_locale(" ", "zh_CN"), "zh_CN")
	assert_eq(GameSave._as_volume(200, 0), 100)
	assert_eq(GameSave._as_int("9", 0), 9)
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	store.save("meta", {"coins": "oops", "runs_cleared": 3, "unlocked_stages": "bad"})
	var meta := save.load_meta()
	assert_eq(int(meta["runs_cleared"]), 3, "meta 规范化仍走宿主薄委托")
	assert_eq(int(meta["coins"]), 0)
	assert_eq(meta["unlocked_stages"], [])


func test_settings_roundtrip_via_memory_store_and_host_delegates() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(save.load_settings(), GameSaveSettings.load_settings(save), "默认值同源")
	assert_eq(save.load_settings(), GameSave.DEFAULT_SETTINGS)
	assert_eq(save.bgm_volume(), 60)
	assert_eq(save.locale(), "zh_CN")
	assert_true(save.haptics_enabled())
	assert_true(save.bgm_enabled())
	assert_false(save.sfx_muted())
	# 脏存档：逐字段规范化
	store.save(
		"settings",
		{"sfx_muted": "yes", "haptics": 0, "bgm_enabled": 1, "bgm_volume": 999, "locale": "  "}
	)
	var loaded := save.load_settings()
	assert_false(bool(loaded["sfx_muted"]), "非 bool false 回落")
	assert_true(bool(loaded["haptics"]), "非 bool true 回落")
	assert_true(bool(loaded["bgm_enabled"]), "非 bool true 回落")
	assert_eq(int(loaded["bgm_volume"]), 100, "音量夹 100")
	assert_eq(str(loaded["locale"]), "zh_CN", "空白 locale 回落默认")
	# 写路径经宿主薄委托 → helper → store
	save.set_sfx_muted(true)
	save.set_haptics(false)
	save.set_bgm_enabled(false)
	save.set_bgm_volume(150)
	assert_eq(int(store.load("settings")["bgm_volume"]), 100, "set_bgm_volume 夹到 100 落盘")
	save.set_bgm_volume(-4)
	assert_eq(int(store.load("settings")["bgm_volume"]), 0, "set_bgm_volume 夹到 0 落盘")
	save.set_bgm_volume(35)
	save.set_locale("en_US")
	assert_true(save.sfx_muted())
	assert_false(save.haptics_enabled())
	assert_false(save.bgm_enabled())
	assert_eq(save.bgm_volume(), 35)
	assert_eq(save.locale(), "en_US")
	# helper 直调与宿主薄委托读同一份
	assert_eq(GameSaveSettings.sfx_muted(save), save.sfx_muted())
	assert_eq(GameSaveSettings.haptics_enabled(save), save.haptics_enabled())
	assert_eq(GameSaveSettings.bgm_enabled(save), save.bgm_enabled())
	assert_eq(GameSaveSettings.bgm_volume(save), save.bgm_volume())
	assert_eq(GameSaveSettings.locale(save), save.locale())
	var raw: Dictionary = store.load("settings")
	assert_eq(
		raw,
		{
			"sfx_muted": true,
			"haptics": false,
			"bgm_enabled": false,
			"bgm_volume": 35,
			"locale": "en_US",
			"motion": true
		},
		"落盘字段收敛为规范化后的 6 个键"
	)
	store.save("settings", {"locale": "  en_US "})
	save.set_bgm_volume(20)
	assert_eq(save.locale(), "en_US", "setter 读回规范化后的 locale 再写")


func test_source_contract_static_and_no_reverse_ref() -> void:
	var save_text := FileAccess.get_file_as_string(SAVE_SRC)
	var settings_text := FileAccess.get_file_as_string(SETTINGS_SRC)
	var normalize_text := FileAccess.get_file_as_string(NORMALIZE_SRC)
	# 宿主行数锁（wc -l 口径 ≤340）与薄委托
	assert_lte(save_text.split("\n").size() - 1, 340, "game_save.gd 必须 ≤340 行")
	for name in SETTINGS_METHODS:
		assert_true(
			save_text.find("GameSaveSettings.%s(" % name) >= 0, "%s 需薄委托到 GameSaveSettings" % name
		)
		assert_true(
			settings_text.find("static func %s(" % name) >= 0,
			"GameSaveSettings 需有 static %s" % name
		)
	for name in NORMALIZE_METHODS:
		assert_true(
			save_text.find("GameSaveNormalize.%s(" % name) >= 0,
			"_as 薄委托应走 GameSaveNormalize.%s" % name
		)
		assert_true(
			normalize_text.find("static func %s(" % name) >= 0,
			"GameSaveNormalize 需有 static %s" % name
		)
	assert_true(save_text.find("GameSaveSettings.SLOT_SETTINGS") >= 0, "SLOT_SETTINGS 走别名")
	assert_true(save_text.find("GameSaveSettings.DEFAULT_SETTINGS") >= 0, "DEFAULT_SETTINGS 走别名")
	assert_true(
		save_text.find("GameSaveSettings.DEFAULT_BGM_VOLUME") >= 0, "DEFAULT_BGM_VOLUME 走别名"
	)
	assert_true(save_text.find("GameSaveSettings.DEFAULT_LOCALE") >= 0, "DEFAULT_LOCALE 走别名")
	# 设置实现只在 helper，宿主不留实现细节
	assert_true(save_text.find("store.save(SLOT_SETTINGS") < 0, "save_settings 实现已迁出宿主")
	assert_true(settings_text.find("store.save(SLOT_SETTINGS") >= 0, "save_settings 实现落 helper")
	assert_true(save_text.find("host.store") < 0)
	assert_true(settings_text.find("host.store.load(SLOT_SETTINGS)") >= 0, "helper 动态读 host.store")
	assert_true(
		settings_text.find("GameSaveNormalize.as_bool(") >= 0, "helper 规范化走 GameSaveNormalize"
	)
	# helper 全 static、不反向引用宿主、不碰节点
	assert_true(settings_text.find("\nfunc ") < 0, "GameSaveSettings 只能有 static func")
	assert_true(normalize_text.find("\nfunc ") < 0, "GameSaveNormalize 只能有 static func")
	assert_true(settings_text.find("GameSave.") < 0, "GameSaveSettings 不得反向引用 GameSave")
	assert_true(settings_text.find("GameSave(") < 0, "GameSaveSettings 不实例化 GameSave")
	assert_true(normalize_text.find("GameSave.") < 0, "GameSaveNormalize 不得反向引用 GameSave")
	assert_true(normalize_text.find("GameSave(") < 0)
	assert_true(settings_text.find("Node") < 0, "GameSaveSettings 不碰节点")
	assert_true(normalize_text.find("Node") < 0, "GameSaveNormalize 不碰节点")
	# 宿主保留其余区块（meta / run / 摊位 / 每日）
	for fn in ["load_meta", "save_meta", "finish_run", "stall_buy", "daily_best", "save_run"]:
		assert_true(save_text.find("func %s(" % fn) >= 0, "宿主保留 %s" % fn)
