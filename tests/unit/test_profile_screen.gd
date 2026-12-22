extends GutTest

## 我的页（队列 `profile-screen`）：`profile` 路由 + ProfileScreen 组件——
## 标题「我的」+ 底部 HomeTabBar（me active）+ 三张高光纸卡读真实 meta
## （通关 / 失败 / 开局 / 最深回合 / 每日通关天数 / 当前连签 / 手记解锁），空存档 0 或「—」；
## 文案双表 profile.*（en_US 无中文残留）；点 house tab 回首页不崩。只读表现层，不改 sim。

const PROFILE_SCENE := "res://view/profile.tscn"

var _rec: Dictionary = {}
var _screen: ProfileScreen


func before_each() -> void:
	_rec = {}
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	DailyChallenge.override_today("")
	StoryCopy.reset()


func after_each() -> void:
	I18n.reset()
	GameRouter.reset_for_tests()
	DailyChallenge.override_today("")
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _build(meta: Dictionary = {}) -> Control:
	var host := Control.new()
	add_child_autofree(host)
	_screen = ProfileScreen.new()
	var root := _screen.build(
		host,
		{
			"meta": meta,
			"on_back": func() -> void: _rec["back"] = int(_rec.get("back", 0)) + 1,
		}
	)
	root.visible = true
	return root


func _stat(root: Node, key: String) -> String:
	var label := root.find_child("ProfileStat_%s" % key, true, false) as Label
	assert_not_null(label, "数值节点 ProfileStat_%s 存在" % key)
	return label.text if label != null else ""


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4E00 and code <= 0x9FFF:
			return true
	return false


func test_route_registered_and_scene_exists() -> void:
	assert_true(GameRouter.has_route("profile"))
	assert_eq(GameRouter.ROUTE_PROFILE, "profile")
	assert_eq(GameRouter.scene_path("profile"), PROFILE_SCENE)
	assert_true(ResourceLoader.exists(PROFILE_SCENE), "profile 场景须存在")
	assert_false(GameRouter.is_debug_route("profile"), "我的页不是调试页")
	assert_eq(str(GameRouter.route_meta("profile").get("title", "")), "我的")
	assert_eq(GameRouter.route_for_scene_path(PROFILE_SCENE), "profile")
	assert_eq(GameRouter.cli_route(PackedStringArray(["--route=profile"])), "profile")
	assert_eq(GameRouter.validate_route("profile"), OK)


func test_screen_header_cards_and_me_tab_active() -> void:
	var root := _build({})
	var title := root.find_child("ProfileTitle", true, false) as Label
	assert_not_null(title, "标题节点存在")
	if title != null:
		assert_eq(title.text, "我的", "页面标题「我的」")
		assert_eq(title.get_theme_font_size("font_size"), 56, "56 粗标题同首页/图鉴")
	for card_name in ["ProfileCard_battle", "ProfileCard_daily", "ProfileCard_journal"]:
		assert_not_null(root.find_child(card_name, true, false), "高光纸卡存在：%s" % card_name)
	var bar := root.find_child("HomeTabBar", true, false) as HomeTabBar
	assert_not_null(bar, "底部复用 HomeTabBar")
	if bar != null:
		assert_eq(bar.active_tab_id(), "me", "我的 tab active")
		var me_pill := bar.find_child("TabPill_me", true, false) as Control
		assert_true(me_pill != null and me_pill.visible, "选中 me tab 显示橙色胶囊")


func test_real_meta_values_drive_all_stats() -> void:
	DailyChallenge.override_today("2026-12-22")
	var meta := {
		"runs_cleared": 4,
		"runs_lost": 2,
		"runs_started": 7,
		"best_round": 5,
		"daily_best":
		{
			"2026-12-21": {"cleared": true, "rounds": 6},
			"2026-12-22": {"cleared": true, "rounds": 6},
		},
		"unlocks": [],
	}
	var root := _build(meta)
	var unlocked := UnlockTable.unlocked_count(meta)
	var total := UnlockTable.entries().size()
	assert_eq(_stat(root, "runs_cleared"), "4")
	assert_eq(_stat(root, "runs_lost"), "2")
	assert_eq(_stat(root, "runs_started"), "7")
	assert_eq(_stat(root, "best_round"), "5")
	assert_eq(_stat(root, "daily_cleared"), "2", "每日通关天数 = daily_best 里 cleared 的日期数")
	assert_eq(_stat(root, "daily_streak"), "2", "连签从今天（未通关则昨天）往前数 2 天")
	assert_eq(
		_stat(root, "journal"),
		I18n.t("profile.journal_fraction", {"unlocked": unlocked, "total": total})
	)
	assert_true(_stat(root, "journal").ends_with("/%d" % total), "手记显示已解锁/总数")


func test_empty_save_shows_zero_or_dash() -> void:
	var root := _build({})
	assert_eq(_stat(root, "runs_cleared"), "0")
	assert_eq(_stat(root, "runs_lost"), "0")
	assert_eq(_stat(root, "runs_started"), "0")
	assert_eq(_stat(root, "best_round"), "—", "空存档最深回合显示「—」")
	assert_eq(_stat(root, "daily_cleared"), "0")
	assert_eq(_stat(root, "daily_streak"), "0")
	assert_eq(
		_stat(root, "journal"),
		I18n.t("profile.journal_fraction", {"unlocked": 0, "total": UnlockTable.entries().size()})
	)


func test_en_us_copy_has_no_cjk() -> void:
	assert_true(I18n.set_locale("en_US"))
	var root := _build({"runs_cleared": 1, "best_round": 3})
	var title := root.find_child("ProfileTitle", true, false) as Label
	assert_eq(title.text, I18n.t("profile.title"))
	assert_false(_has_cjk(title.text), "英文标题无中文残留")
	for n in root.find_children("*", "Label", true, false):
		var label := n as Label
		if label != null and label.text != "":
			assert_false(_has_cjk(label.text), "en_US 标签无中文残留：%s" % label.text)


func test_house_tab_goes_back_and_collection_tab_routes() -> void:
	var root := _build({})
	var bar := root.find_child("HomeTabBar", true, false) as HomeTabBar
	assert_not_null(bar)
	if bar == null:
		return
	var house := bar.find_child("Tab_house", true, false) as Button
	assert_not_null(house)
	house.pressed.emit()
	assert_eq(int(_rec.get("back", 0)), 1, "点首页 tab 回首页 hook")
	var collection := bar.find_child("Tab_collection", true, false) as Button
	assert_not_null(collection)
	collection.pressed.emit()
	assert_eq(GameRouter.current_route, "collection", "点图鉴 tab 走 collection 路由")


func test_profile_page_route_builds_reads_save_and_back_to_main() -> void:
	var save := GameSave.new()
	var meta: Dictionary = save.load_meta()
	meta["runs_cleared"] = 3
	save.save_meta(meta)
	var packed := load(PROFILE_SCENE) as PackedScene
	assert_not_null(packed)
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	assert_eq(GameRouter.current_route, "profile", "直接跑场景也补记路由")
	assert_true(page is BaseScene)
	assert_eq(
		(page.find_child("ProfileStat_runs_cleared", true, false) as Label).text,
		"3",
		"页面读真实存档 meta"
	)
	var house := page.find_child("Tab_house", true, false) as Button
	assert_not_null(house)
	house.pressed.emit()
	assert_eq(GameRouter.current_route, GameRouter.ROUTE_MAIN, "历史为空点首页回 main 外壳，不崩")
