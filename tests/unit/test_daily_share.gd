extends GutTest

## 每日挑战本地战绩卡 + 可复制分享文案（本地、无需服务端）：
## ① core/DailyShare 纯函数：share_text(date, best, locale, opts) 输出 zh/en 两版模板
##   （#趴趴战线 今日挑战 #YYYYMMDD、日期、今日最佳 通关/止步、领队、连签；未作答给引导文案；
##    英文无中文残留；跨日稳定、非法日期不崩）；
## ② view/DailyShareCard 结算页区块：只在每日挑战整趟结束显示（日期 / 今日最佳 / 连签 来自真实 meta），
##   预览文本 == 复制到剪贴板的文案；按钮写剪贴板 + 走宿主统一 toast；无 best 时给引导文案不崩；
##   不挡主按钮、720×1560 zh/en 不溢出、无描边无滚动条；
## ③ 每日挑战不破坏主线存档隔离（主线 run 槽与 runs_* 不动）。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const APP_SHELL := preload("res://view/app_shell.tscn")
const DATE := "2026-12-28"
const PREV := "2026-12-27"
const CLEARED := {
	"cleared": true, "rounds": 6, "stars": 12, "leader": "warm_pad_keeper", "score": 1420
}
const FAILED := {
	"cleared": false, "rounds": 3, "stars": 4, "leader": "warm_pad_keeper", "score": 520
}


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	StageService.reset_for_tests()
	I18n.reset()
	DailyChallenge.override_today("")


func after_each() -> void:
	DailyChallenge.override_today("")
	StageService.reset_for_tests()
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _frames() -> void:
	for _i in 4:
		await get_tree().process_frame


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func _texts(node: Node) -> Array:
	var out: Array = []
	_walk_texts(node, out)
	return out


func _walk_texts(node: Node, out: Array) -> void:
	if node is Label:
		out.append((node as Label).text)
	for c in node.get_children():
		_walk_texts(c, out)


# —— 纯函数 share_text ——


func test_share_text_zh_cleared_baseline() -> void:
	var best_map := {DATE: CLEARED, PREV: FAILED}
	var text := DailyShare.share_for_date(DATE, best_map, "zh_CN", "暖垫店长")
	assert_eq(
		text,
		(
			"#趴趴战线 今日挑战 #20261228\n"
			+ "日期：2026-12-28\n"
			+ "今日最佳：通关 · 第 6 回合 · 分数 1420\n"
			+ "领队：暖垫店长\n"
			+ "当前连签：2 天"
		),
		"中文通关分享文案基线（含 hashtag/日期/最佳/领队/连签）"
	)
	## 直接调 share_text(date, best, locale) 同样可用
	assert_eq(
		DailyShare.share_text(DATE, CLEARED, "zh_CN", {"leader_name": "暖垫店长", "streak": 2}),
		text,
		"share_text(date, best, locale) 与 share_for_date 同源"
	)


func test_share_text_failed_and_empty_guidance() -> void:
	var failed_text := DailyShare.share_text(
		DATE, FAILED, "zh_CN", {"leader_name": "暖垫店长", "streak": 0}
	)
	assert_true(failed_text.find("今日最佳：止步第 3 回合 · 分数 520") >= 0, "失败记录：止步回合 + 分数")
	assert_true(failed_text.find("当前连签：0 天") >= 0, "连签 0 也如实写")
	assert_false(failed_text.find("通关") >= 0, "失败记录不写通关")
	var empty_text := DailyShare.share_text(DATE, {}, "zh_CN", {"streak": 0})
	assert_true(empty_text.find("今日挑战还没开打，来试试？") >= 0, "未作答日给引导文案")
	assert_true(empty_text.find("今日最佳") < 0, "未作答不编造最佳成绩")
	assert_true(empty_text.find("分数") < 0, "未作答不编造分数")
	assert_true(empty_text.find("#趴趴战线 今日挑战 #20261228") >= 0, "仍有 hashtag")
	assert_eq(
		DailyShare.share_text(DATE, "garbage", "zh_CN", {"streak": 0}), empty_text, "坏记录按未作答处理"
	)


func test_share_text_en_us_no_cjk() -> void:
	var text := DailyShare.share_text(
		DATE, CLEARED, "en_US", {"leader_name": "Nap Keeper", "streak": 2}
	)
	assert_eq(
		text,
		(
			"#LoafLine Daily Challenge #20261228\n"
			+ "Date: 2026-12-28\n"
			+ "Today's best: Cleared · Round 6 · Score 1420\n"
			+ "Leader: Nap Keeper\n"
			+ "Streak: 2 days"
		),
		"英文通关分享文案基线"
	)
	assert_false(_has_cjk(text), "英文模板无中文残留")
	var failed := DailyShare.share_text(DATE, FAILED, "en_US", {"leader_name": "Nap Keeper"})
	var empty := DailyShare.share_text(DATE, {}, "en_US")
	for item in [failed, empty]:
		assert_false(_has_cjk(str(item)), "英文失败/空记录无中文残留：%s" % str(item))
	assert_true(failed.find("Out at Round 3") >= 0, "英文失败模板")
	assert_true(empty.find("not played yet") >= 0, "英文未作答引导")
	assert_eq(
		DailyShare.share_text("", {}, "en_US").find("#LoafLine Daily Challenge"), 0, "英文无日期 hashtag"
	)


func test_share_text_date_stability_and_invalid_dates() -> void:
	var before := DailyShare.share_for_date(DATE, {DATE: CLEARED}, "zh_CN", "暖垫店长")
	DailyChallenge.override_today("2027-03-05")
	var after := DailyShare.share_for_date(DATE, {DATE: CLEARED}, "zh_CN", "暖垫店长")
	assert_eq(after, before, "分享文案只由传入日期/记录决定，不随系统今天漂移")
	var invalid := DailyShare.share_text("2026/12/28", {}, "zh_CN", {"streak": 0})
	assert_true(invalid.find("#趴趴战线 今日挑战") >= 0, "非法日期仍给出 hashtag")
	assert_true(invalid.find("日期：") < 0, "非法日期不写日期行")
	assert_eq(DailyShare.compact_date("2026-12-28"), "20261228")
	assert_eq(DailyShare.compact_date("bad"), "")
	assert_eq(DailyShare.best_line({}, "zh_CN"), "今日挑战还没开打，来试试？", "best_line 空记录")
	assert_eq(DailyShare.streak_line(3, "zh_CN"), "当前连签：3 天")
	assert_eq(DailyShare.streak_line(-2, "zh_CN"), "当前连签：0 天", "负连签夹到 0")


func test_i18n_t_in_reads_locale_without_switching() -> void:
	assert_eq(I18n.locale(), "zh_CN")
	assert_eq(I18n.t_in("en_US", "daily.share.copy"), "Copy Result", "指定语言取文案")
	assert_eq(I18n.t("daily.share.copy"), "复制战绩", "当前语言不被打扰")
	assert_eq(I18n.locale(), "zh_CN")
	assert_eq(I18n.t_in("", "daily.share.copied"), "战绩已复制", "空 locale = 当前语言")
	assert_eq(I18n.t_in("en_US", "daily.share.streak", {"days": 2}), "Streak: 2 days", "占位符替换")


# —— 结算页战绩卡 ——


func test_card_hidden_outside_daily_run_end_and_reads_real_meta() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	host.add_child(panel)
	var box := DailyShareCard.build(panel, {}) as Control
	assert_false(box.visible, "刚建出来隐藏，不占位")
	## 主线 / 中途结算都不该显示
	DailyShareCard.refresh(panel, "", {}, RunLoop.Phase.RUN_CLEAR, {})
	assert_false(box.visible, "主线（无每日日期）不显示")
	DailyShareCard.refresh(panel, DATE, {DATE: CLEARED}, RunLoop.Phase.SETTLE, {})
	assert_false(box.visible, "每日挑战中途 SETTLE 不显示，只在整趟结束")
	## 真实 meta：通过 GameSave 记录每日成绩再读回
	var save := GameSave.new()
	save.record_daily_result(PREV, FAILED)
	save.record_daily_result(DATE, CLEARED)
	var meta := save.load_meta()
	DailyShareCard.refresh(panel, DATE, meta.get("daily_best", {}), RunLoop.Phase.RUN_CLEAR, {})
	await _frames()
	assert_true(box.visible, "每日挑战通关 → 今日成绩卡可见")
	var title := box.find_child("DailyShareTitle", true, false) as Label
	assert_eq(title.text, "今日成绩卡")
	var btn := box.find_child("BtnDailyShareCopy", true, false) as Button
	assert_eq(btn.text, "复制战绩")
	var preview := box.find_child("DailySharePreview", true, false) as Label
	assert_eq(
		preview.text,
		DailyShare.share_for_date(DATE, meta.get("daily_best", {}), "zh_CN", "暖垫店长"),
		"预览文本 = 分享文案（数据来自真实 meta）"
	)
	assert_true(preview.text.find("今日最佳：通关 · 第 6 回合 · 分数 1420") >= 0, "含真实最佳")
	assert_true(preview.text.find("当前连签：2 天") >= 0, "含真实连签")
	assert_true(preview.text.find("领队：暖垫店长") >= 0, "领队显示名走 LeaderCatalog + content_text")
	assert_eq(str(box.get_meta("share_text")), preview.text, "复制用文本与预览一致")
	## 无当日 best（只有昨天的记录）：仍显示但给引导文案，不崩不编造
	save_new_without_today()
	DailyShareCard.refresh(panel, DATE, {PREV: FAILED}, RunLoop.Phase.RUN_OVER, {})
	assert_true(box.visible, "每日挑战失败结算也显示")
	var preview2 := box.find_child("DailySharePreview", true, false) as Label
	assert_true(preview2.text.find("今日挑战还没开打，来试试？") >= 0, "无 best 提示引导")
	assert_true(preview2.text.find("当前连签：1 天") >= 0, "连签按传入日期向前数")
	assert_lte(box.get_global_rect().size.y, 200.0, "成绩卡紧凑不挤掉主按钮：%s" % str(box.get_global_rect()))


func save_new_without_today() -> void:
	## 清掉今日记录，只留昨天（用于无 best 分支）。
	SaveStore.set_shared(MemorySaveStore.new())
	GameSave.new().record_daily_result(PREV, FAILED)


func test_copy_button_writes_clipboard_and_unified_toast() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	host.add_child(panel)
	var copied: Array = []
	var toasts: Array = []
	var callbacks := {
		"clipboard_set": func(text: String) -> void: copied.append(text),
		"on_toast": func(line: String) -> void: toasts.append(line),
	}
	DailyShareCard.build(panel, callbacks)
	DailyShareCard.refresh(panel, DATE, {DATE: CLEARED}, RunLoop.Phase.RUN_CLEAR, callbacks)
	await _frames()
	var btn := panel.find_child("BtnDailyShareCopy", true, false) as Button
	btn.pressed.emit()
	assert_eq(copied.size(), 1, "点一次写一次剪贴板")
	assert_eq(
		str(copied[0]),
		DailyShare.share_for_date(DATE, {DATE: CLEARED}, "zh_CN", "暖垫店长"),
		"剪贴板内容 = 分享文案"
	)
	assert_eq(toasts, ["战绩已复制"], "统一 toast 反馈")
	## 未显示（无分享文本）时按钮/直调不写剪贴板、不报错
	copied.clear()
	toasts.clear()
	DailyShareCard.refresh(panel, "", {}, RunLoop.Phase.RUN_CLEAR, callbacks)
	btn.pressed.emit()
	assert_eq(copied.size(), 0, "隐藏态不复制")
	assert_false(DailyShareCard.copy_share(panel, callbacks), "无文本 copy_share 返回 false")
	assert_eq(toasts.size(), 0, "不发 toast")


func test_card_layout_en_us_720x1560_no_overflow_no_border() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	host.add_child(panel)
	var best_map := {DATE: CLEARED, PREV: FAILED}
	DailyShareCard.build(panel, {})
	DailyShareCard.refresh(panel, DATE, best_map, RunLoop.Phase.RUN_CLEAR, {})
	await _frames()
	var box := panel.get_node("DailyShareCard") as Control
	var zh_texts := _texts(box)
	assert_true(str(zh_texts).find("今日成绩卡") >= 0, "中文标题")
	var sb := box.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb, "成绩卡用扁平 StyleBoxFlat")
	if sb != null:
		assert_eq(sb.border_width_left, 0, "无描边")
		assert_eq(sb.border_width_top, 0, "无描边")
	assert_true(box.get_global_rect().end.x <= panel.get_global_rect().end.x + 1.0, "中文宽度不溢出 540")
	assert_lte(box.get_global_rect().size.y, 200.0, "中文高度受控")
	assert_null(box.find_child("*Scroll*", true, false), "无滚动容器/灰色滚动条")
	I18n.set_locale("en_US")
	DailyShareCard.refresh(panel, DATE, best_map, RunLoop.Phase.RUN_CLEAR, {})
	await _frames()
	var en_texts := _texts(box)
	var btn := box.find_child("BtnDailyShareCopy", true, false) as Button
	var title := box.find_child("DailyShareTitle", true, false) as Label
	assert_eq(title.text, "Today's Result", "英文标题")
	assert_eq(btn.text, "Copy Result", "英文按钮")
	for item in en_texts:
		assert_false(_has_cjk(str(item)), "en_US 成绩卡无中文残留：%s" % str(item))
	assert_true(box.get_global_rect().end.x <= panel.get_global_rect().end.x + 1.0, "英文宽度不溢出 540")
	assert_lte(box.get_global_rect().size.y, 220.0, "英文高度受控：%s" % str(box.get_global_rect()))
	var preview := box.find_child("DailySharePreview", true, false) as Label
	assert_gt(preview.get_global_rect().size.x, 80.0, "预览文字有宽（不被按钮挤成 0）")
	assert_true(box.get_global_rect().encloses(btn.get_global_rect()), "复制按钮在成绩卡内")
	assert_true(box.get_global_rect().encloses(preview.get_global_rect()), "预览在成绩卡内")


func test_real_daily_settle_flow_shows_card_and_copies_with_toast() -> void:
	var main_snap := {
		"stage_id": "stage_1", "phase": 0, "leader_id": "warm_pad_keeper", "round_index": 2
	}
	GameSave.new().save_run(main_snap)
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	demo.start_daily(DATE, "warm_pad_keeper", "stage_1")
	_force_run_over(demo)
	demo._refresh_phase()
	await _frames()
	var card := demo._settle_panel.get_node_or_null("DailyShareCard") as Control
	assert_not_null(card, "结算卡内建 DailyShareCard 区")
	if card == null:
		return
	assert_true(card.visible, "每日挑战整趟结束显示今日成绩卡")
	var preview := card.find_child("DailySharePreview", true, false) as Label
	assert_true(preview.text.find("今日最佳：止步第") >= 0, "预览用本趟刚打完的真实成绩")
	assert_true(preview.text.find("分数") >= 0)
	var meta := GameSave.new().load_meta()
	var best: Dictionary = (meta.get("daily_best", {}) as Dictionary).get(DATE, {})
	assert_false(best.is_empty(), "每日挑战成绩记入 meta.daily_best")
	assert_eq(
		preview.text,
		DailyShare.share_for_date(DATE, meta.get("daily_best", {}), "zh_CN", "暖垫店长"),
		"预览文本 == 落盘后的真实 best 生成文案"
	)
	var settle_btn := demo._settle_btn as Control
	assert_true(
		card.get_global_rect().end.y <= settle_btn.get_global_rect().position.y + 0.5, "成绩卡不挡结算主按钮"
	)
	var btn := card.find_child("BtnDailyShareCopy", true, false) as Button
	btn.pressed.emit()
	await _frames()
	assert_true(demo._toast.is_active(), "点复制走宿主统一 toast")
	assert_eq(demo._toast.line_text(), "战绩已复制", "toast 文案")
	## 主线存档隔离：主线 run 槽与 runs_* 未被每日挑战破坏
	var save := GameSave.new()
	assert_eq(save.load_run(), main_snap, "每日挑战不写/不清主线 run 槽")
	assert_eq(int(save.load_meta().get("runs_started", 0)), 0, "每日挑战不记主线 runs_*")


func _force_run_over(demo: Node) -> void:
	var run: RunLoop = demo._run
	var guard := 0
	while int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_OVER:
		guard += 1
		if guard > 64:
			assert_true(false, "run did not reach RUN_OVER within 64 transitions")
			return
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
				run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
				run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			assert_true(run.go_to_lineup())
		elif phase == RunLoop.Phase.LINEUP:
			assert_true(run.begin_battle())
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": false})
		elif phase == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())
		else:
			assert_true(false, "unexpected phase %d" % phase)
			return
