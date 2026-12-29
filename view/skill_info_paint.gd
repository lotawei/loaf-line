class_name SkillInfoPaint
extends RefCounted

## 技能说明浮层正文绘制 / 富文本块：原样从 view/skill_info_panel_view.gd 迁出（行为零变化）。
## 全 static，`host` 为 SkillInfoPanel 实例；不反向引用 SkillInfoPanelView / SkillInfoPanel。


static func paint(host, model: Dictionary, portrait: Texture2D) -> void:
	for c in host._body.get_children():
		c.queue_free()
	host._portrait.texture = portrait
	host._portrait.texture_filter = UnitArtFlat.filter_for(portrait)
	var star := int(model.get("star", 0))
	var name := str(model.get("name", ""))
	host._title.text = name if star <= 0 else "%s ★%d" % [name, star]

	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	host._body.add_child(tags)
	add_chip(tags, str(model.get("rarity_label", "")), Color(UiArt.COL_CREAM, 1.0))
	var row := str(model.get("row_label", ""))
	if row != "":
		add_chip(
			tags, I18n.t("skill_info.recommended_row", {"row": row}), Color(UiArt.COL_TEAL, 0.25)
		)
	if model.has("price") and host._mode == "shop":
		add_chip(
			tags,
			I18n.t("skill_info.price_chip", {"price": int(model["price"])}),
			Color(UiArt.COL_ACCENT, 0.30)
		)
	elif str(model.get("side_label", "")) != "":
		add_chip(tags, str(model.get("side_label", "")), Color(UiArt.COL_LEAF, 0.30))
	for h in model.get("habits", []):
		if typeof(h) == TYPE_DICTIONARY:
			add_chip(tags, str((h as Dictionary).get("name", "")), Color("F5D15A"))

	if int(model.get("atk", 0)) > 0 or int(model.get("hp", 0)) > 0:
		var stats := HBoxContainer.new()
		stats.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
		host._body.add_child(stats)
		var atk_l := Label.new()
		atk_l.text = I18n.t("skill_info.atk", {"atk": int(model.get("atk", 0))})
		atk_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		atk_l.add_theme_color_override("font_color", UiArt.COL_INK)
		stats.add_child(atk_l)
		var hp_l := Label.new()
		if model.has("hp_now"):
			hp_l.text = I18n.t(
				"skill_info.hp_now", {"hp_now": int(model["hp_now"]), "hp": int(model.get("hp", 0))}
			)
		else:
			hp_l.text = I18n.t("skill_info.hp", {"hp": int(model.get("hp", 0))})
		hp_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		hp_l.add_theme_color_override("font_color", UiArt.COL_INK)
		stats.add_child(hp_l)
		## 星级成长与攻血同一行：省一行 33px，12 只池的正文 + 3★ + 两条习性在商店面板里整段看全
		var ladder_l := Label.new()
		var bits: PackedStringArray = PackedStringArray()
		for row_s in model.get("stat_ladder", []):
			if typeof(row_s) != TYPE_DICTIONARY:
				continue
			var d: Dictionary = row_s
			bits.append(
				"%d★ %d/%d" % [int(d.get("star", 0)), int(d.get("atk", 0)), int(d.get("hp", 0))]
			)
		ladder_l.text = "  ".join(bits)
		ladder_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		ladder_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.70))
		stats.add_child(ladder_l)

	var mh: Variant = model.get("merge_hint", null)
	if typeof(mh) == TYPE_DICTIONARY:
		host._body.add_child(MergeHint.make_line(mh))

	var skill_name := str(model.get("skill_name", ""))
	if skill_name != "":
		var sk_title := Label.new()
		sk_title.text = I18n.t("skill_info.title", {"name": skill_name})
		sk_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		sk_title.add_theme_color_override("font_color", UiArt.COL_ACCENT)
		host._body.add_child(sk_title)
		var trig := Label.new()
		trig.text = I18n.t("skill_info.trigger", {"trigger": str(model.get("skill_trigger", ""))})
		trig.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		trig.add_theme_color_override("font_color", Color(UiArt.COL_ACCENT, 0.85))
		host._body.add_child(trig)
		var one_star := Label.new()
		one_star.name = "Star1Label"
		one_star.text = I18n.t("skill_info.star1")
		one_star.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
		one_star.add_theme_color_override("font_color", Color(UiArt.COL_ACCENT, 0.85))
		host._body.add_child(one_star)
		host._body.add_child(rich_skill_body(str(model.get("skill_body", ""))))

	var star2 := str(model.get("star2", ""))
	if star2 != "":
		var box2 := PanelContainer.new()
		box2.name = "Star2Box"
		box2.add_theme_stylebox_override("panel", UiArt.flat_style("chip_paper", 12, 5, 12, 5))
		var s2 := Label.new()
		s2.name = "Star2Label"
		s2.text = "2★ %s" % star2
		s2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s2.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
		s2.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
		box2.add_child(s2)
		host._body.add_child(box2)

	var star3 := str(model.get("star3", ""))
	if star3 != "":
		var star3_pending := bool(model.get("star3_pending", false))
		var box := PanelContainer.new()
		box.name = "Star3Box"
		box.add_theme_stylebox_override(
			"panel", UiArt.flat_style("chip_paper" if star3_pending else "chip_pink", 12, 6, 12, 6)
		)
		var s3 := Label.new()
		s3.name = "Star3Label"
		## 未实装的 3★ 文案自带「（3★ 升级待实装）」前缀，不再重复「3★」。
		s3.text = star3 if star3_pending else "3★ %s" % star3
		s3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s3.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		s3.add_theme_color_override(
			"font_color", Color(UiArt.COL_INK, 0.68) if star3_pending else UiArt.COL_INK
		)
		box.add_child(s3)
		host._body.add_child(box)

	var habits: Array = model.get("habits", [])
	if not habits.is_empty():
		var h_title := Label.new()
		h_title.text = I18n.t("skill_info.habit_title")
		h_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
		h_title.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.70))
		host._body.add_child(h_title)
		for h in habits:
			if typeof(h) != TYPE_DICTIONARY:
				continue
			var hd: Dictionary = h
			var line := Label.new()
			line.text = "%s：%s" % [str(hd.get("name", "")), str(hd.get("tier2", ""))]
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
			line.add_theme_color_override("font_color", UiArt.COL_INK)
			host._body.add_child(line)
			var prog := habit_progress_label(hd)
			if prog != null:
				host._body.add_child(prog)

	if str(model.get("item_name", "")) != "" and str(model.get("unit_id", "")) != "":
		var item_l := Label.new()
		item_l.text = (
			I18n
			. t(
				"skill_info.item_line",
				{
					"name": str(model.get("item_name", "")),
					"summary": str(model.get("item_summary", "")),
				}
			)
		)
		item_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		item_l.add_theme_color_override("font_color", UiArt.COL_INK)
		host._body.add_child(item_l)
		add_cost_label(host, str(model.get("item_cost", "")))
	elif str(model.get("unit_id", "")) == "" and str(model.get("skill_body", "")) != "":
		var summary := Label.new()
		summary.text = str(model.get("skill_body", ""))
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		summary.add_theme_color_override("font_color", UiArt.COL_INK)
		host._body.add_child(summary)
		add_cost_label(host, str(model.get("item_cost", "")))


static func habit_progress_label(hd: Dictionary) -> Label:
	## 当前队伍进度（由 RunDemoSkillInfo 从 SynergyModel 传入）：只显示 已激活 / 差 1 / 灰。
	var raw: Variant = hd.get("progress", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var prog: Dictionary = raw
	if not prog.has("count"):
		return null
	var count := int(prog.get("count", 0))
	var first_need := int(prog.get("first_need", 2))
	var active_tier := int(prog.get("active_tier", 0))
	var is_active := active_tier >= first_need and active_tier > 0
	var suffix := ""
	if is_active:
		suffix = I18n.t("skill_info.habit_active_suffix")
	elif first_need - count == 1:
		suffix = I18n.t("skill_info.habit_one_short_suffix")
	var label := Label.new()
	label.name = "HabitProgress_%s" % str(hd.get("id", ""))
	label.text = I18n.t(
		"skill_info.habit_progress", {"count": count, "need": first_need, "suffix": suffix}
	)
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
	if is_active:
		label.add_theme_color_override("font_color", UiArt.COL_LEAF_DK)
	elif first_need - count == 1:
		label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.68))
	else:
		label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.48))
	label.set_meta("habit_id", str(hd.get("id", "")))
	return label


static func add_cost_label(host, cost: String) -> void:
	## 散件说明里的代价行：玫瑰色、不加描边，玩家一眼看到取舍。
	if cost.strip_edges() == "":
		return
	var line := Label.new()
	line.name = "CostLine"
	line.text = SkillInfoCopy.cost_line(cost)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	ItemCostTag.apply(line)
	host._body.add_child(line)


static func rich_skill_body(text: String) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.add_theme_font_size_override("normal_font_size", UiThemeConfig.font_size("body"))
	rtl.add_theme_color_override("default_color", UiArt.COL_INK)
	rtl.custom_minimum_size = Vector2(0, 0)
	## 伤害 / 治疗 / 状态着色（按关键词）
	var colored := text
	colored = colored.replace("治疗 1", "[color=#3F6F3A]治疗 1[/color]")
	colored = colored.replace("治疗1", "[color=#3F6F3A]治疗1[/color]")
	colored = colored.replace("1 点生命", "[color=#3F6F3A]1 点生命[/color]")
	colored = colored.replace("等于自身攻击的伤害", "[color=#C85A6A]等于自身攻击的伤害[/color]")
	colored = colored.replace("当前伤害 ", "当前伤害 [color=#C85A6A]")
	if colored.find("[color=#C85A6A]") >= 0 and colored.ends_with("。"):
		## 粗暴闭合：把「当前伤害 N。」染红数字
		pass
	colored = color_current_damage(colored)
	colored = colored.replace("一半", "[color=#C85A6A]一半[/color]")
	colored = colored.replace("犯困 1 拍", "[color=#3A7A8C]犯困 1 拍[/color]")
	colored = colored.replace("易空 1 拍", "[color=#3A7A8C]易空 1 拍[/color]")
	colored = colored.replace("必定打空", "[color=#3A7A8C]必定打空[/color]")
	colored = colored.replace("装死 1 拍", "[color=#3A7A8C]装死 1 拍[/color]")
	rtl.text = colored
	return rtl


static func color_current_damage(text: String) -> String:
	## 「当前伤害 8。」→ 数字染成伤害色
	var key := "当前伤害 "
	var i := text.find(key)
	if i < 0:
		return text
	var start := i + key.length()
	var end := start
	while end < text.length() and text[end] >= "0" and text[end] <= "9":
		end += 1
	if end == start:
		return text
	return (
		text.substr(0, start)
		+ "[color=#C85A6A]"
		+ text.substr(start, end - start)
		+ "[/color]"
		+ text.substr(end)
	)


static func add_chip(parent: Control, text: String, fill: Color) -> void:
	if text.is_empty():
		return
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	l.add_theme_color_override("font_color", UiArt.COL_INK)
	l.add_theme_stylebox_override(
		"normal", UiArt.mini_chip_style(fill if fill.a > 0.2 else UiArt.COL_CREAM)
	)
	parent.add_child(l)
