extends GutTest

## view/synergy_bar_parts.gd（从 view/synergy_bar.gd 迁出的 chip / 全览卡 / 横幅构建块与静态样式）直测
## + SynergyBar 薄委托 / 常量别名 / 源码契约。行为 / 文案 / 样式 / 节点名与原实现一致。

const BAR_SRC := "res://view/synergy_bar.gd"
const PARTS_SRC := "res://view/synergy_bar_parts.gd"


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


func _entry(habit_id: String, state: String, count: int = 1) -> Dictionary:
	var active := state == SynergyModel.STATE_ACTIVE
	return {
		"id": habit_id,
		"name": "羁绊_%s" % habit_id,
		"blurb": "测试用",
		"state": state,
		"count": count,
		"first_need": 2,
		"active_tier": 2 if active else 0,
		"next_tier": 4 if active else 0,
		"tiers": [{"count": 2, "name": "小憩", "desc": "两只好打盹", "active": active}],
		"units": ["呼噜棉棉"],
	}


func _analysis(entries: Array) -> Dictionary:
	var by_habit := {}
	for e in entries:
		by_habit[str((e as Dictionary).get("id", ""))] = e
	return {"entries": entries, "all": entries, "by_habit": by_habit}


func _ids(entries: Array) -> Array:
	var ids: Array = []
	for e in entries:
		ids.append(str((e as Dictionary).get("id", "")))
	return ids


func test_make_chip_active_and_near_baseline() -> void:
	var bar := _host()
	var active_entry := _entry("laoyoutiao", SynergyModel.STATE_ACTIVE, 2)
	var near_entry := _entry("nap", SynergyModel.STATE_NEAR, 1)
	bar._analysis = _analysis([active_entry, near_entry])

	var active_chip := SynergyBarParts.make_chip(bar, active_entry)
	bar._chips_host.add_child(active_chip)
	assert_eq(active_chip.name, "Chip_laoyoutiao")
	assert_eq(str(active_chip.get_meta("habit_id", "")), "laoyoutiao")
	assert_eq(str(active_chip.get_meta("state", "")), SynergyModel.STATE_ACTIVE)
	assert_eq(active_chip.custom_minimum_size, Vector2(0.0, SynergyBar.CHIP_HEIGHT))
	var act_sb := active_chip.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(act_sb)
	if act_sb != null:
		assert_eq(act_sb.bg_color, UiArt.COL_WOOD_DK, "已激活实心深木底")
		assert_eq(act_sb.border_width_left + act_sb.border_width_top, 0, "chip 无描边")
		assert_eq(act_sb.corner_radius_top_left, int(SynergyBarParts.CHIP_HEIGHT * 0.5))
	var act_name := active_chip.find_child("NameLabel", true, false) as Label
	var act_state := active_chip.find_child("StateLabel", true, false) as Label
	assert_not_null(act_name)
	assert_not_null(act_state)
	if act_name != null and act_state != null:
		assert_eq(act_name.text, "羁绊_laoyoutiao")
		assert_eq(act_name.get_theme_color("font_color"), UiArt.COL_PAPER_HI)
		assert_eq(act_state.text, "✓2")
		assert_eq(act_state.get_theme_color("font_color"), UiArt.COL_YELLOW)
	assert_null(active_chip.find_child("NearTag", true, false), "已激活没有「差1」小标")
	var act_hit := active_chip.get_node_or_null("Hit") as Button
	assert_not_null(act_hit, "chip 带整块点击热区")
	if act_hit != null:
		assert_true(act_hit.flat)
		act_hit.mouse_entered.emit()
		var hover_sb := active_chip.get_theme_stylebox("panel") as StyleBoxFlat
		assert_eq(hover_sb.bg_color, SynergyBarParts.chip_style(true, true).bg_color, "悬停亮一档")
		act_hit.mouse_exited.emit()
		var rest_sb := active_chip.get_theme_stylebox("panel") as StyleBoxFlat
		assert_eq(rest_sb.bg_color, UiArt.COL_WOOD_DK, "移出恢复实心底")

	var near_chip := SynergyBarParts.make_chip(bar, near_entry)
	bar._chips_host.add_child(near_chip)
	assert_eq(near_chip.name, "Chip_nap")
	assert_eq(str(near_chip.get_meta("state", "")), SynergyModel.STATE_NEAR)
	var near_sb := near_chip.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(near_sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.46), "差 1 淡底")
	var near_name := near_chip.find_child("NameLabel", true, false) as Label
	var near_state := near_chip.find_child("StateLabel", true, false) as Label
	assert_eq(near_name.text, "羁绊_nap")
	assert_eq(near_name.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.82))
	assert_eq(near_state.text, "1/2")
	assert_eq(near_state.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.70))
	var tag := near_chip.find_child("NearTag", true, false) as Label
	assert_not_null(tag, "差 1 带「差1」小胶囊")
	if tag != null:
		assert_eq(tag.text, I18n.t("synergy.near_tag"))
		var tag_sb := tag.get_theme_stylebox("normal") as StyleBoxFlat
		assert_not_null(tag_sb)
		if tag_sb != null:
			assert_eq(tag_sb.bg_color, UiArt.COL_ACCENT)
			assert_eq(tag_sb.border_width_left + tag_sb.border_width_top, 0)
	# 点 Hit 走 host._on_chip_pressed → open_detail（回调接线不变）
	(near_chip.get_node("Hit") as Button).pressed.emit()
	assert_true(bar.is_detail_open(), "点 chip 打开详情")
	assert_eq(str(bar.detail_entry().get("id", "")), "nap")


func test_make_more_button_baseline_and_opens_all() -> void:
	var bar := _host()
	var entries := [
		_entry("a", SynergyModel.STATE_ACTIVE, 2),
		_entry("b", SynergyModel.STATE_NEAR, 1),
		_entry("c", SynergyModel.STATE_NEAR, 1),
	]
	bar._analysis = _analysis(entries)
	var more := SynergyBarParts.make_more_button(bar, 3)
	bar._chips_host.add_child(more)
	assert_eq(more.name, "More")
	assert_eq(more.text, "+3", "隐藏 3 条显示 +3")
	assert_eq(more.tooltip_text, I18n.t("synergy.more_tooltip"))
	assert_eq(more.custom_minimum_size, Vector2(0.0, SynergyBarParts.CHIP_HEIGHT))
	assert_eq(more.focus_mode, Control.FOCUS_NONE)
	var normal_sb := more.get_theme_stylebox("normal") as StyleBoxFlat
	var hover_sb := more.get_theme_stylebox("hover") as StyleBoxFlat
	var pressed_sb := more.get_theme_stylebox("pressed") as StyleBoxFlat
	assert_eq(normal_sb.bg_color, UiArt.COL_ACCENT, "默认焦糖橙胶囊")
	assert_eq(normal_sb.corner_radius_top_left, int(SynergyBarParts.CHIP_HEIGHT * 0.5))
	assert_eq(hover_sb.bg_color, UiArt.COL_ACCENT_LT)
	assert_eq(pressed_sb.bg_color, UiArt.COL_ACCENT_LT)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		assert_eq(more.get_theme_color(key), UiArt.COL_INK, "「+N」深墨字：%s" % key)
	assert_true(more.get_theme_stylebox("focus") is StyleBoxEmpty, "focus 不描边")
	more.pressed.emit()
	assert_true(bar.is_all_open(), "点 +N 调 host.open_all 展开全部")
	assert_eq(bar.all_chip_ids(), _ids(entries), "展开卡摆出全部 3 条")
	assert_eq(
		bar._all_title.text,
		I18n.t("synergy.all_title_count", {"count": entries.size()}),
		"展开卡标题带计数"
	)


func test_rebuild_all_replaces_children_and_counts() -> void:
	var bar := _host()
	var three := [
		_entry("a", SynergyModel.STATE_ACTIVE, 2),
		_entry("b", SynergyModel.STATE_NEAR, 1),
		_entry("c", SynergyModel.STATE_NEAR, 1),
	]
	SynergyBarParts.rebuild_all(bar, three)
	assert_eq(bar._all_flow.get_child_count(), 3)
	assert_eq(bar.all_chip_ids(), ["a", "b", "c"])
	var two := [three[1], three[2]]
	SynergyBarParts.rebuild_all(bar, two)
	assert_eq(bar._all_flow.get_child_count(), 2, "重建先清旧 chip 不叠加")
	assert_eq(bar.all_chip_ids(), ["b", "c"])
	assert_eq(bar._all_title.text, I18n.t("synergy.all_title_count", {"count": 2}), "标题计数跟随重建")
	SynergyBarParts.rebuild_all(bar, [])
	assert_eq(bar._all_flow.get_child_count(), 0, "空列表降级：无 chip 不崩")
	assert_eq(bar._all_title.text, I18n.t("synergy.all_title_count", {"count": 0}))


func test_rebuild_bar_chips_hint_and_overflow() -> void:
	var bar := _host()
	bar._analysis = _analysis([])
	SynergyBarParts.rebuild_bar(bar)
	assert_true(bar.chip_ids().is_empty(), "空阵容不列羁绊")
	var hint := bar._chips_host.get_node_or_null("Hint") as Label
	assert_not_null(hint, "空阵容显示提示")
	if hint != null:
		assert_eq(hint.text, I18n.t("synergy.hint_empty"))

	var two := [
		_entry("a", SynergyModel.STATE_ACTIVE, 2),
		_entry("b", SynergyModel.STATE_NEAR, 1),
	]
	bar._analysis = _analysis(two)
	SynergyBarParts.rebuild_bar(bar)
	assert_eq(bar.chip_ids(), ["a", "b"], "2 条全部摆出")
	assert_null(bar._chips_host.get_node_or_null("More"), "未溢出没有 +N")
	assert_null(bar._chips_host.get_node_or_null("Hint"), "有羁绊后提示已清")

	var many: Array = []
	for i in 6:
		many.append(_entry("h%d" % i, SynergyModel.STATE_NEAR, 1))
	bar._analysis = _analysis(many)
	SynergyBarParts.rebuild_bar(bar)
	var shown := bar.chip_ids().size()
	assert_gte(shown, 1, "至少摆 1 个 chip")
	assert_lte(shown, SynergyBar.MAX_CHIPS, "最多 MAX_CHIPS 个 chip")
	var more := bar._chips_host.get_node_or_null("More") as Button
	assert_not_null(more, "溢出时右侧有「+N」")
	if more != null:
		assert_eq(more.text, "+%d" % (many.size() - shown))
	assert_almost_eq(
		SynergyBarParts.chips_available_width(bar),
		bar._bar_rect().size.x - 16.0 - bar._title_label.get_combined_minimum_size().x - 6.0,
		0.01,
		"可用宽度 = 条宽 - 边距 - 标题 - 间距"
	)


func test_styles_and_label_helpers_baseline() -> void:
	var bar_sb := SynergyBarParts.bar_style()
	assert_eq(bar_sb.bg_color, Color(UiArt.COL_PAPER, 0.90))
	assert_eq(bar_sb.corner_radius_top_left, UiThemeConfig.radius("md"))
	assert_eq(bar_sb.border_width_left + bar_sb.border_width_top, 0, "顶条无描边")
	assert_eq(bar_sb.content_margin_left, 8.0)
	assert_eq(bar_sb.content_margin_right, 8.0)
	assert_eq(bar_sb.content_margin_top, 3.0)
	assert_eq(bar_sb.content_margin_bottom, 3.0)
	assert_eq(bar_sb.shadow_size, UiThemeConfig.shadow_small_blur())

	var act := SynergyBarParts.chip_style(true, false)
	var act_hover := SynergyBarParts.chip_style(true, true)
	var idle := SynergyBarParts.chip_style(false, false)
	var idle_hover := SynergyBarParts.chip_style(false, true)
	assert_eq(act.bg_color, UiArt.COL_WOOD_DK)
	assert_eq(act.corner_radius_top_left, int(SynergyBarParts.CHIP_HEIGHT * 0.5))
	assert_eq(act.content_margin_left, 7.0)
	assert_eq(act.content_margin_right, 8.0)
	assert_eq(act.content_margin_top, 2.0)
	assert_eq(act.content_margin_bottom, 2.0)
	assert_eq(act.shadow_size, 3)
	assert_eq(act.shadow_offset, Vector2(0.0, 1.0))
	assert_eq(act_hover.bg_color, UiArt.COL_WOOD_DK.lightened(0.10), "已激活 hover 亮一档")
	assert_eq(idle.bg_color, Color(UiArt.COL_PAPER_HI, 0.46), "差 1 淡底")
	assert_eq(idle_hover.bg_color, Color(UiArt.COL_PAPER_HI, 0.70), "差 1 hover 淡底提亮")
	assert_eq(idle.shadow_size, 0, "差 1 无阴影")
	for sb in [act, act_hover, idle, idle_hover]:
		assert_eq(sb.border_width_left + sb.border_width_top, 0, "chip 一律无描边")

	var near := SynergyBarParts.near_tag_style()
	assert_eq(near.bg_color, UiArt.COL_ACCENT)
	assert_eq(near.corner_radius_top_left, int(SynergyBarParts.CHIP_HEIGHT * 0.5))
	assert_eq(near.content_margin_left, 6.0)
	assert_eq(near.content_margin_right, 6.0)
	assert_eq(near.content_margin_top, 0.0)
	assert_eq(near.content_margin_bottom, 0.0)
	assert_eq(near.border_width_left + near.border_width_top, 0)

	var more := SynergyBarParts.more_style(false)
	var more_hover := SynergyBarParts.more_style(true)
	assert_eq(more.bg_color, UiArt.COL_ACCENT)
	assert_eq(more_hover.bg_color, UiArt.COL_ACCENT_LT)
	assert_eq(more.content_margin_left, 10.0)
	assert_eq(more.content_margin_right, 10.0)
	assert_eq(more.content_margin_top, 1.0)
	assert_eq(more.content_margin_bottom, 2.0)

	var banner := SynergyBarParts.banner_style()
	assert_eq(banner.bg_color, Color(UiArt.COL_PAPER_HI, 0.97))
	assert_eq(banner.corner_radius_top_left, UiThemeConfig.radius("xl"))
	assert_eq(banner.content_margin_left, 14.0)
	assert_eq(banner.content_margin_right, 16.0)
	assert_eq(banner.content_margin_top, 6.0)
	assert_eq(banner.content_margin_bottom, 6.0)
	assert_eq(banner.border_width_left + banner.border_width_top, 0)
	assert_eq(banner.shadow_size, UiThemeConfig.shadow_blur())

	var small := SynergyBarParts.small_label("羁绊", 0.72)
	assert_eq(small.text, "羁绊")
	assert_eq(small.vertical_alignment, VERTICAL_ALIGNMENT_CENTER)
	assert_eq(small.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	assert_eq(small.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.72))
	assert_eq(small.mouse_filter, Control.MOUSE_FILTER_IGNORE)

	var wrap := SynergyBarParts.wrap_label("两只好打盹", "caption", Color(UiArt.COL_INK, 0.62))
	assert_eq(wrap.text, "两只好打盹")
	assert_eq(wrap.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_eq(wrap.custom_minimum_size.x, SynergyBarParts.DETAIL_WIDTH - 40.0)
	assert_eq(wrap.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	assert_eq(wrap.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.62))
	assert_eq(wrap.mouse_filter, Control.MOUSE_FILTER_IGNORE)

	var tag := Label.new()
	SynergyBarParts.style_near_tag(tag)
	assert_eq(tag.vertical_alignment, VERTICAL_ALIGNMENT_CENTER)
	assert_eq(tag.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	assert_eq(tag.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	assert_eq(tag.get_theme_color("font_color"), UiArt.COL_INK)
	var tag_sb := tag.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(tag_sb.bg_color, UiArt.COL_ACCENT)
	assert_eq(tag.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	tag.free()


func test_host_thin_delegates_match_helper() -> void:
	var bar := _host()
	assert_eq(bar._bar_style().bg_color, SynergyBarParts.bar_style().bg_color)
	assert_eq(bar._chip_style(true, true).bg_color, SynergyBarParts.chip_style(true, true).bg_color)
	assert_eq(
		bar._chip_style(false, false).bg_color, SynergyBarParts.chip_style(false, false).bg_color
	)
	assert_eq(bar._near_tag_style().bg_color, SynergyBarParts.near_tag_style().bg_color)
	assert_eq(bar._more_style(false).bg_color, SynergyBarParts.more_style(false).bg_color)
	assert_eq(bar._more_style(true).bg_color, SynergyBarParts.more_style(true).bg_color)
	assert_eq(
		bar._banner_style().corner_radius_top_left,
		SynergyBarParts.banner_style().corner_radius_top_left
	)

	var small: Label = bar._small_label("x", 0.5)
	assert_eq(small.text, SynergyBarParts.small_label("x", 0.5).text)
	assert_eq(small.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.5))
	small.free()
	var wrap: Label = bar._wrap_label("hello", "caption", UiArt.COL_INK)
	assert_eq(
		wrap.custom_minimum_size.x,
		SynergyBarParts.wrap_label("hello", "caption", UiArt.COL_INK).custom_minimum_size.x
	)
	wrap.free()

	var tag_a := Label.new()
	var tag_b := Label.new()
	bar._style_near_tag(tag_a)
	SynergyBarParts.style_near_tag(tag_b)
	assert_eq(tag_a.get_theme_color("font_color"), tag_b.get_theme_color("font_color"))
	assert_eq(
		(tag_a.get_theme_stylebox("normal") as StyleBoxFlat).bg_color,
		(tag_b.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	)
	tag_a.free()
	tag_b.free()

	var entry := _entry("nap", SynergyModel.STATE_NEAR, 1)
	bar._analysis = _analysis([entry])
	var chip_a: PanelContainer = bar._make_chip(entry)
	var chip_b: PanelContainer = SynergyBarParts.make_chip(bar, entry)
	assert_eq(chip_a.name, chip_b.name)
	assert_eq(chip_a.get_meta("state"), chip_b.get_meta("state"))
	chip_a.free()
	chip_b.free()
	var more_a: Button = bar._make_more_button(2)
	var more_b: Button = SynergyBarParts.make_more_button(bar, 2)
	assert_eq(more_a.text, more_b.text)
	assert_eq(more_a.tooltip_text, more_b.tooltip_text)
	more_a.free()
	more_b.free()
	assert_almost_eq(bar._chips_available_width(), SynergyBarParts.chips_available_width(bar), 0.01)

	bar._rebuild_all([entry])
	assert_eq(bar.all_chip_ids(), ["nap"], "宿主 _rebuild_all 薄委托")
	bar._analysis = _analysis([])
	bar._rebuild_bar()
	assert_true(bar.chip_ids().is_empty())
	assert_not_null(bar._chips_host.get_node_or_null("Hint"), "宿主 _rebuild_bar 薄委托")
	bar._clear_chips()
	assert_null(bar._chips_host.get_node_or_null("Hint"), "宿主 _clear_chips 薄委托")
	bar._fill_chips([entry], 1)
	assert_eq(bar.chip_ids(), ["nap"], "宿主 _fill_chips 薄委托")


func test_source_contract_and_constant_aliases() -> void:
	var bar_src := FileAccess.get_file_as_string(BAR_SRC)
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	assert_ne(bar_src, "", "读到 synergy_bar.gd")
	assert_ne(parts_src, "", "读到 synergy_bar_parts.gd")
	assert_ne(parts_src.find("class_name SynergyBarParts"), -1)
	for needle in [
		"SynergyBarParts.rebuild_bar(self)",
		"SynergyBarParts.clear_chips(self)",
		"SynergyBarParts.fill_chips(self, entries, shown)",
		"SynergyBarParts.chips_available_width(self)",
		"SynergyBarParts.rebuild_all(self, entries)",
		"SynergyBarParts.make_more_button(self, hidden)",
		"SynergyBarParts.make_chip(self, entry)",
		"SynergyBarParts.style_near_tag(tag)",
		"SynergyBarParts.small_label(text, ink_alpha)",
		"SynergyBarParts.wrap_label(text, token, color)",
		"SynergyBarParts.bar_style()",
		"SynergyBarParts.chip_style(active, hover)",
		"SynergyBarParts.near_tag_style()",
		"SynergyBarParts.more_style(hover)",
		"SynergyBarParts.banner_style()",
	]:
		assert_ne(bar_src.find(needle), -1, "SynergyBar 保留薄委托：%s" % needle)
	var view_src := FileAccess.get_file_as_string("res://view/synergy_bar_view.gd")
	assert_ne(view_src, "", "读到 synergy_bar_view.gd")
	for needle in [
		"SynergyBarParts.build_all_card(host)",
		"SynergyBarParts.build_banner(host)",
	]:
		assert_ne(view_src.find(needle), -1, "建树块迁到 SynergyBarView 后仍走 Parts：%s" % needle)
	assert_ne(bar_src.find("SynergyBarView.build(self)"), -1, "SynergyBar 建树薄委托")
	for alias in [
		"const MAX_CHIPS := SynergyBarParts.MAX_CHIPS",
		"const CHIP_HEIGHT := SynergyBarParts.CHIP_HEIGHT",
		"const CHIP_DOT := SynergyBarParts.CHIP_DOT",
		"const ALL_CARD_WIDTH := SynergyBarParts.ALL_CARD_WIDTH",
		"const BANNER_LABEL_WIDTH := SynergyBarParts.BANNER_LABEL_WIDTH",
		"const DETAIL_WIDTH := SynergyBarParts.DETAIL_WIDTH",
	]:
		assert_ne(bar_src.find(alias), -1, "常量别名：%s" % alias)
	var bar_lines := bar_src.split("\n").size()
	var parts_lines := parts_src.split("\n").size()
	assert_true(bar_lines <= 470, "synergy_bar.gd 降到 ≤470 行（实际 %d）" % bar_lines)
	assert_true(parts_lines > 200, "helper 承接了构建块与样式（实际 %d 行）" % parts_lines)
	var re := RegEx.new()
	re.compile("(:\\s*SynergyBar\\b|->\\s*SynergyBar\\b|\\bSynergyBar\\.)")
	assert_null(re.search(parts_src), "helper 不反向引用 SynergyBar（避免 class_name 循环）")
	# 原实现里不该再留构建体 / 样式体
	for gone in [
		"StyleBoxFlat.new()",
		"Chip_%s",
		'"NearTag"',
		'"More"',
		"SynergyAllCard",
		"SynergyBannerWrap"
	]:
		assert_eq(bar_src.find(gone), -1, "构建/样式体已全部迁出：%s" % gone)
