extends GutTest

## 摊位佩戴看得见（队列 `stall-title-wear-visible`，规格 docs/design/stall/wear-effects.md §3）：
## ① 首页 TopBar 显示当前佩戴称号纸胶囊 `HomeTitleBadge`（`HomeTitleBadgeLabel` 明文走
##    `GameSave.stall_equipped_title()` / `app_shell._home_data()["title"]`），未佩戴隐藏不占位；
## ② 无描边纸胶囊；zh / en_US 都不溢出、不压金币胶囊 / 设置钮 / 昵称；en_US 无中文残留；
## ③ 从摊位佩戴 / 取消佩戴后回到首页刷新可见（主流程读真实 meta）；
## ④ 摊位页 `StallWearHint` 文案走 `stall.wear_hint`（双表 key 对齐 + 计数同步），位置不压 CTA / 底栏；
## ⑤ 不改 sim；ProfileTitleBadge 仍由我的页自己提供。

const APP_SHELL := preload("res://view/app_shell.tscn")
const STALL_SCENE := preload("res://view/stall.tscn")


func before_each() -> void:
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())
	GameEvents.clear()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	DailyChallenge.override_today("2026-12-29")


func after_each() -> void:
	I18n.reset()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	DailyChallenge.override_today("")
	SaveStore.set_shared(MemorySaveStore.new())


func _hooks() -> Dictionary:
	return {
		"on_start": func() -> void: pass,
		"on_settings": func() -> void: pass,
		"on_continue": func() -> void: pass,
		"on_daily": func() -> void: pass,
	}


func _title(data: Dictionary = {}) -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	return TitleScreen.new().build(host, _hooks(), data)


func _badge(root: Node) -> Control:
	return root.find_child("HomeTitleBadge", true, false) as Control


func _badge_label(root: Node) -> Label:
	return root.find_child("HomeTitleBadgeLabel", true, false) as Label


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func _text_w(label: Label, text: String) -> float:
	var font := label.get_theme_font("font")
	if font == null:
		return 0.0
	return (
		font
		. get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")
		)
		. x
	)


func _seed_meta(equipped: String) -> void:
	var save := GameSave.new()
	var meta: Dictionary = save.load_meta()
	meta["coins"] = 12
	meta["stall_owned"] = [] if equipped == "" else [equipped]
	meta["stall_equipped"] = equipped
	save.save_meta(meta)


func _shell() -> Node:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	return shell


func test_badge_hidden_when_not_equipped_and_keeps_layout() -> void:
	var title := _title({"level": 2, "coins": 12})
	var badge := _badge(title)
	assert_not_null(badge, "HomeTitleBadge 节点存在（未佩戴隐藏）")
	if badge != null:
		assert_false(badge.visible, "未佩戴不显示称号胶囊")
		assert_eq((_badge_label(title) as Label).text, "", "未佩戴不留明文")
	## 不占位：顶栏三件保持首页 v2 稳态（金币胶囊高 64 / 设置圆钮 64×64 右缘 692）。
	assert_eq((title.find_child("HomeCoinPill", true, false) as Control).size.y, 64.0)
	assert_eq((title.find_child("BtnSettings", true, false) as Control).size, Vector2(64, 64))
	assert_eq(
		(title.find_child("BtnSettings", true, false) as Control).get_global_rect().end.x, 692.0
	)


func test_badge_shows_equipped_title_zh_flat_paper_pill() -> void:
	var title := _title({"level": 3, "coins": 12, "title": "午睡冠军"})
	var badge := _badge(title)
	assert_not_null(badge, "佩戴后 HomeTitleBadge 存在")
	if badge == null:
		return
	assert_true(badge.visible, "佩戴后显示称号胶囊")
	assert_eq((_badge_label(title) as Label).text, "午睡冠军", "明文 = 当前佩戴称号")
	## 无描边纸胶囊（扁平皮肤：bg 纸色 + 0 描边）。
	var sb := badge.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb, "胶囊用 StyleBoxFlat")
	if sb != null:
		assert_eq(sb.border_width_left, 0, "无描边")
		assert_eq(sb.border_width_top, 0)
		assert_eq(sb.border_width_right, 0)
		assert_eq(sb.border_width_bottom, 0)
		assert_eq(sb.bg_color, UiArt.COL_PAPER_HI, "纸底")
	## 在顶栏内、不压金币胶囊 / 设置钮 / 昵称文字。
	var bar := title.find_child("HomeTopBar", true, false) as Control
	var rect := badge.get_global_rect()
	var bar_rect := bar.get_global_rect()
	var coin_rect := (title.find_child("HomeCoinPill", true, false) as Control).get_global_rect()
	assert_true(rect.position.x >= bar_rect.position.x - 0.5, "胶囊不越顶栏左缘")
	assert_true(rect.end.x <= 720.5, "胶囊不越屏右缘")
	assert_true(rect.end.y <= 122.0, "胶囊不压到标题木牌（y=120）之前留白内")
	assert_false(rect.intersects(coin_rect), "胶囊不压金币胶囊")
	var label := _badge_label(title) as Label
	var tw := _text_w(label, label.text)
	assert_true(tw <= label.size.x + 0.5, "zh 明文宽 %.1f ≤ 文字区 %.1f" % [tw, label.size.x])


func test_badge_en_us_fits_and_no_cjk() -> void:
	assert_true(I18n.set_locale("en_US"))
	_seed_meta("title_nap_master")
	var save := GameSave.new()
	var title_text := save.stall_equipped_title()
	assert_eq(title_text, "Nap Champion", "en_US 称号明文走 content_text 覆写")
	var title := _title({"level": 3, "coins": 12, "title": title_text})
	var badge := _badge(title)
	assert_not_null(badge)
	if badge == null:
		return
	assert_true(badge.visible, "en_US 佩戴后显示")
	var label := _badge_label(title) as Label
	assert_false(_has_cjk(label.text), "en_US 无中文残留：%s" % label.text)
	assert_false(_has_cjk((title.find_child("HomeLevelLabel", true, false) as Label).text))
	assert_eq(label.text, "Nap Champion")
	var tw := _text_w(label, label.text)
	assert_true(tw <= label.size.x + 0.5, "en_US 明文宽 %.1f ≤ 文字区 %.1f（不截断）" % [tw, label.size.x])
	assert_false(label.clip_text and tw > label.size.x + 0.5, "en_US 长称号不被裁切")
	var rect := badge.get_global_rect()
	assert_true(rect.end.x <= 720.5, "en_US 胶囊不越屏：%s" % str(rect))
	var coin_rect := (title.find_child("HomeCoinPill", true, false) as Control).get_global_rect()
	var settings_rect := (title.find_child("BtnSettings", true, false) as Control).get_global_rect()
	assert_false(rect.intersects(coin_rect), "en_US 胶囊不压金币胶囊")
	assert_false(rect.intersects(settings_rect), "en_US 胶囊不压设置钮")


func test_home_data_reads_equipped_title_and_refreshes_from_stall() -> void:
	var shell := await _shell()
	var badge := _badge(shell)
	assert_not_null(badge, "首页有 HomeTitleBadge")
	if badge != null:
		assert_false(badge.visible, "未佩戴隐藏")
	var data: Dictionary = AppShellRunWiring.home_data(shell)
	assert_eq(str(data.get("title", "MISSING")), "", "空存档首页数据 title 为空串")
	## 走摊位真实佩戴链路（stall_equip 写 meta）→ 回首页刷新即可见。
	_seed_meta("title_nap_master")
	assert_true(GameSave.new().stall_equip("title_nap_master"))
	shell._refresh_continue_entries()
	badge = _badge(shell)
	assert_not_null(badge)
	if badge != null:
		assert_true(badge.visible, "佩戴后回首页刷新显示")
		assert_eq((_badge_label(shell) as Label).text, "午睡冠军", "显示真实 meta 佩戴称号")
	data = AppShellRunWiring.home_data(shell)
	assert_eq(str(data.get("title", "")), "午睡冠军", "_home_data() 带 title 字段")
	## 取消佩戴 → 刷新即隐藏。
	assert_true(GameSave.new().stall_unequip())
	shell._refresh_continue_entries()
	badge = _badge(shell)
	if badge != null:
		assert_false(badge.visible, "取消佩戴后刷新隐藏")
	assert_eq(str(AppShellRunWiring.home_data(shell).get("title", "MISSING")), "")


func test_stall_wear_hint_zh_en_and_layout() -> void:
	for locale in ["zh_CN", "en_US"]:
		I18n.reset()
		assert_true(I18n.set_locale(locale))
		_seed_meta("title_nap_master")
		var page: Control = STALL_SCENE.instantiate()
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child_autofree(page)
		await get_tree().process_frame
		await get_tree().process_frame
		var hint := page.find_child("StallWearHint", true, false) as Label
		assert_not_null(hint, "[%s] 摊位有 StallWearHint" % locale)
		if hint != null:
			assert_true(hint.visible, "[%s] 提示可见" % locale)
			assert_eq(hint.text, I18n.t("stall.wear_hint"), "[%s] 文案走 stall.wear_hint" % locale)
			if locale == "en_US":
				assert_false(_has_cjk(hint.text), "en_US 提示无中文残留：%s" % hint.text)
			var tw := _text_w(hint, hint.text)
			assert_true(
				tw <= hint.size.x + 0.5, "[%s] 提示文本宽 %.1f ≤ 自身宽 %.1f" % [locale, tw, hint.size.x]
			)
			var hr := hint.get_global_rect()
			var cta := page.find_child("StallCta", true, false) as Control
			var tab := page.find_child("HomeTabBar", true, false) as Control
			assert_not_null(cta)
			assert_not_null(tab)
			if cta != null and tab != null:
				assert_false(hr.intersects(cta.get_global_rect()), "[%s] 提示不压 CTA" % locale)
				assert_false(hr.intersects(tab.get_global_rect()), "[%s] 提示不压底部 tab" % locale)
			assert_true(hr.end.x <= 720.5, "[%s] 提示不越屏" % locale)
		page.queue_free()
		await get_tree().process_frame


func test_wear_hint_i18n_tables_and_source_contract() -> void:
	var zh := GameAssets.json("res://data/i18n/zh_CN.json").get("strings", {}) as Dictionary
	var en := GameAssets.json("res://data/i18n/en_US.json").get("strings", {}) as Dictionary
	assert_eq(str(zh.get("stall.wear_hint", "")), "佩戴后会显示在首页与我的页", "zh stall.wear_hint")
	assert_eq(
		str(en.get("stall.wear_hint", "")),
		"Worn titles show on Home and Me pages",
		"en stall.wear_hint"
	)
	assert_eq(
		zh.size(),
		493,
		"界面文案 key 数 474 + leader v2 10 + 结算本局金币 2 + 摊位气泡轮换 2 + 结算已解锁新关卡 1 + 结算下一关入口 1 + 图鉴饰品新遇见 3 = 493"
	)
	assert_eq(en.size(), zh.size(), "zh/en key 数一致")
	var bar_src := FileAccess.get_file_as_string("res://view/title_screen_bar.gd")
	assert_true(bar_src.contains("TitleScreenBadge.build"), "顶栏块挂 HomeTitleBadge")
	var badge_src := FileAccess.get_file_as_string("res://view/title_screen_badge.gd")
	assert_true(badge_src.contains("HomeTitleBadge"), "称号胶囊块建 HomeTitleBadge")
	assert_true(badge_src.contains("stall-title-wear-visible"), "称号胶囊块注明队列")
	assert_false(badge_src.contains("TitleScreen."), "helper 不反向引用 TitleScreen 类名")
	var wiring_src := FileAccess.get_file_as_string("res://view/app_shell_run_wiring.gd")
	assert_true(wiring_src.contains("stall_equipped_title"), "home_data 读真实佩戴称号")
	var stall_src := FileAccess.get_file_as_string("res://view/stall_screen_build.gd")
	assert_true(stall_src.contains("StallWearHint"), "摊位建 StallWearHint")
	assert_true(stall_src.contains("stall.wear_hint"), "摊位提示走 stall.wear_hint")
	var sim_changed := FileAccess.get_file_as_string("res://view/title_screen.gd")
	assert_true(sim_changed.contains("_title_badge"), "首页持有 _title_badge 刷新")
