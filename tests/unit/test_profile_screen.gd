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


func _build_sized(host_size: Vector2, meta: Dictionary = {}) -> Control:
	var host := Control.new()
	host.name = "ProfileSizeHost"
	host.size = host_size
	add_child_autofree(host)
	_screen = ProfileScreen.new()
	var root := _screen.build(host, {"meta": meta, "on_back": func() -> void: pass})
	root.visible = true
	for _i in 3:
		await get_tree().process_frame
	return root


func _cards(root: Control) -> Array:
	var out: Array = []
	for card_name in ["ProfileCard_battle", "ProfileCard_daily", "ProfileCard_journal"]:
		out.append(root.find_child(card_name, true, false) as Control)
	return out


func _assert_card_layout_at_720(root: Control, ctx: String) -> void:
	var view := Rect2(Vector2.ZERO, Vector2(720, 1560))
	var prev_bottom := -1.0
	for card_node in _cards(root):
		var card := card_node as Control
		assert_not_null(card, "%s 纸卡存在" % ctx)
		if card == null:
			continue
		var cr: Rect2 = card.get_global_rect()
		assert_true(
			view.grow(1.0).encloses(cr), "%s %s 卡不出 720×1560（%s）" % [ctx, card.name, str(cr)]
		)
		assert_gte(cr.position.y, prev_bottom + 16.0, "%s %s 与上一张卡间距 ≥16px" % [ctx, card.name])
		prev_bottom = cr.end.y
		var tiles: Array = []
		for node in card.find_children("ProfileTile_*", "Panel", true, false):
			var tile := node as Control
			if tile == null or not tile.is_visible_in_tree():
				continue
			tiles.append(tile)
			var tr: Rect2 = tile.get_global_rect()
			assert_true(
				cr.grow(0.5).encloses(tr),
				"%s %s 不出卡（tile=%s card=%s）" % [ctx, tile.name, str(tr), str(cr)]
			)
			var value := tile.find_child("ProfileStat_*", true, false) as Label
			var caption := tile.find_child("ProfileStatLabel_*", true, false) as Label
			assert_not_null(value, "%s %s 有数值" % [ctx, tile.name])
			assert_not_null(caption, "%s %s 有标签" % [ctx, tile.name])
			if value != null and caption != null:
				var vr: Rect2 = value.get_global_rect()
				var lr: Rect2 = caption.get_global_rect()
				assert_lte(vr.end.y, lr.position.y + 0.5, "%s %s 数值不与标签纵向重叠" % [ctx, tile.name])
				assert_true(
					tr.grow(0.5).encloses(vr),
					"%s %s 数值在块内（v=%s t=%s）" % [ctx, tile.name, str(vr), str(tr)]
				)
				assert_true(
					tr.grow(0.5).encloses(lr),
					"%s %s 标签在块内（l=%s t=%s）" % [ctx, tile.name, str(lr), str(tr)]
				)
		for i in tiles.size():
			for j in range(i + 1, tiles.size()):
				var a_node := tiles[i] as Control
				var b_node := tiles[j] as Control
				var a: Rect2 = a_node.get_global_rect()
				var b: Rect2 = b_node.get_global_rect()
				assert_false(a.intersects(b), "%s 数据块不重叠：%s / %s" % [ctx, a_node.name, b_node.name])
	var bar := root.find_child("HomeTabBar", true, false) as Control
	assert_not_null(bar, "%s 底部 tab 栏存在" % ctx)
	if bar != null:
		var br: Rect2 = bar.get_global_rect()
		assert_true(view.encloses(br.grow(1.0)), "%s 底部 tab 栏不出屏（%s）" % [ctx, str(br)])
		assert_gte(br.position.y, prev_bottom, "%s 底部 tab 栏不压最后一张卡" % ctx)
	var title := root.find_child("ProfileTitle", true, false) as Label
	var subtitle := root.find_child("ProfileSubtitle", true, false) as Label
	assert_not_null(title)
	assert_not_null(subtitle)
	if title != null and subtitle != null:
		assert_true(view.encloses(title.get_global_rect().grow(1.0)), "%s 标题不出屏" % ctx)
		assert_true(view.encloses(subtitle.get_global_rect().grow(1.0)), "%s 副标不出屏" % ctx)


func test_cards_tiles_labels_fit_720x1560_without_overlap() -> void:
	for locale in ["zh_CN", "en_US"]:
		assert_true(I18n.set_locale(locale))
		var meta := {
			"runs_cleared": 4,
			"runs_lost": 2,
			"runs_started": 7,
			"best_round": 5,
			"daily_best": {"2026-12-22": {"cleared": true, "rounds": 6}},
		}
		var root := await _build_sized(Vector2(720, 1560), meta)
		_assert_card_layout_at_720(root, locale)


func test_en_us_labels_fit_own_rects() -> void:
	assert_true(I18n.set_locale("en_US"))
	var meta := {"runs_cleared": 4, "runs_lost": 2, "runs_started": 7, "best_round": 5}
	var root := await _build_sized(Vector2(720, 1560), meta)
	for node in root.find_children("*", "Label", true, false):
		var label := node as Label
		if label == null or not label.is_visible_in_tree() or label.text == "":
			continue
		assert_false(_has_cjk(label.text), "en_US 无中文残留：%s" % label.text)
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.clip_text:
			continue
		var font := label.get_theme_font("font")
		var fs := label.get_theme_font_size("font_size")
		assert_not_null(font, "label 有字体：%s" % label.name)
		if font != null:
			var tw := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			assert_lte(
				tw,
				label.size.x + 1.5,
				"en_US 文本宽不超自身矩形：%s（%.1f > %.1f，%s）" % [label.name, tw, label.size.x, label.text]
			)


func test_profile_cards_and_tiles_have_no_border() -> void:
	var root := await _build_sized(Vector2(720, 1560), {})
	for card_node in _cards(root):
		var card := card_node as Panel
		assert_not_null(card, "纸卡存在")
		if card == null:
			continue
		var sb := card.get_theme_stylebox("panel")
		assert_true(sb is StyleBoxFlat, "%s 纸卡是 StyleBoxFlat" % card.name)
		if sb is StyleBoxFlat:
			var flat := sb as StyleBoxFlat
			assert_eq(
				[
					flat.border_width_left,
					flat.border_width_top,
					flat.border_width_right,
					flat.border_width_bottom
				],
				[0, 0, 0, 0],
				"%s 纸卡无描边（视觉红线）" % card.name
			)
	for node in root.find_children("ProfileTile_*", "Panel", true, false):
		var tile := node as Panel
		if tile == null or not tile.is_visible_in_tree():
			continue
		var sb2 := tile.get_theme_stylebox("panel")
		assert_true(sb2 is StyleBoxFlat, "%s 数据块是 StyleBoxFlat" % tile.name)
		if sb2 is StyleBoxFlat:
			var flat2 := sb2 as StyleBoxFlat
			assert_eq(
				[
					flat2.border_width_left,
					flat2.border_width_top,
					flat2.border_width_right,
					flat2.border_width_bottom
				],
				[0, 0, 0, 0],
				"%s 数据块无描边" % tile.name
			)
