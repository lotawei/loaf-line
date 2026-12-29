extends GutTest

## view/collection_cards.gd（从 view/collection_screen.gd 迁出的饰品 / 羁绊 / 手记卡构建块）直测
## + CollectionScreen 薄委托 / 源码契约。
## 行为 / 文案 / 样式 / 节点名与原实现一致：不新增 public 入口、不改布局参数。

const VIEW_SRC := "res://view/collection_screen.gd"
const CARDS_SRC := "res://view/collection_cards.gd"


func before_each() -> void:
	I18n.reset()
	StoryCopy.reset()


func after_each() -> void:
	I18n.reset()
	StoryCopy.reset()


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _items() -> ItemCatalog:
	var items := ItemCatalog.new()
	items.load_all()
	return items


func _fresh_host(catalog: UnitCatalog, meta: Dictionary = {}) -> CollectionScreen:
	var host := CollectionScreen.new()
	host._catalog = catalog
	host._items = _items()
	host._meta = meta
	return host


func _find_label(card: Node, node_name: String) -> Label:
	return card.find_child(node_name, true, false) as Label


func test_journal_card_unlocked_and_locked_baseline() -> void:
	var catalog := _catalog()
	var entries := UnlockTable.entries()
	assert_eq(entries.size(), 5)
	var unlocked_entry: Dictionary = entries[0]
	var locked_entry: Dictionary = entries[2]
	var host := _fresh_host(catalog, {"runs_cleared": 1})
	var open_card := CollectionCards.make_journal_card(host, unlocked_entry)
	add_child_autofree(open_card)
	var entry_id := str(unlocked_entry.get("id", ""))
	assert_eq(open_card.name, "JournalCard_%s" % entry_id)
	assert_eq(open_card.mouse_filter, Control.MOUSE_FILTER_PASS)
	var sb := (open_card as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb)
	var open_title := _find_label(open_card, "JournalTitle_%s" % entry_id)
	assert_not_null(open_title)
	if open_title != null:
		assert_eq(open_title.text, str(unlocked_entry.get("title", "")))
		assert_eq(open_title.get_theme_color("font_color"), UiArt.COL_INK)
	var status := _find_label(open_card, "JournalStatus_%s" % entry_id)
	assert_not_null(status)
	if status != null:
		assert_eq(status.text, I18n.t("collection.unlocked"))
		assert_eq(status.get_theme_color("font_color"), UiArt.COL_TEAL_DK)
	var body := _find_label(open_card, "JournalBody_%s" % entry_id)
	assert_not_null(body)
	if body != null:
		assert_eq(body.text, str(unlocked_entry.get("body", "")))
	assert_not_null(open_card.find_child("JournalSprite_%s" % entry_id, true, false), "已解锁显示立绘")

	var locked_host := _fresh_host(catalog, {})
	var locked_card := CollectionCards.make_journal_card(locked_host, locked_entry)
	add_child_autofree(locked_card)
	var locked_id := str(locked_entry.get("id", ""))
	var lsb := (locked_card as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(lsb)
	if lsb != null:
		assert_true(lsb.bg_color.a > 0.95, "锁定卡用不透明纸底")
		assert_eq(lsb.border_width_left + lsb.border_width_top, 0, "无描边")
	assert_null(locked_card.find_child("JournalSprite_%s" % locked_id, true, false))
	assert_null(locked_card.find_child("JournalBody_%s" % locked_id, true, false))
	var locked_status := _find_label(locked_card, "JournalStatus_%s" % locked_id)
	assert_not_null(locked_status)
	if locked_status != null:
		assert_eq(
			locked_status.text,
			I18n.t("collection.locked", {"progress": UnlockTable.progress_text(locked_entry, {})})
		)
	var locked_title := _find_label(locked_card, "JournalTitle_%s" % locked_id)
	if locked_title != null:
		assert_eq(locked_title.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.55))


func test_item_card_nodes_copy_and_icon() -> void:
	var catalog := _catalog()
	var host := _fresh_host(catalog)
	var items: ItemCatalog = host._items
	var ids := items.all_ids()
	assert_eq(ids.size(), 12)
	var item_id := str(ids[0])
	var def: Dictionary = items.get_item(item_id)
	var card := CollectionCards.make_item_card(host, item_id)
	add_child_autofree(card)
	assert_eq(card.name, "ItemCard_%s" % item_id)
	var sb := (card as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb)
	if sb != null:
		assert_eq(sb.border_width_left + sb.border_width_top, 0, "无描边")
	var name_l := _find_label(card, "ItemName_%s" % item_id)
	assert_not_null(name_l)
	if name_l != null:
		assert_eq(name_l.text, str(def.get("name", item_id)))
		assert_eq(name_l.get_theme_font_size("font_size"), UiThemeConfig.font_size("h2"))
	var meta_l := _find_label(card, "ItemMeta_%s" % item_id)
	assert_not_null(meta_l)
	if meta_l != null:
		assert_true(meta_l.text.find("%d 金" % int(def.get("price", 0))) >= 0)
	var benefit_l := _find_label(card, "ItemBenefit_%s" % item_id)
	assert_not_null(benefit_l)
	if benefit_l != null:
		assert_eq(benefit_l.text, str(def.get("benefit", "")))
		assert_eq(benefit_l.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	var cost_text := str(def.get("cost", ""))
	var cost_l := _find_label(card, "ItemCost_%s" % item_id)
	if cost_text != "":
		assert_not_null(cost_l, "%s 有代价行" % item_id)
		if cost_l != null:
			assert_true(cost_l.text.find(cost_text) >= 0)
			assert_eq(cost_l.get_theme_color("font_color"), UiArt.COL_PINK)
	else:
		assert_null(cost_l)
	var icon := card.find_child("ItemIcon_%s" % item_id, true, false) as TextureRect
	assert_not_null(icon)
	if icon != null:
		assert_eq(icon.custom_minimum_size, Vector2(72, 72))
		assert_not_null(icon.texture)


func test_habit_card_nodes_and_tiers_with_bad_tier_skip() -> void:
	var catalog := _catalog()
	var host := _fresh_host(catalog)
	var habit_id := str(catalog.habit_ids()[0])
	var def: Dictionary = catalog.get_habit(habit_id)
	var card := CollectionCards.make_habit_card(host, habit_id)
	add_child_autofree(card)
	assert_eq(card.name, "HabitCard_%s" % habit_id)
	var name_l := _find_label(card, "HabitName_%s" % habit_id)
	assert_not_null(name_l)
	if name_l != null:
		assert_eq(name_l.text, str(def.get("name", habit_id)))
	var desc_l := _find_label(card, "HabitDesc_%s" % habit_id)
	assert_not_null(desc_l)
	if desc_l != null:
		assert_eq(desc_l.text, str(def.get("blurb", "")))
	var tiers: Array = def.get("tiers", [])
	assert_eq(tiers.size(), 2)
	for i in tiers.size():
		var tier: Dictionary = tiers[i]
		var tier_l := _find_label(card, "HabitTier_%s_%d" % [habit_id, i])
		assert_not_null(tier_l)
		if tier_l != null:
			assert_true(tier_l.text.find(str(tier.get("name", ""))) >= 0)
			assert_eq(tier_l.get_theme_color("font_color"), UiArt.COL_TEAL_DK)

	## 坏数据：未知名 habit 走 get_habit 空表兜底，不崩且节点名仍按 id
	var unknown_card := CollectionCards.make_habit_card(host, "no_such_habit")
	add_child_autofree(unknown_card)
	assert_eq(unknown_card.name, "HabitCard_no_such_habit")
	assert_not_null(_find_label(unknown_card, "HabitName_no_such_habit"))
	assert_null(unknown_card.find_child("HabitTier_no_such_habit_0", true, false))


func test_thin_delegates_match_helper_nodes() -> void:
	var catalog := _catalog()
	var host := _fresh_host(catalog, {"runs_cleared": 3})
	var entry: Dictionary = UnlockTable.entries()[0]
	var via_view_j := host._make_journal_card(entry)
	var via_helper_j := CollectionCards.make_journal_card(host, entry)
	assert_eq(via_view_j.name, via_helper_j.name)
	assert_eq(via_view_j.name, "JournalCard_first_clear")
	add_child_autofree(via_view_j)
	add_child_autofree(via_helper_j)
	assert_eq(
		_find_label(via_view_j, "JournalTitle_first_clear").text,
		_find_label(via_helper_j, "JournalTitle_first_clear").text
	)
	var probe := host._body_label("ProbeBody")
	assert_eq(probe.name, "ProbeBody")
	assert_eq(probe.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.86))
	probe.free()
	var item_id := str(host._items.all_ids()[0])
	var via_view_i := host._make_item_card(item_id)
	var via_helper_i := CollectionCards.make_item_card(host, item_id)
	assert_eq(via_view_i.name, via_helper_i.name)
	assert_eq(via_view_i.name, "ItemCard_%s" % item_id)
	add_child_autofree(via_view_i)
	add_child_autofree(via_helper_i)
	assert_eq(
		_find_label(via_view_i, "ItemBenefit_%s" % item_id).text,
		_find_label(via_helper_i, "ItemBenefit_%s" % item_id).text
	)
	var habit_id := str(host._catalog.habit_ids()[0])
	var via_view_h := host._make_habit_card(habit_id)
	var via_helper_h := CollectionCards.make_habit_card(host, habit_id)
	assert_eq(via_view_h.name, via_helper_h.name)
	assert_eq(via_view_h.name, "HabitCard_%s" % habit_id)
	add_child_autofree(via_view_h)
	add_child_autofree(via_helper_h)
	assert_eq(
		_find_label(via_view_h, "HabitName_%s" % habit_id).text,
		_find_label(via_helper_h, "HabitName_%s" % habit_id).text
	)

	## 源码契约：薄委托一行委托 helper + collection_screen ≤470 行 + helper 不反向引用宿主
	var src := FileAccess.get_file_as_string(VIEW_SRC)
	for needle in [
		"func _make_journal_card(entry: Dictionary) -> Control:",
		"CollectionCards.make_journal_card(self, entry)",
		"CollectionCards.make_item_card(self, item_id)",
		"CollectionCards.body_label(node_name)",
		"CollectionCards.make_habit_card(self, habit_id)",
	]:
		assert_ne(src.find(needle), -1, "宿主薄委托：%s" % needle)
	assert_true(src.split("\n").size() <= 470, "collection_screen.gd ≤470 行")
	var helper_src := FileAccess.get_file_as_string(CARDS_SRC)
	assert_eq(helper_src.find("CollectionScreen"), -1, "helper 不反向引用宿主 class_name")


func test_journal_empty_entries_degrade_without_crash() -> void:
	var host := _fresh_host(_catalog())
	var page_card := CollectionCards.make_journal_card(host, {})
	add_child_autofree(page_card)
	assert_not_null(page_card.find_child("JournalTitle_", true, false), "缺字段仍按空 id 建卡不崩")
	var src := FileAccess.get_file_as_string("res://view/collection_list.gd")
	assert_ne(
		src.find("CollectionCards.populate_list(host, cards)"),
		-1,
		"非棋子分段列表（含空手记表降级）走 CollectionCards.populate_list（列表重建块在 collection_list.gd）"
	)
	var cards_src := FileAccess.get_file_as_string(CARDS_SRC)
	assert_ne(cards_src.find("JournalEmpty"), -1, "空手记表降级节点仍在 CollectionCards.populate_list")
