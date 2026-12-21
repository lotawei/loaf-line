extends GutTest

## 国际化：数据内容文本接线（图鉴 / 技能说明面板 / 商店货架 / 事件 / 手记 / 每日挑战标题）。
## 约定：view 在取显示文本处套一层 I18n.content_text(kind, id, field, 原数据文本)：
##   units.name / skills.name|trigger|body|star2|star3 / items.name|summary|benefit|cost /
##   habits.name|blurb|tier<count>_name|tier<count>_desc / events.name|summary|flavor_accept|flavor_skip /
##   story.<unit_id>.roster_line / meta.<entry_id>.title|body / daily.daily_challenge.title。
## 中文 zh_CN 无覆写 → 逐字回退原文；注入 en_US 覆写后英文、缺译逐字段回退、不产生 missing_keys。

const EN_CONTENT := {
	"units":
	{
		"otter_towel": {"name": "Otter Towel"},
		"snore_cotton": {"name": "Snore Cotton"},
	},
	"skills":
	{
		"wet_towel":
		{
			"name": "Wet Towel",
			"trigger": "On own turn (instead of attack)",
			"body":
			"Flings a wet towel at the enemy front row for damage equal to own attack, leaving a puddle. Current damage {atk}.",
			"star2": "Skill visuals upgrade.",
			"star3": "Twice the towel, then damage -1 for 1 beat.",
		},
	},
	"habits":
	{
		"soggy":
		{
			"name": "Soggy",
			"blurb": "Wet wherever it goes.",
			"tier2_name": "Puddle",
			"tier2_desc": "Leaves a puddle after acting or being hit.",
			"tier3_name": "Shake",
			"tier3_desc": "Shakes water onto the enemy front two.",
		},
	},
	"items":
	{
		"yarn_ball":
		{
			"name": "Yarn Ball",
			"benefit": "Rolls one cell forward at battle start",
			"cost": "Tangled paws",
			"summary": "Rolls one cell forward, slightly tangled paws.",
		},
	},
	"events":
	{
		"box_delivery":
		{
			"name": "Box Delivery",
			"summary": "An old box shows up in the shop (2 gold).",
			"flavor_accept": "Someone slips into the box.",
			"flavor_skip": "The box sits by the door all day.",
		},
	},
	"story": {"otter_towel": {"roster_line": "Wet is what I am for."}},
	"meta":
	{
		"first_clear":
		{
			"title": "First Note",
			"body": "You walked the whole line.",
		},
	},
	"daily": {"daily_challenge": {"title": "Daily Challenge"}},
}


func before_each() -> void:
	I18n.reset()
	StoryCopy.reset()
	RunNames.clear_cache()


func after_each() -> void:
	I18n.reset()
	StoryCopy.reset()
	RunNames.clear_cache()


func _install_en(content: Dictionary = EN_CONTENT) -> void:
	I18n.install_table("en_US", {})
	I18n.install_content("en_US", content)
	assert_true(I18n.set_locale("en_US"), "注入空文案表后能切到 en_US")


func _load_raw_story_line(unit_id: String) -> String:
	var doc: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/story/roster_lines.json")
	)
	if typeof(doc) != TYPE_DICTIONARY:
		return ""
	for entry in (doc as Dictionary).get("lines", []):
		if (
			typeof(entry) == TYPE_DICTIONARY
			and str((entry as Dictionary).get("unit_id", "")) == unit_id
		):
			return str((entry as Dictionary).get("text", ""))
	return ""


func _collect_texts(root: Node) -> Array:
	var out: Array = []
	for node in root.find_children("*", "Label", true, false):
		var label := node as Label
		if label != null and label.text != "":
			out.append(label.text)
	for node in root.find_children("*", "RichTextLabel", true, false):
		var rtl := node as RichTextLabel
		if rtl != null and rtl.text != "":
			out.append(rtl.text)
	return out


func test_zh_cn_default_keeps_raw_data_text_and_no_missing() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var model := SkillInfoCopy.build(catalog, "otter_towel", 1)
	var atk := SkillInfoCopy.scaled_stat(2, 1)
	assert_eq(str(model.get("name", "")), "水獭毛巾", "棋子名回退原数据文本")
	assert_eq(str(model.get("skill_name", "")), "湿毛巾", "技能名回退原数据文本")
	assert_true(
		str(model.get("skill_body", "")).find("当前伤害 %d" % atk) >= 0,
		"技能正文原模板 + 数值（%s）" % str(model.get("skill_body", ""))
	)
	assert_eq(str(model.get("star2", "")), SkillInfoCopy.STAR2_COPY)
	assert_eq(str(model.get("star3", "")), "毛巾来回甩两次（两次都按自身攻击），再给自己减伤 1，持续 1 拍。")
	var habit: Dictionary = model.get("habits", [])[0]
	assert_eq(str(habit.get("name", "")), "湿漉漉")
	assert_true(str(habit.get("tier2", "")).begins_with("2 件："), "羁绊档位文案保持原文")
	assert_eq(SkillInfoCopy.item_benefit_text("yarn_ball"), "开场向前滚一格")
	assert_eq(SkillInfoCopy.item_cost_text("yarn_ball"), "轻微缠脚")
	assert_eq(SkillInfoCopy.cost_line("轻微缠脚"), "代价：轻微缠脚")
	assert_eq(StoryCopy.roster_line("otter_towel"), _load_raw_story_line("otter_towel"))
	assert_eq(
		RunDemoCopy.event_name({"id": "box_delivery", "name": "纸箱到货", "summary": "x"}), "纸箱到货"
	)
	assert_eq(I18n.missing_keys(), [], "zh_CN 零缺 key")
	assert_eq(I18n.missing_keys().size(), 0)
	assert_eq(SkillInfoCopy._generic_skill_body({}, 0), "（暂无技能说明）", "通用兜底未变")


func test_en_collection_screen_shows_english_content_and_falls_back() -> void:
	_install_en()
	var host := Control.new()
	add_child_autofree(host)
	var root := CollectionScreen.new().build(
		host, {"meta": {"runs_cleared": 1}, "on_back": func() -> void: pass}
	)
	## 棋子标签：已译棋子英文、未译棋子回退中文、技能模板带数值、缺译技能回退中文
	var otter_name := root.find_child("UnitName_otter_towel", true, false) as Label
	assert_not_null(otter_name)
	assert_eq(otter_name.text, "Otter Towel")
	var capy_name := root.find_child("UnitName_capybara_drift", true, false) as Label
	assert_not_null(capy_name)
	assert_eq(capy_name.text, "水豚随波", "缺译棋子逐条回退")
	var habit_l := root.find_child("UnitHabit_otter_towel", true, false) as Label
	assert_not_null(habit_l)
	assert_true(habit_l.text.find("Soggy") >= 0, "棋子卡羁绊名走内容文本：%s" % habit_l.text)
	var line_l := root.find_child("UnitLine_otter_towel", true, false) as Label
	assert_not_null(line_l)
	assert_eq(line_l.text, "Wet is what I am for.")
	var atk := SkillInfoCopy.scaled_stat(2, 1)
	var skill1 := root.find_child("UnitSkill_otter_towel_1", true, false) as Label
	assert_not_null(skill1)
	assert_true(skill1.text.find("1★ Wet Towel：") >= 0, "1★ 技能名英文：%s" % skill1.text)
	assert_true(skill1.text.find("Current damage %d." % atk) >= 0, "技能模板数值不翻：%s" % skill1.text)
	var skill2 := root.find_child("UnitSkill_otter_towel_2", true, false) as Label
	assert_not_null(skill2)
	assert_true(skill2.text.find("Skill visuals upgrade.") >= 0, "2★ 覆写：%s" % skill2.text)
	var skill3 := root.find_child("UnitSkill_otter_towel_3", true, false) as Label
	assert_not_null(skill3)
	assert_true(skill3.text.find("Twice the towel") >= 0, "3★ 覆写：%s" % skill3.text)
	var fallback_skill := root.find_child("UnitSkill_snore_cotton_1", true, false) as Label
	assert_not_null(fallback_skill)
	assert_true(fallback_skill.text.find("打哈欠") >= 0, "缺译技能回退中文：%s" % fallback_skill.text)
	## 饰品标签
	(root.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	var item_name := root.find_child("ItemName_yarn_ball", true, false) as Label
	assert_not_null(item_name)
	assert_eq(item_name.text, "Yarn Ball")
	var benefit_l := root.find_child("ItemBenefit_yarn_ball", true, false) as Label
	assert_not_null(benefit_l)
	assert_eq(benefit_l.text, "Rolls one cell forward at battle start")
	var cost_l := root.find_child("ItemCost_yarn_ball", true, false) as Label
	assert_not_null(cost_l)
	assert_true(cost_l.text.find("Tangled paws") >= 0, "饰品代价覆写：%s" % cost_l.text)
	## 羁绊标签：名字 / blurb / 两档 name+desc
	(root.find_child("BtnTab_habits", true, false) as Button).pressed.emit()
	var h_name := root.find_child("HabitName_soggy", true, false) as Label
	assert_not_null(h_name)
	assert_eq(h_name.text, "Soggy")
	var h_desc := root.find_child("HabitDesc_soggy", true, false) as Label
	assert_not_null(h_desc)
	assert_eq(h_desc.text, "Wet wherever it goes.")
	var tier0 := root.find_child("HabitTier_soggy_0", true, false) as Label
	assert_not_null(tier0)
	assert_true(tier0.text.find("Puddle") >= 0, "2 档名：%s" % tier0.text)
	assert_true(
		tier0.text.find("Leaves a puddle after acting or being hit.") >= 0,
		"2 档 desc：%s" % tier0.text
	)
	var tier1 := root.find_child("HabitTier_soggy_1", true, false) as Label
	assert_not_null(tier1)
	assert_true(tier1.text.find("Shake") >= 0, "3 档名：%s" % tier1.text)
	assert_true(
		tier1.text.find("Shakes water onto the enemy front two.") >= 0, "3 档 desc：%s" % tier1.text
	)
	## 手记标签：标题 / 正文
	(root.find_child("BtnTab_journal", true, false) as Button).pressed.emit()
	var j_title := root.find_child("JournalTitle_first_clear", true, false) as Label
	assert_not_null(j_title)
	assert_eq(j_title.text, "First Note")
	var j_body := root.find_child("JournalBody_first_clear", true, false) as Label
	assert_not_null(j_body)
	assert_eq(j_body.text, "You walked the whole line.")
	assert_eq(I18n.missing_keys(), [], "内容覆写不产生界面 key 缺口")


func test_en_skill_panel_shows_translated_model_and_keeps_numbers() -> void:
	_install_en()
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var model := SkillInfoCopy.build(catalog, "otter_towel", 2)
	var atk := SkillInfoCopy.scaled_stat(2, 2)
	assert_eq(str(model.get("name", "")), "Otter Towel")
	assert_eq(str(model.get("skill_name", "")), "Wet Towel")
	assert_eq(str(model.get("skill_trigger", "")), "On own turn (instead of attack)")
	assert_true(str(model.get("skill_body", "")).find("Current damage %d." % atk) >= 0)
	assert_eq(str(model.get("star2", "")), "Skill visuals upgrade.")
	assert_eq(str(model.get("star3", "")), "Twice the towel, then damage -1 for 1 beat.")
	var habit: Dictionary = model.get("habits", [])[0]
	assert_eq(str(habit.get("name", "")), "Soggy")
	assert_eq(str(habit.get("blurb", "")), "Wet wherever it goes.")
	assert_true(str(habit.get("tier2", "")).begins_with("2 件："), "档位外框走界面模板")
	assert_true(str(habit.get("tier2", "")).find("Leaves a puddle after acting or being hit.") >= 0)
	## 技能说明面板（图鉴之外的第二屏）：模型英文进入面板且数字保留
	var panel := SkillInfoPanel.new()
	add_child_autofree(panel)
	panel.show_model(model, "readonly")
	assert_eq(panel.get_title_text(), "Otter Towel ★2")
	var texts := _collect_texts(panel)
	var joined := "\n".join(texts)
	assert_true(joined.find("Wet Towel") >= 0, "面板显示英文技能名")
	assert_true(joined.find("Current damage %d." % atk) >= 0, "面板显示英文正文与数值")
	assert_true(joined.find("Soggy") >= 0, "面板显示英文羁绊名")
	## 饰品模型：名字 / 简介 / 代价 / benefit
	var item_model := SkillInfoCopy.build(catalog, "otter_towel", 1, {"item_id": "yarn_ball"})
	assert_eq(str(item_model.get("item_name", "")), "Yarn Ball")
	assert_eq(
		str(item_model.get("item_summary", "")), "Rolls one cell forward, slightly tangled paws."
	)
	assert_eq(str(item_model.get("item_cost", "")), "Tangled paws")
	var item_only := SkillInfoCopy.build_item("yarn_ball", 2)
	assert_eq(str(item_only.get("name", "")), "Yarn Ball")
	assert_eq(str(item_only.get("item_benefit", "")), "Rolls one cell forward at battle start")
	assert_eq(str(item_only.get("item_cost", "")), "Tangled paws")
	assert_true(str(item_only.get("skill_body", "")).find("slightly tangled paws") >= 0)


func test_en_shop_shelf_event_copy_and_names_use_overrides() -> void:
	_install_en()
	var catalog := UnitCatalog.new()
	catalog.load_all()
	## 货架卡（商店屏）：棋子卡/饰品卡名字与代价
	var unit_btn := UnitCard.shop_offer_button(
		{"unit_id": "otter_towel", "name": "水獭毛巾", "price": 1}, null, "前"
	)
	add_child_autofree(unit_btn)
	var u_name := unit_btn.find_child("Name", true, false) as Label
	assert_not_null(u_name)
	assert_eq(u_name.text, "Otter Towel")
	var item_btn := (
		UnitCard
		. shop_offer_button(
			{
				"item_id": "yarn_ball",
				"name": "毛线球",
				"price": 2,
				"cost": SkillInfoCopy.item_cost_text("yarn_ball"),
			},
			null,
			"饰品",
		)
	)
	add_child_autofree(item_btn)
	var i_name := item_btn.find_child("Name", true, false) as Label
	assert_not_null(i_name)
	assert_eq(i_name.text, "Yarn Ball")
	var i_cost := item_btn.find_child("CostLine", true, false) as Label
	assert_not_null(i_cost)
	assert_true(i_cost.text.find("Tangled paws") >= 0, "货架代价覆写：%s" % i_cost.text)
	## 事件条 + 接受流水 + 事件风味
	var ev := {"id": "box_delivery", "name": "纸箱到货", "summary": "旧中文摘要"}
	assert_eq(RunDemoCopy.event_name(ev), "Box Delivery")
	assert_eq(RunDemoCopy.event_summary(ev), "An old box shows up in the shop (2 gold).")
	var line := RunDemoCopy.event_line(
		"pending", RunDemoCopy.event_name(ev), RunDemoCopy.event_summary(ev)
	)
	assert_true(line.find("Box Delivery") >= 0, "事件条走覆写：%s" % line)
	assert_true(line.find("old box") >= 0, "事件条摘要走覆写：%s" % line)
	assert_eq(StoryCopy.event_flavor("box_delivery", true), "Someone slips into the box.")
	assert_eq(StoryCopy.event_flavor("box_delivery", false), "The box sits by the door all day.")
	## 共用名字口：RunNames / 备战席饰品标签（battle feed 缓存随语言刷新）
	assert_eq(RunNames.unit(catalog, "otter_towel"), "Otter Towel")
	assert_eq(RunNames.unit(catalog, "capybara_drift"), "水豚随波")
	assert_eq(BenchRowView.item_label("yarn_ball"), "Yarn Ball")
	assert_true(I18n.set_locale("zh_CN"))
	assert_eq(RunNames.unit(catalog, "otter_towel"), "水獭毛巾")
	RunNames.for_battle(catalog)
	assert_true(I18n.set_locale("en_US"))
	var names := RunNames.for_battle(catalog)
	assert_eq(str(names.get("wet_towel", "")), "Wet Towel", "battle 名字缓存按语言失效后取覆写")
	assert_eq(I18n.missing_keys(), [])


func test_daily_title_uses_content_override() -> void:
	_install_en()
	var shell: GDScript = load("res://view/app_shell.gd")
	assert_not_null(shell)
	var text: String = str(shell.daily_button_text("2026-12-22", {}))
	assert_true(text.find("Daily Challenge") >= 0, "每日挑战标题走内容覆写：%s" % text)
	assert_true(text.find("12-22") >= 0)
	assert_true(I18n.set_locale("zh_CN"))
	var zh_text: String = str(shell.daily_button_text("2026-12-22", {}))
	assert_true(zh_text.find("今日挑战") >= 0)


func test_partial_override_falls_back_per_field_and_preserves_args() -> void:
	_install_en(
		{
			"units": {"otter_towel": {"name": "Otter Towel"}},
			"skills": {"wet_towel": {"body": "Hit for {atk}."}},
			"habits": {"soggy": {"name": "Soggy"}},
		}
	)
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var model := SkillInfoCopy.build(catalog, "otter_towel", 1)
	var atk := SkillInfoCopy.scaled_stat(2, 1)
	assert_eq(str(model.get("name", "")), "Otter Towel")
	assert_eq(str(model.get("skill_name", "")), "湿毛巾", "未覆写字段回退原数据文本")
	assert_eq(str(model.get("skill_body", "")), "Hit for %d." % atk, "覆写模板也吃 {atk} 数值")
	assert_eq(str(model.get("skill_trigger", "")), "轮到自己出手时（代替普攻）")
	assert_eq(str(model.get("star2", "")), SkillInfoCopy.STAR2_COPY)
	var habit: Dictionary = model.get("habits", [])[0]
	assert_eq(str(habit.get("name", "")), "Soggy")
	assert_eq(str(habit.get("blurb", "")), "走到哪儿湿到哪儿，连空气都潮乎乎的。")
	assert_true(str(habit.get("tier2", "")).find("留水洼") >= 0, "缺译档位回退原文")
	assert_eq(SkillInfoCopy.item_benefit_text("yarn_ball"), "开场向前滚一格")
	assert_eq(I18n.missing_keys(), [])
