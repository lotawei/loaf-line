extends GutTest

## 图鉴页 collection：路由注册 / 24 棋子 + 12 饰品 + 9 羁绊全数据驱动 /
## 标签切换 / 滚动无灰色滚动条 / 返回 / 标题页入口可达。

const COLLECTION_SCENE := "res://view/collection.tscn"
const APP_SHELL := preload("res://view/app_shell.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StoryCopy.reset()


func after_each() -> void:
	GameRouter.reset_for_tests()
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _open_page() -> Control:
	var packed := load(COLLECTION_SCENE) as PackedScene
	assert_not_null(packed)
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	return page


func _label_text(root: Node) -> String:
	var bits: PackedStringArray = PackedStringArray()
	for n in root.find_children("*", "Label", true, false):
		var l := n as Label
		if l != null and l.text != "":
			bits.append(l.text)
	return "\n".join(bits)


func _card_child(card: Node, label_name: String) -> Label:
	return card.find_child(label_name, true, false) as Label


func test_route_registered_and_scene_exists() -> void:
	assert_true(GameRouter.has_route("collection"))
	assert_eq(GameRouter.ROUTE_COLLECTION, "collection")
	assert_eq(GameRouter.scene_path("collection"), COLLECTION_SCENE)
	assert_true(ResourceLoader.exists(COLLECTION_SCENE), "collection 场景须存在")
	assert_false(GameRouter.is_debug_route("collection"), "图鉴页不是调试页")
	assert_eq(str(GameRouter.route_meta("collection").get("title", "")), "图鉴")
	assert_eq(GameRouter.route_for_scene_path(COLLECTION_SCENE), "collection")
	assert_eq(GameRouter.cli_route(PackedStringArray(["--route=collection"])), "collection")


func test_units_tab_lists_all_pool_units_from_data() -> void:
	var page := _open_page()
	await get_tree().process_frame
	assert_eq(GameRouter.current_route, "collection", "直接跑场景也补记路由")
	assert_true(page is BaseScene)
	var scroll := page.find_child("CollectionScroll", true, false) as ScrollContainer
	assert_not_null(scroll, "内容可滚动")
	assert_eq(scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER, "滚动条不显示灰色条")
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var pool := RosterCatalog.pool_ids("pool_24")
	assert_eq(pool.size(), 24)
	for raw_id in pool:
		var uid := str(raw_id)
		var card := page.find_child("UnitCard_%s" % uid, true, false)
		assert_not_null(card, "应有棋子卡 %s" % uid)
		if card == null:
			continue
		var def: Dictionary = catalog.get_unit(uid)
		var name_l := _card_child(card, "UnitName_%s" % uid)
		assert_not_null(name_l, "%s 应显示名字" % uid)
		assert_eq(name_l.text, str(def.get("name", uid)))
		var meta_l := _card_child(card, "UnitMeta_%s" % uid)
		assert_not_null(meta_l)
		var rarity := str(def.get("rarity", "common"))
		assert_true(
			meta_l.text.find(SkillInfoCopy.rarity_label(rarity)) >= 0,
			"%s 稀有度：%s" % [uid, meta_l.text]
		)
		var expect_price := Balance.rarity_price(rarity, 1)
		assert_true(meta_l.text.find("%d 金" % expect_price) >= 0, "%s 价格：%s" % [uid, meta_l.text])
		for star in [1, 2, 3]:
			var sk := _card_child(card, "UnitSkill_%s_%d" % [uid, star])
			assert_not_null(sk, "%s 缺 %d★ 技能文案" % [uid, star])
			if sk != null:
				assert_true(sk.text.find("%d★" % star) >= 0)
				assert_true(sk.text.find("待实装") < 0, "%s %d★ 不得有「待实装」" % [uid, star])
				assert_true(sk.text.length() > 4, "%s %d★ 文案不得为空" % [uid, star])
		var habit_l := _card_child(card, "UnitHabit_%s" % uid)
		assert_not_null(habit_l, "%s 应显示羁绊" % uid)
		if habit_l != null:
			for hid in def.get("habits", []):
				var hname := str(catalog.get_habit(str(hid)).get("name", hid))
				assert_true(habit_l.text.find(hname) >= 0, "%s 缺羁绊 %s" % [uid, hname])
		var line_l := _card_child(card, "UnitLine_%s" % uid)
		assert_not_null(line_l, "%s 应显示赛后一句" % uid)
		if line_l != null:
			assert_eq(line_l.text, StoryCopy.roster_line(uid))
		var tex_rect := card.find_child("UnitSprite_%s" % uid, true, false) as TextureRect
		assert_not_null(tex_rect, "%s 应显示立绘" % uid)
		if tex_rect != null:
			assert_not_null(tex_rect.texture, "%s 立绘纹理为空" % uid)
	assert_eq(_label_text(page).find("待实装"), -1, "整页不得出现「待实装」")


func test_items_tab_lists_all_items_with_benefit_cost_price() -> void:
	var page := _open_page()
	await get_tree().process_frame
	var tab := page.find_child("BtnTab_items", true, false) as Button
	assert_not_null(tab, "应有饰品标签")
	tab.pressed.emit()
	await get_tree().process_frame
	var items := ItemCatalog.new()
	items.load_all()
	var ids := items.all_ids()
	assert_eq(ids.size(), 12)
	var text := _label_text(page)
	for item_id in ids:
		var card := page.find_child("ItemCard_%s" % item_id, true, false)
		assert_not_null(card, "应有饰品卡 %s" % item_id)
		if card == null:
			continue
		var def: Dictionary = items.get_item(item_id)
		var name_l := _card_child(card, "ItemName_%s" % item_id)
		assert_eq(name_l.text, str(def.get("name", item_id)))
		var meta_l := _card_child(card, "ItemMeta_%s" % item_id)
		assert_true(meta_l.text.find("%d 金" % int(def.get("price", 0))) >= 0)
		var kind_label := "饰品" if str(def.get("kind", "")) == "trinket" else "零食"
		assert_true(meta_l.text.find(kind_label) >= 0)
		var benefit_l := _card_child(card, "ItemBenefit_%s" % item_id)
		assert_eq(benefit_l.text, str(def.get("benefit", "")))
		var cost_l := _card_child(card, "ItemCost_%s" % item_id)
		var raw_cost := str(def.get("cost", ""))
		if raw_cost != "":
			assert_true(cost_l.text.find(raw_cost) >= 0, "%s 代价：%s" % [item_id, cost_l.text])
		var icon := card.find_child("ItemIcon_%s" % item_id, true, false) as TextureRect
		assert_not_null(icon, "%s 应有图标" % item_id)
		if icon != null:
			assert_not_null(icon.texture, "%s 图标纹理为空" % item_id)
	assert_true(text.find("创可贴") >= 0)
	assert_true(text.find("公园长椅") >= 0)
	assert_true(text.find("小鱼干") >= 0)


func test_habits_tab_lists_nine_habits_with_two_tiers() -> void:
	var page := _open_page()
	await get_tree().process_frame
	var tab := page.find_child("BtnTab_habits", true, false) as Button
	assert_not_null(tab, "应有羁绊标签")
	tab.pressed.emit()
	await get_tree().process_frame
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var ids := catalog.habit_ids()
	assert_eq(ids.size(), 9)
	for hid in ids:
		var card := page.find_child("HabitCard_%s" % hid, true, false)
		assert_not_null(card, "应有羁绊卡 %s" % hid)
		if card == null:
			continue
		var def: Dictionary = catalog.get_habit(hid)
		var name_l := _card_child(card, "HabitName_%s" % hid)
		assert_eq(name_l.text, str(def.get("name", hid)))
		var blurb_l := _card_child(card, "HabitDesc_%s" % hid)
		assert_eq(blurb_l.text, str(def.get("blurb", "")))
		var tiers: Array = def.get("tiers", [])
		assert_eq(tiers.size(), 2, "%s 两档效果" % hid)
		for i in tiers.size():
			var tier: Dictionary = tiers[i]
			var tier_l := _card_child(card, "HabitTier_%s_%d" % [hid, i])
			assert_not_null(tier_l, "%s 缺第 %d 档文案" % [hid, i + 1])
			if tier_l != null:
				assert_true(tier_l.text.find("%d 只" % int(tier.get("count", 0))) >= 0)
				assert_true(tier_l.text.find(str(tier.get("name", ""))) >= 0)
				assert_true(tier_l.text.find(str(tier.get("desc", ""))) >= 0)
	assert_true(_label_text(page).find("午睡俱乐部") >= 0)


func test_tab_switch_swaps_visible_cards() -> void:
	var page := _open_page()
	await get_tree().process_frame
	var units_btn := page.find_child("BtnTab_units", true, false) as Button
	var items_btn := page.find_child("BtnTab_items", true, false) as Button
	var habits_btn := page.find_child("BtnTab_habits", true, false) as Button
	assert_not_null(units_btn)
	assert_not_null(items_btn)
	assert_not_null(habits_btn)
	assert_not_null(page.find_child("UnitCard_snore_cotton", true, false))
	assert_eq(items_btn.text.find("12") >= 0, true, "饰品标签带数量：%s" % items_btn.text)
	assert_eq(habits_btn.text.find("9") >= 0, true, "羁绊标签带数量：%s" % habits_btn.text)
	assert_eq(units_btn.text.find("24") >= 0, true, "棋子标签带数量：%s" % units_btn.text)
	habits_btn.pressed.emit()
	await get_tree().process_frame
	assert_not_null(page.find_child("HabitCard_nap", true, false))
	assert_null(page.find_child("UnitCard_snore_cotton", true, false), "切页后旧卡片清掉")
	units_btn.pressed.emit()
	await get_tree().process_frame
	assert_not_null(page.find_child("UnitCard_snore_cotton", true, false))
	assert_null(page.find_child("HabitCard_nap", true, false))


func test_back_button_returns_to_main() -> void:
	GameRouter.to_scene("main")
	GameRouter.to_scene("collection")
	var page := _open_page()
	await get_tree().process_frame
	var back := page.find_child("BtnCollectionBack", true, false) as Button
	assert_not_null(back)
	back.pressed.emit()
	await get_tree().process_frame
	assert_eq(GameRouter.current_route, "main", "图鉴返回回主流程")


func test_title_screen_has_collection_entry() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	var btn := shell.find_child("BtnCollection", true, false) as Button
	assert_not_null(btn, "标题页应有图鉴入口")
	assert_eq(btn.text, "图鉴")
	btn.pressed.emit()
	await get_tree().process_frame
	assert_eq(GameRouter.current_route, "collection", "点图鉴进图鉴页")
