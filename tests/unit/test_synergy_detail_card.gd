extends GutTest

## view/synergy_detail_card.gd（从 view/synergy_bar.gd 迁出的羁绊详情卡构建块）直测 + SynergyBar 薄委托 / 源码契约。
## 行为 / 文案 / 样式 / 节点名与原实现一致：不新增 public 入口、不改布局参数。

const BAR_SRC := "res://view/synergy_bar.gd"
const CARD_SRC := "res://view/synergy_detail_card.gd"


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _host() -> SynergyBar:
	var parent := Control.new()
	add_child_autofree(parent)
	var bar := SynergyBar.new()
	bar.setup(parent, _catalog())
	return bar


func _entry(state: String) -> Dictionary:
	return {
		"id": "nap",
		"name": "午睡",
		"blurb": "一起打盹",
		"state": state,
		"count": 1 if state == SynergyModel.STATE_NEAR else 2,
		"first_need": 2,
		"active_tier": 2 if state == SynergyModel.STATE_ACTIVE else 0,
		"next_tier": 4 if state == SynergyModel.STATE_ACTIVE else 0,
		"tiers":
		[
			{"count": 2, "name": "小憩", "desc": "两只好打盹", "active": state == "active"},
			{"count": 4, "name": "酣睡", "desc": "四只睡得香", "active": false},
		],
		"units": ["呼噜棉棉", "猫头鹰歪头"],
	}


func test_rebuild_detail_builds_nodes_and_copy() -> void:
	var bar := _host()
	SynergyDetailCard.rebuild_detail(bar, _entry(SynergyModel.STATE_NEAR))
	var body: VBoxContainer = bar._detail_body
	var title := body.find_child("DetailTitle", true, false) as Label
	assert_not_null(title, "详情标题节点")
	if title != null:
		assert_eq(title.text, "午睡")
	var blurb := body.find_child("DetailBlurb", true, false) as Label
	assert_not_null(blurb, "有 blurb 才建 DetailBlurb")
	if blurb != null:
		assert_eq(blurb.text, "一起打盹")
	var close_btn := body.find_child("DetailClose", true, false) as Button
	assert_not_null(close_btn, "关闭按钮")
	if close_btn != null:
		assert_eq(close_btn.text, I18n.t("synergy.close"))
	assert_not_null(body.find_child("DetailStatusBox", true, false), "状态盒")
	assert_not_null(body.find_child("TierDesc_2", true, false) as Label)
	assert_not_null(body.find_child("TierDesc_4", true, false) as Label)
	var desc4 := body.find_child("TierDesc_4", true, false) as Label
	if desc4 != null:
		assert_eq(desc4.text, "四只睡得香")
	var units_l := body.find_child("DetailUnits", true, false) as Label
	assert_not_null(units_l, "携带棋子行")
	if units_l != null:
		var want := I18n.t(
			"synergy.units_line",
			{"names": I18n.t("synergy.list_sep").join(PackedStringArray(["呼噜棉棉", "猫头鹰歪头"]))}
		)
		assert_eq(units_l.text, want)
	# 重复重建先清旧子节点（不叠两层）
	SynergyDetailCard.rebuild_detail(bar, _entry(SynergyModel.STATE_ACTIVE))
	var titles := 0
	for child in body.get_children():
		if child.find_child("DetailTitle", true, false) != null:
			titles += 1
	assert_eq(titles, 1, "重建只留一份详情内容")
	# 关闭按钮接 host.close_detail：打开后点关闭隐藏详情卡
	bar._detail_id = "nap"
	bar._detail_card.visible = true
	var close2 := body.find_child("DetailClose", true, false) as Button
	close2.pressed.emit()
	assert_false(bar.is_detail_open(), "关闭按钮走 SynergyBar.close_detail")


func test_status_box_three_states_and_near_tag() -> void:
	var bar := _host()
	var active := SynergyDetailCard.make_status_box(bar, _entry(SynergyModel.STATE_ACTIVE))
	assert_eq(active.name, "DetailStatusBox")
	assert_not_null(active.find_child("DetailStatusCheck", true, false), "已激活带亮黄勾")
	assert_null(active.find_child("DetailNearTag", true, false), "已激活无「差1」标")
	var active_sb := active.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(active_sb.bg_color, UiArt.COL_WOOD_DK, "已激活实心深木底")
	var active_status := active.find_child("DetailStatus", true, false) as Label
	assert_eq(
		active_status.text, SynergyDetailCard.progress_line(_entry(SynergyModel.STATE_ACTIVE))
	)
	var near := SynergyDetailCard.make_status_box(bar, _entry(SynergyModel.STATE_NEAR))
	assert_null(near.find_child("DetailStatusCheck", true, false))
	var near_tag := near.find_child("DetailNearTag", true, false) as Label
	assert_not_null(near_tag, "差 1 带「差1」小胶囊")
	if near_tag != null:
		assert_eq(near_tag.text, I18n.t("synergy.near_tag"))
	var near_sb := near.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(near_sb.bg_color, Color(UiArt.COL_PAPER_MID, 0.62), "差 1 淡底")
	var idle_entry := _entry(SynergyModel.STATE_IDLE)
	idle_entry["count"] = 0
	var idle := SynergyDetailCard.make_status_box(bar, idle_entry)
	assert_null(idle.find_child("DetailStatusCheck", true, false))
	assert_null(idle.find_child("DetailNearTag", true, false), "灰态无「差1」标")
	var idle_sb := idle.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(idle_sb.bg_color, Color(UiArt.COL_PAPER_MID, 0.45), "灰态更淡底")
	var idle_status := idle.find_child("DetailStatus", true, false) as Label
	assert_eq(idle_status.text, I18n.t("synergy.progress_plain", {"count": 0, "need": 2}))


func test_tier_row_active_and_inactive() -> void:
	var bar := _host()
	var td_on := {"count": 2, "name": "小憩", "desc": "两只好打盹", "active": true}
	var row_on := SynergyDetailCard.make_tier_row(bar, td_on)
	var head_on := row_on.get_child(0).get_child(0) as HBoxContainer
	var title_on := head_on.get_child(0) as Label
	assert_eq(title_on.text, I18n.t("synergy.tier_title", {"count": 2, "name": "小憩"}))
	var state_on := head_on.get_child(1) as Label
	assert_eq(state_on.text, I18n.t("synergy.tier_active"), "激活档写「已激活」")
	assert_eq(state_on.get_theme_color("font_color"), UiArt.COL_LEAF_DK)
	var desc_on := row_on.find_child("TierDesc_2", true, false) as Label
	assert_not_null(desc_on)
	if desc_on != null:
		assert_eq(desc_on.text, "两只好打盹")
		assert_eq(desc_on.get_theme_color("font_color"), UiArt.COL_INK)
	var td_off := {"count": 4, "name": "酣睡", "desc": "四只睡得香", "active": false}
	var row_off := SynergyDetailCard.make_tier_row(bar, td_off)
	var head_off := row_off.get_child(0).get_child(0) as HBoxContainer
	var state_off := head_off.get_child(1) as Label
	assert_eq(state_off.text, I18n.t("synergy.tier_inactive"), "未激活档写「未激活」")
	assert_eq(state_off.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.45))
	var desc_off := row_off.find_child("TierDesc_4", true, false) as Label
	assert_not_null(desc_off)
	if desc_off != null:
		assert_eq(desc_off.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.45))
	var on_sb := row_on.get_theme_stylebox("panel") as StyleBox
	assert_eq(on_sb, UiArt.flat_style("chip_paper", 10, 6, 10, 6), "激活档 chip_paper 无描边样式")


func test_progress_line_four_templates() -> void:
	var active_next := {
		"state": SynergyModel.STATE_ACTIVE,
		"count": 2,
		"first_need": 2,
		"active_tier": 2,
		"next_tier": 4,
	}
	assert_eq(
		SynergyDetailCard.progress_line(active_next),
		I18n.t("synergy.progress_active_next", {"count": 2, "active": 2, "next": 4, "gap": 2}),
		"已激活且还有下一档"
	)
	var active_max := {
		"state": SynergyModel.STATE_ACTIVE,
		"count": 4,
		"first_need": 2,
		"active_tier": 4,
		"next_tier": 0,
	}
	assert_eq(
		SynergyDetailCard.progress_line(active_max),
		I18n.t("synergy.progress_active_max", {"count": 4, "active": 4}),
		"已激活满档"
	)
	var near := {
		"state": SynergyModel.STATE_NEAR,
		"count": 1,
		"first_need": 2,
		"active_tier": 0,
		"next_tier": 0
	}
	assert_eq(
		SynergyDetailCard.progress_line(near),
		I18n.t("synergy.progress_near", {"count": 1, "need": 2, "tier": 2}),
		"差 1 模板"
	)
	var plain := {
		"state": SynergyModel.STATE_IDLE,
		"count": 0,
		"first_need": 2,
		"active_tier": 0,
		"next_tier": 0,
	}
	assert_eq(
		SynergyDetailCard.progress_line(plain),
		I18n.t("synergy.progress_plain", {"count": 0, "need": 2}),
		"灰态模板"
	)
	# SynergyBar 私有 _progress_line 是薄委托，同一结果
	var bar := _host()
	assert_eq(bar._progress_line(near), SynergyDetailCard.progress_line(near))


func test_thin_delegates_and_source_contract() -> void:
	var bar_src := FileAccess.get_file_as_string(BAR_SRC)
	var card_src := FileAccess.get_file_as_string(CARD_SRC)
	assert_ne(bar_src, "", "读到 synergy_bar.gd")
	assert_ne(card_src, "", "读到 synergy_detail_card.gd")
	assert_ne(card_src.find("class_name SynergyDetailCard"), -1)
	assert_eq(
		bar_src.find("SynergyDetailCard.rebuild_detail(self, entry)"),
		bar_src.rfind("SynergyDetailCard.rebuild_detail(self, entry)"),
		"rebuild_detail 只有一处薄委托"
	)
	for needle in [
		"SynergyDetailCard.rebuild_detail(self, entry)",
		"SynergyDetailCard.make_status_box(self, entry)",
		"SynergyDetailCard.make_tier_row(self, td)",
		"SynergyDetailCard.progress_line(entry)",
	]:
		assert_ne(bar_src.find(needle), -1, "SynergyBar 保留薄委托：%s" % needle)
	var card_lines := card_src.split("\n").size()
	assert_true(card_lines > 100, "helper 承接了详情卡构建块（实际 %d 行）" % card_lines)
	var bar_lines := bar_src.split("\n").size()
	assert_true(bar_lines <= 720, "synergy_bar.gd 降到 ≤720 行（实际 %d）" % bar_lines)
	var re := RegEx.new()
	re.compile("(:\\s*SynergyBar\\b|->\\s*SynergyBar\\b|\\bSynergyBar\\.)")
	assert_null(re.search(card_src), "helper 不反向引用 SynergyBar（避免 class_name 循环）")
	# 原实现里不该再留详情卡构建体
	assert_eq(bar_src.find("DetailStatusBox"), -1, "详情卡节点构建已全部迁出")
	assert_eq(bar_src.find("TierDesc_"), -1, "tier 行构建已迁出")
