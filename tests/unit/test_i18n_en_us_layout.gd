extends GutTest

## 英文界面固定宽度组件布局回归（队列 `i18n-en-us-layout`）：
## en_US 文案普遍比中文长 1.3~2×，用引擎真实 layout 量固定宽度组件（短条 / 按钮 / 卡片 / 浮层），
## 防止文本撑破容器、被屏幕边缘裁切或被写死高度截断。zh_CN 原有 golden 6/6 不受影响。

const APP_SHELL := preload("res://view/app_shell.tscn")
const RUN_DEMO := preload("res://view/run_demo.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StoryCopy.reset()
	GameSave.new().set_locale("en_US")
	assert_true(I18n.set_locale("en_US"), "盘上英文表可切换")


func after_each() -> void:
	I18n.reset()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev


func _frames(n: int = 3) -> void:
	for _i in n:
		await get_tree().process_frame


func _text_w(ctrl: Control, text: String, font_size_key: String = "font_size") -> float:
	var font := ctrl.get_theme_font("font")
	var fs := ctrl.get_theme_font_size(font_size_key)
	if font == null:
		return 0.0
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


func _assert_no_overflow(ctrl: Control, what: String) -> void:
	var min_size := ctrl.get_combined_minimum_size()
	assert_true(
		min_size.x <= ctrl.size.x + 1.5,
		"%s 宽不溢出（min %.1f ≤ size %.1f）" % [what, min_size.x, ctrl.size.x]
	)
	assert_true(
		min_size.y <= ctrl.size.y + 1.5,
		"%s 高不溢出（min %.1f ≤ size %.1f）" % [what, min_size.y, ctrl.size.y]
	)


func _button_chrome_w(btn: Button) -> float:
	## 按钮非文本占位：样式盒左右内边距 + 图标（按 icon_max_width 缩放后的宽度）+ 图文间距。
	var sb := btn.get_theme_stylebox("normal")
	var w := sb.get_minimum_size().x if sb != null else 0.0
	if btn.icon != null:
		var max_w := btn.get_theme_constant("icon_max_width")
		w += float(max_w) if max_w > 0 else float(btn.icon.get_width())
		w += float(btn.get_theme_constant("h_separation"))
	return w


func _assert_button_text_fits(btn: Button, what: String) -> void:
	_assert_no_overflow(btn, what)
	var chrome := _button_chrome_w(btn)
	var tw := _text_w(btn, btn.text)
	assert_true(
		tw + chrome <= btn.size.x + 1.5,
		"%s 文本「%s」宽 %.1f + 图标/内边距 %.1f ≤ 按钮宽 %.1f" % [what, btn.text, tw, chrome, btn.size.x]
	)


func _collect_beats(node: Variant, prefix: String, out: Array) -> void:
	if typeof(node) == TYPE_DICTIONARY:
		var d: Dictionary = node
		if d.has("line"):
			out.append({"key": prefix, "beat": d})
			return
		for k in d.keys():
			_collect_beats(d[k], "%s/%s" % [prefix, str(k)], out)
	elif typeof(node) == TYPE_ARRAY:
		for i in (node as Array).size():
			_collect_beats((node as Array)[i], "%s[%d]" % [prefix, i], out)


func test_story_beat_toast_fits_screen_width_for_every_en_us_beat() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var toast := StoryBeatToast.make()
	host.add_child(toast)
	await _frames()
	var doc: Dictionary = StoryCopy.beats()
	assert_true(doc.size() >= 4, "应读出全部叙事节拍分组")
	var beats: Array = []
	_collect_beats(doc, "", beats)
	assert_true(beats.size() >= 7, "应有 7 条以上叙事节拍（实得 %d）" % beats.size())
	var wrap_w := 720.0 - StoryBeatToast.MARGIN_X * 2.0
	for entry in beats:
		var raw_key := str(entry["key"])
		var beat: Dictionary = entry["beat"]
		toast.clear()
		toast.show_beat(beat)
		await _frames(2)
		assert_true(toast.is_active(), "节拍应展示：%s" % raw_key)
		var panel_min := toast._panel.get_combined_minimum_size()
		assert_true(
			panel_min.x <= wrap_w + 1.5,
			(
				"节拍短条 %s 不撑破 720 屏（面板宽 %.1f ≤ 可用 %.1f，文案「%s」）"
				% [raw_key, panel_min.x, wrap_w, str(beat.get("line", ""))]
			)
		)
		var line_w := _text_w(toast._line_label, toast._line_label.text)
		assert_true(
			line_w <= wrap_w - 40.0, "节拍文案 %s 单行可读（%.1f ≤ %.1f）" % [raw_key, line_w, wrap_w - 40.0]
		)


func test_fixed_width_buttons_fit_in_en_us_across_shell_pages() -> void:
	var shell: Control = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await _frames()
	## 首页顶栏：英文 Settings 比 104 窄位宽 → 设置钮右缘不出屏（金币胶囊同步左移保间距）。
	var title_settings := shell.find_child("BtnSettings", true, false) as Button
	assert_not_null(title_settings, "首页设置钮存在")
	if title_settings != null:
		var ts_rect := title_settings.get_global_rect()
		assert_true(ts_rect.end.x <= 720.5, "首页设置钮右缘不出屏（%s）" % str(ts_rect))
		var coin_pill := shell.find_child("HomeCoinPill", true, false) as Control
		if coin_pill != null:
			assert_true(
				coin_pill.get_global_rect().end.x <= ts_rect.position.x + 0.5, "金币胶囊与设置钮不重叠"
			)
	## 设置页：开关按钮 72 宽、语言按钮 96 宽，英文 On/Off/Language/English 都能放下。
	title_settings.pressed.emit()
	await _frames()
	for node_name in [
		"BtnSfxOn", "BtnSfxOff", "BtnBgmOn", "BtnBgmOff", "BtnHapticOn", "BtnHapticOff"
	]:
		_assert_button_text_fits(shell.find_child(node_name, true, false) as Button, node_name)
	for node_name in ["BtnLocale_zh_CN", "BtnLocale_en_US"]:
		var btn := shell.find_child(node_name, true, false) as Button
		_assert_button_text_fits(btn, node_name)
		assert_true(btn.size.x >= 96.0 - 0.5, "语言按钮至少 96 宽：%s" % node_name)
	(shell.find_child("BtnSettingsBack", true, false) as Button).pressed.emit()
	await _frames()
	## 带队人页：返回/出发固定 140×48。
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await _frames()
	for node_name in ["BtnLeaderBack", "BtnLeaderGo"]:
		_assert_button_text_fits(shell.find_child(node_name, true, false) as Button, node_name)
	## 选关页：卡片文字换行不撑破卡片、三张卡不压到底部按钮。
	var card := shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control
	card.gui_input.emit(_fake_click())
	await _frames()
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await _frames()
	for node_name in ["BtnStageBack", "BtnStageGo"]:
		_assert_button_text_fits(shell.find_child(node_name, true, false) as Button, node_name)
	var bottom_y := (
		(shell.find_child("BtnStageGo", true, false) as Control).get_global_rect().position.y
	)
	for stage_id in ["stage_1", "stage_2", "stage_1_hard"]:
		var stage_card := shell.find_child("StageCard_%s" % stage_id, true, false) as Control
		assert_not_null(stage_card, "有卡 %s" % stage_id)
		var rect := stage_card.get_global_rect()
		assert_true(
			rect.end.y <= bottom_y + 1.0,
			"%s 底边 %.1f 不压底部按钮 %.1f" % [stage_id, rect.end.y, bottom_y]
		)
		for child_name in ["StageName_%s", "StageMeta_%s", "StageModifier_%s", "StageLock_%s"]:
			var label := stage_card.find_child(child_name % stage_id, true, false) as Label
			if label == null or not label.visible:
				continue
			_assert_no_overflow(label, "%s/%s" % [stage_id, label.name])
			var lr := label.get_global_rect()
			assert_true(lr.end.x <= rect.end.x + 1.0, "%s 文本不出卡右缘" % label.name)
			assert_true(lr.end.y <= rect.end.y + 1.0, "%s 文本不出卡下缘" % label.name)


func test_shop_and_battle_fixed_components_fit_in_en_us() -> void:
	var demo: Control = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await _frames()
	demo._refresh_phase()
	await _frames()
	## 商店事件带：英文事件句变长 → 单行横滑（ScrollContainer 内可滚，不被按钮压住）。
	assert_eq(str(demo._run.shop_event().get("state", "")), "pending", "第 1 回合应带待处理事件")
	var ev_label: Label = demo._event_label
	assert_true(
		ev_label.size.x + 1.0 >= ev_label.custom_minimum_size.x,
		"事件条文案宽度按内容撑开供横滑（%.1f ≥ %.1f）" % [ev_label.size.x, ev_label.custom_minimum_size.x]
	)
	assert_true(
		(
			ev_label.text.begins_with("Event")
			or ev_label.text.begins_with("Skipped")
			or ev_label.text.begins_with("Accepted")
		),
		"事件条英文前缀：%s" % ev_label.text.left(24)
	)
	for btn in [
		demo._btn_accept_event, demo._btn_skip_event, demo._shop_sheet.go, demo._shop_sheet.auto
	]:
		if btn != null and btn.visible:
			_assert_button_text_fits(btn as Button, "shop/%s" % btn.name)
	## 备战席名字签用省略号裁切（英文名变长不撑宽格子）。
	demo._run.debug("add_bench", {"unit_id": "capybara_drift", "star": 2})
	demo._refresh_phase()
	await _frames()
	var tag := demo.find_child("NameTag", true, false) as Label
	assert_not_null(tag, "备战席棋子应有名字签")
	if tag != null:
		assert_true(tag.clip_text, "名字签超长走裁切")
		assert_eq(tag.text_overrun_behavior, TextServer.OVERRUN_TRIM_ELLIPSIS, "省略号收尾")
		assert_true(
			tag.get_global_rect().end.x <= tag.get_parent().get_global_rect().end.x + 1.0, "名字签不出格子"
		)


func test_shop_card_names_and_skill_banner_fit_in_en_us() -> void:
	var demo: Control = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await _frames()
	demo._refresh_phase()
	await _frames()
	assert_true(demo._shop_row.get_child_count() > 0, "商店应有货架卡")
	var name_label: Label = demo._shop_row.get_child(0).find_child("Name", true, false) as Label
	assert_not_null(name_label, "货架卡应有名字标签")
	var allowed_w := name_label.size.x
	var content: Dictionary = GameAssets.json(I18n.content_path("en_US")).get("content", {})
	for kind in ["units", "items"]:
		var table: Dictionary = content.get(kind, {})
		for id in table.keys():
			var name := str((table[id] as Dictionary).get("name", ""))
			if name == "":
				continue
			var w := _text_w(name_label, name)
			if w > allowed_w + 1.5:
				assert_true(
					(
						name_label.clip_text
						and name_label.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS
					),
					"超宽英文名走省略号：%s「%s」%.1f > %.1f" % [kind, name, w, allowed_w]
				)
				assert_true(
					name_label.get_combined_minimum_size().x <= allowed_w + 1.5,
					"省略号后名字标签不撑宽：%s「%s」" % [kind, name]
				)
	## 技能横幅（战斗相）：24 个英文技能名在 24px h2 字号下不越技能条宽度。
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	for slot in Board.SLOT_COUNT:
		if run.field_unit_id(slot) == "":
			run.place_from_bench(0, slot)
			break
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	demo._playing = false
	demo._refresh_phase()
	await _frames()
	var banner_w: float = demo._skill_stage.size.x
	assert_true(banner_w > 0.0, "战斗舞台技能条有宽度")
	var skills: Dictionary = content.get("skills", {})
	assert_true(skills.size() >= 24, "en_US 技能名应覆盖池内 24 技能")
	for sid in skills.keys():
		var sname := str((skills[sid] as Dictionary).get("name", ""))
		if sname == "":
			continue
		demo._skill_banner.show_cast(sname, 1)
		await _frames(1)
		var min_w: float = demo._skill_banner._label.get_combined_minimum_size().x
		assert_true(
			min_w <= banner_w + 1.0,
			"技能横幅英文名不越舞台宽：%s「%s」%.1f ≤ %.1f" % [str(sid), sname, min_w, banner_w]
		)


func test_story_overlay_long_english_lines_do_not_clip() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var overlay := StoryOverlay.new()
	overlay.free_on_finish = false
	host.add_child(overlay)
	await _frames()
	var longest := ""
	for raw in [
		"ending_run_over_park_ranger.sub",
		"ending_run_over_bath_lifeguard.sub",
		"ending_run_clear_park_ranger.sub",
		"intro_warm_pad_keeper.line_1",
	]:
		var parts := str(raw).split(".")
		var id := parts[0]
		var field := parts[1] if parts.size() > 1 else "text"
		var text := I18n.content_text("story", id, field, "")
		if text.length() > longest.length():
			longest = text
	assert_true(longest.length() > 80, "应取到长英文叙事句")
	overlay.open({"speaker": "Leader", "lines": [longest], "cta": "Go"})
	await _frames(3)
	var line_label: Label = overlay._line_label
	var visible_lines := line_label.get_visible_line_count()
	var total_lines := line_label.get_line_count()
	assert_true(total_lines >= 1, "英文长句已换行")
	assert_true(
		visible_lines >= total_lines, "英文长句不被固定高度裁切（可见 %d / 总 %d 行）" % [visible_lines, total_lines]
	)
	var card_rect := overlay._card.get_global_rect()
	var lr := line_label.get_global_rect()
	assert_true(lr.position.x >= card_rect.position.x - 1.0, "长句不出卡片左缘")
	assert_true(lr.end.x <= card_rect.end.x + 1.0, "长句不出卡片右缘")
	assert_true(lr.end.y <= card_rect.end.y + 1.0, "长句不出卡片下缘")
