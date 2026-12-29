extends GutTest

## 图鉴 3★ 收集进度可见化（队列 `codex-star3-progress`）：
## ① Header 副标带 `3★ M`（只计 pool_24 的 star3_units ∩ pool；zh/en；满收集同理）；
## ② 轮播中卡 `CarouselCenterStar3`、图鉴墙卡 `WallStar3_<id>` 仅 is_star3 时建橙金胶囊
##    （复用 make_star3_chip、无描边、star3_badge meta、不遮立绘/名字、与 WallUnseen 同 badges 行）；
## ③ en_US 副标 500 宽不溢出、角标无中文残留；720×1560 布局干净；
## ④ 源码契约：collection_chrome 传 star3、双表 key 占位符对齐。

var _screen_ref: CollectionScreen


func before_each() -> void:
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StoryCopy.reset()


func after_each() -> void:
	I18n.reset()
	GameRouter.reset_for_tests()
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _pool() -> Array:
	return CodexCollection.pool_ids()


func _build(meta: Dictionary = {}) -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	_screen_ref = CollectionScreen.new()
	var root := _screen_ref.build(host, {"meta": meta, "on_back": func() -> void: pass})
	root.visible = true
	return root


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func test_header_subtitle_shows_star3_count() -> void:
	var pool := _pool()
	var page := _build()
	var sub := page.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(sub.text, "24 位伙伴 · 已收集 0 · 3★ 0", "空 meta → 已收集 0 · 3★ 0")
	page.queue_free()
	## 部分收集 + 3★ 达成（池外 id 不计）
	page = _build(
		{
			"seen_units": [str(pool[0]), str(pool[1])],
			"star3_units": [str(pool[0]), "not_a_unit"],
		}
	)
	sub = page.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(sub.text, "24 位伙伴 · 已收集 2 · 3★ 1", "只计 pool_24 的 3★ 达成数")
	page.queue_free()
	## 满收集 + 3★ 达成
	page = _build({"seen_units": pool.duplicate(), "star3_units": [str(pool[0]), str(pool[7])]})
	sub = page.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(sub.text, "24 位伙伴 · 全部收集 · 3★ 2", "满收集文案也带 3★ 数")
	page.queue_free()
	## 坏字段回落 0
	page = _build({"star3_units": "bad"})
	sub = page.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(sub.text, "24 位伙伴 · 已收集 0 · 3★ 0", "坏 star3_units → 0")


func test_wall_card_star3_badge_only_when_reached() -> void:
	var pool := _pool()
	var reached := str(pool[0])
	var page := _build({"seen_units": pool.duplicate(), "star3_units": [reached]})
	await get_tree().process_frame
	var wall := page.find_child("WallCard_%s" % reached, true, false) as Button
	assert_not_null(wall, "图鉴墙首卡")
	var mark := wall.find_child("WallStar3_%s" % reached, true, false) as PanelContainer
	assert_not_null(mark, "达成 3★ 的墙卡有星标胶囊")
	if mark != null:
		assert_true(mark.get_meta("star3_badge", false), "star3_badge meta 标记")
		var label := mark.find_child("Star3Label", true, false) as Label
		assert_eq(label.text, "3★", "短文案 3★")
		var sb := mark.get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(sb)
		if sb != null:
			assert_eq(sb.border_width_left + sb.border_width_top, 0, "胶囊无描边")
			assert_true(sb.bg_color.a >= 0.8, "橙金底不透明")
		assert_true(wall.get_global_rect().encloses(mark.get_global_rect()), "胶囊在墙卡内")
	var badges := wall.find_child("WallBadges_%s" % reached, true, false) as HBoxContainer
	assert_not_null(badges, "badges 行存在")
	if badges != null:
		assert_true(badges.get_combined_minimum_size().x <= wall.size.x, "badges 行不宽于墙卡")
	## 未达成 3★ 的墙卡不建节点、也不建 badges 行（无未遇见）
	var other := str(pool[1])
	var other_card := page.find_child("WallCard_%s" % other, true, false) as Button
	assert_not_null(other_card)
	assert_null(other_card.find_child("WallStar3_%s" % other, true, false), "未达成不建节点")
	assert_null(other_card.find_child("WallBadges_%s" % other, true, false), "无角标不建 badges 行")


func test_wall_card_star3_and_unseen_share_badge_row() -> void:
	var pool := _pool()
	var reached := str(pool[0])
	## 只有 star3_units、没有 seen_units：同一只棋子同时「未遇见 + 已 3★」
	var page := _build({"star3_units": [reached]})
	await get_tree().process_frame
	var wall := page.find_child("WallCard_%s" % reached, true, false) as Button
	var mark := wall.find_child("WallStar3_%s" % reached, true, false) as PanelContainer
	var unseen := wall.find_child("WallUnseen_%s" % reached, true, false) as PanelContainer
	assert_not_null(mark, "3★ 角标在")
	assert_not_null(unseen, "未遇见角标也在")
	if mark != null and unseen != null:
		var badges := mark.get_parent() as HBoxContainer
		assert_eq(badges.name, "WallBadges_%s" % reached, "两枚角标同 badges 行")
		assert_true(badges == unseen.get_parent(), "与未遇见同一行")
		assert_true(wall.get_global_rect().encloses(mark.get_global_rect()), "3★ 角标在卡内")
		assert_true(wall.get_global_rect().encloses(unseen.get_global_rect()), "未遇见角标在卡内")
		assert_false(mark.get_global_rect().intersects(unseen.get_global_rect()), "两枚角标不重叠")


func test_carousel_center_star3_badge_follows_selection() -> void:
	var pool := _pool()
	var reached := str(pool[0])
	var page := _build({"seen_units": pool.duplicate(), "star3_units": [reached]})
	await get_tree().process_frame
	var mark := page.find_child("CarouselCenterStar3", true, false) as PanelContainer
	assert_not_null(mark, "当前中卡达成 3★ → 有星标胶囊")
	if mark != null:
		assert_true(mark.get_meta("star3_badge", false), "star3_badge meta")
		var card := page.find_child("CarouselCenter", true, false) as Panel
		assert_true(card.get_global_rect().encloses(mark.get_global_rect()), "胶囊在中卡内")
		var sprite := page.find_child("CarouselCenterSprite", true, false) as TextureRect
		assert_false(mark.get_global_rect().intersects(sprite.get_global_rect()), "胶囊不遮立绘")
		var name_l := page.find_child("CarouselCenterName", true, false) as Label
		assert_false(mark.get_global_rect().intersects(name_l.get_global_rect()), "胶囊不遮名字")
		assert_almost_eq(sprite.modulate.a, 1.0, 0.001, "立绘不压暗")
	## 切到未达成 3★ 的棋子：中卡不建节点
	_screen_ref._units_view.select_index(1)
	assert_null(page.find_child("CarouselCenterStar3", true, false), "未达成 3★ 中卡不建节点")
	## 切回达成的那只：又有
	_screen_ref._units_view.select_index(0)
	assert_not_null(page.find_child("CarouselCenterStar3", true, false), "切回又有")


func test_en_us_copy_layout_and_no_cjk() -> void:
	var pool := _pool()
	assert_true(I18n.set_locale("en_US"))
	var page := _build({"seen_units": [str(pool[0])], "star3_units": [str(pool[0])]})
	await get_tree().process_frame
	var sub := page.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(sub.text, "24 companions · Collected 1 · 3★ 1", "英文副标带 3★ 数")
	assert_false(_has_cjk(sub.text), "英文副标无中文残留")
	var font := sub.get_theme_font("font")
	var w := font.get_string_size(sub.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	assert_lte(w, sub.size.x, "英文副标不越 500 宽")
	var mark := page.find_child("CarouselCenterStar3", true, false) as PanelContainer
	assert_not_null(mark, "en_US 中卡 3★ 角标")
	if mark != null:
		var label := mark.find_child("Star3Label", true, false) as Label
		assert_eq(label.text, "3★")
		assert_false(_has_cjk(label.text))
		var card := page.find_child("CarouselCenter", true, false) as Panel
		assert_true(card.get_global_rect().encloses(mark.get_global_rect()), "en_US 角标在卡内")
	var wall := page.find_child("WallCard_%s" % str(pool[0]), true, false) as Button
	var wall_mark := wall.find_child("WallStar3_%s" % str(pool[0]), true, false) as PanelContainer
	assert_not_null(wall_mark, "en_US 墙卡 3★ 角标")
	if wall_mark != null:
		assert_true(wall.get_global_rect().encloses(wall_mark.get_global_rect()), "en_US 墙卡角标在卡内")
	## 满收集英文文案
	page.queue_free()
	page = _build({"seen_units": pool.duplicate(), "star3_units": [str(pool[0])]})
	await get_tree().process_frame
	sub = page.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(sub.text, "24 companions · Collection complete · 3★ 1", "英文满收集带 3★")
	assert_false(_has_cjk(sub.text))


func test_source_contract_and_i18n_keys() -> void:
	var chrome_src := FileAccess.get_file_as_string("res://view/collection_chrome.gd")
	var parts_src := FileAccess.get_file_as_string("res://view/codex_units_parts.gd")
	var carousel_src := FileAccess.get_file_as_string("res://view/codex_carousel.gd")
	assert_ne(chrome_src, "")
	assert_true(chrome_src.find("CodexCollection.star3_count(host._meta)") >= 0, "副标读 star3_count")
	assert_true(chrome_src.find('"collected": collected, "star3": star3') >= 0, "副标传 star3 参数")
	assert_true(parts_src.find('"WallStar3_%s" % unit_id') >= 0, "墙卡建 WallStar3_<id>")
	assert_true(parts_src.find('"WallBadges_%s" % unit_id') >= 0, "墙卡 badges 行")
	assert_true(carousel_src.find('"CarouselCenterStar3"') >= 0, "中卡建 CarouselCenterStar3")
	var zh: Dictionary = (
		JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/zh_CN.json")) as Dictionary
	)["strings"]
	var en: Dictionary = (
		JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/en_US.json")) as Dictionary
	)["strings"]
	for key in ["collection.subtitle", "collection.subtitle_full"]:
		assert_true(str(zh.get(key, "")).find("{star3}") >= 0, "zh %s 含 {star3}" % key)
		assert_true(str(en.get(key, "")).find("{star3}") >= 0, "en %s 含 {star3}" % key)
	assert_eq(str(zh.get("collection.star3_short", "")), "3★")
	assert_eq(str(en.get("collection.star3_short", "")), "3★")
	assert_eq(zh.size(), 459, "zh_CN 界面 key 459")
	assert_eq(en.size(), 459, "en_US 界面 key 459")
