extends GutTest

## 视图层硬编码中文残留扫描 + 零散静态文案收口（队列 `i18n-residual-scan`）：
## core/i18n_residual_scan.gd + data/i18n/residual_whitelist.json 只读扫描 view/**/*.gd；
## 白名单必须写理由且文件仍在（不留死条目），hardcoded 必须为 0；
## 本期把还会露出的静态中文（站位/侧标签/创可贴提示/幽灵格/饰品代价信号/冻结与「?」tooltip/
## 待装角标/出手标/姿态签）收进 zh_CN + en_US 双表，中文逐字不变、英文无中文残留。

const ItemCostSignals := preload("res://view/item_cost_signals.gd")
const CJK_RE := "[\\x{4e00}-\\x{9fff}]"
const NEW_KEYS := [
	"battle.deploying",
	"battle.side.enemy",
	"battle.side.player",
	"battle.turn_mark",
	"battle.pose.belly_up",
	"battle.pose.hide",
	"battle.pose.bath",
	"battle.pose.slipper",
	"battle.pose.towel_cover",
	"battle.pose.yawn",
	"battle.pose.share_fish",
	"battle.pose.tail_guard",
	"battle.pose.sing",
	"battle.pose.swing_towel",
	"battle.item_signal.lemon_slice",
	"battle.item_signal.mini_boots",
	"battle.item_signal.small_quilt",
	"battle.item_signal.yarn_ball",
	"battle.item_signal.old_box",
	"battle.item_signal.bell_collar",
	"battle.item_signal.bow",
	"battle.item_signal.bandage",
	"battle.item_signal.park_bench",
	"battle.item_signal.morning_fan",
	"lineup.settle_auto_note",
	"lineup.settle_auto_rest",
	"lineup.ghost_hint",
	"lineup.ghost_pill",
	"shop.freeze_tooltip_on",
	"shop.freeze_chip_on",
	"shop.freeze_cancel_tooltip",
	"shop.freeze_tooltip_off",
	"shop.freeze_chip_off",
	"shop.freeze_chip_tooltip_off",
	"shop.info_tooltip",
	"bench.loose_tooltip",
	"bench.waiting_badge",
]


func before_each() -> void:
	GameAssets.clear_cache()
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
	I18n.reset()
	GameAssets.clear_cache()
	SaveStore.set_shared(MemorySaveStore.new())


func _cjk_count(text: String) -> int:
	var re := RegEx.new()
	re.compile(CJK_RE)
	return re.search_all(text).size()


func test_view_has_no_hardcoded_cjk() -> void:
	var report := I18nResidualScan.scan()
	var hardcoded: Array = report.get("hardcoded", [])
	var lines: Array = []
	for hit in hardcoded:
		lines.append(I18nResidualScan.format_hit(hit))
	assert_eq(
		hardcoded.size(),
		0,
		"view/**/*.gd 不许有真静态硬编码中文（未收口或有显示口应进双表；白名单写理由）:\n%s" % "\n".join(PackedStringArray(lines))
	)
	assert_true(int(report.get("counts", {}).get("whitelisted", 0)) > 0, "白名单文件必须仍被扫到")


func test_whitelist_entries_are_reasoned_and_live() -> void:
	var whitelist := I18nResidualScan.load_whitelist()
	var entries: Dictionary = whitelist.get("files", {})
	assert_true(entries.size() > 0, "白名单不能为空（诊断日志/调试页/数据 fallback 等有理由保留）")
	var report := I18nResidualScan.scan()
	var seen: Dictionary = {}
	for hit in report.get("whitelisted", []):
		seen[str(hit.get("file", ""))] = true
	for raw_file in entries.keys():
		var file := str(raw_file)
		var entry: Variant = entries[raw_file]
		assert_true(typeof(entry) == TYPE_DICTIONARY, "白名单条目要是对象：%s" % file)
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = entry
		assert_true(str(d.get("reason", "")).strip_edges() != "", "白名单必须写理由：%s" % file)
		assert_true(str(d.get("kind", "")).strip_edges() != "", "白名单必须写分类：%s" % file)
		assert_true(FileAccess.file_exists("res://%s" % file), "白名单文件仍存在：%s" % file)
		assert_true(seen.has(file), "白名单文件仍有 CJK 命中（不留死条目）：%s" % file)


func test_scanner_ignores_comments_and_reads_literals() -> void:
	assert_eq(I18nResidualScan.cjk_literals("# 只有注释里的中文"), [], "注释不算")
	assert_eq(I18nResidualScan.cjk_literals("var x := 1  # 行尾注释中文"), [], "行尾注释不算")
	assert_eq(I18nResidualScan.cjk_literals('var x := "中文"'), ["中文"], "双引号字面量")
	assert_eq(I18nResidualScan.cjk_literals("var x := '中文'"), ["中文"], "单引号字面量")
	assert_eq(
		I18nResidualScan.cjk_literals('var x := "keep # hash 中文"'), ["keep # hash 中文"], "字符串内 # 不截断"
	)
	assert_eq(I18nResidualScan.cjk_literals('var x := "a\\"中文"'), ['a\\"中文'], "转义引号不截断")
	assert_eq(I18nResidualScan.cjk_literals('var x := "ascii only"'), [], "纯 ASCII 不算")
	assert_eq(I18nResidualScan.cjk_literals('var x := "中文"').size(), 1)


func test_scanner_classification_rules() -> void:
	assert_eq(I18nResidualScan.classify_line('var x := "中文"', {}), "hardcoded")
	assert_eq(
		I18nResidualScan.classify_line('"中文"', {"kind": "diagnostic", "reason": "x"}), "whitelisted"
	)
	assert_eq(I18nResidualScan.classify_line('var s := I18n.t("k", {"x": "中文"})', {}), "i18n_call")


func test_zh_residual_copy_verbatim() -> void:
	assert_eq(I18n.t("battle.deploying"), "布阵中")
	assert_eq(I18n.t("battle.side.enemy"), "敌方在上　后3 前2")
	assert_eq(I18n.t("battle.side.player"), "我方在下　前2 后3")
	assert_eq(BoardViewLayout.enemy_deploying_label(), "布阵中")
	assert_eq(BoardViewLayout.enemy_side_label(), "敌方在上　后3 前2")
	assert_eq(BoardViewLayout.player_side_label(), "我方在下　前2 后3")
	assert_eq(EmptySlotMark.station_text(Board.Slot.FRONT_LEFT), "前")
	assert_eq(EmptySlotMark.station_text(Board.Slot.BACK_LEFT), "后")
	assert_eq(SettleAutoPlace.note_text(3, 2), "阵亡 3 只已回备战席并自动补位 2 格（余 1 只留在备战席）")
	assert_eq(SettleAutoPlace.note_text(3, 3), "阵亡 3 只已回备战席并自动补位")
	assert_eq(LineupCards.ghost_hint(2), "阵亡的 2 只带着创可贴回备战席了：棋盘上留的是淡影 —— 点「一键上阵」重新摆上去")
	assert_eq(I18n.t("lineup.ghost_pill"), "创可贴·回备战席")
	assert_eq(I18n.t("battle.turn_mark"), "出手")
	assert_eq(I18n.t("bench.waiting_badge"), "待装")
	assert_eq(I18n.t("shop.info_tooltip"), "查看技能说明")
	assert_eq(I18n.t("shop.freeze_chip_on"), "冻·")
	assert_eq(I18n.t("shop.freeze_chip_off"), "冻")
	assert_eq(I18n.t("shop.freeze_tooltip_on"), "已冻结（长按 / 右键取消）· 刷新后仍在")
	assert_eq(I18n.t("shop.freeze_tooltip_off"), "长按 / 右键：冻结货架")
	assert_eq(ItemCostSignals.line_for("lemon_slice"), "柠檬片：有人酸得提前醒了")
	assert_eq(ItemCostSignals.line_for("morning_fan"), "晨练扇：伸完懒腰先犯困 1 拍")
	assert_eq(BattleFx.pose_label("belly_up"), "翻肚皮")
	assert_eq(BattleFx.pose_label("swing_towel"), "甩毛巾")
	assert_eq(I18n.missing_keys(), [], "zh_CN 新增 key 全部有中文")


func test_en_residual_copy_renders_english() -> void:
	assert_true(I18n.set_locale("en_US"))
	assert_eq(BoardViewLayout.enemy_deploying_label(), "Deploying")
	assert_eq(_cjk_count(BoardViewLayout.enemy_side_label()), 0, "敌方侧标签英文")
	assert_eq(_cjk_count(BoardViewLayout.player_side_label()), 0, "我方侧标签英文")
	assert_eq(EmptySlotMark.station_text(Board.Slot.FRONT_LEFT), "Front")
	assert_eq(EmptySlotMark.station_text(Board.Slot.BACK_LEFT), "Back")
	var note := SettleAutoPlace.note_text(3, 2)
	assert_eq(_cjk_count(note), 0, "自动补位提示英文: %s" % note)
	assert_string_contains(note, "3")
	var hint := LineupCards.ghost_hint(2)
	assert_eq(_cjk_count(hint), 0, "幽灵格提示英文: %s" % hint)
	for item_id in [
		"lemon_slice",
		"mini_boots",
		"small_quilt",
		"yarn_ball",
		"old_box",
		"bell_collar",
		"bow",
		"bandage",
		"park_bench",
		"morning_fan",
	]:
		var line := ItemCostSignals.line_for(item_id)
		assert_true(line != "", "饰品代价信号英文非空：%s" % item_id)
		assert_eq(_cjk_count(line), 0, "饰品代价信号英文：%s" % line)
	for pose in [
		"belly_up",
		"hide",
		"bath",
		"slipper",
		"towel_cover",
		"yawn",
		"share_fish",
		"tail_guard",
		"sing",
		"swing_towel",
	]:
		var label := BattleFx.pose_label(pose)
		assert_true(label != "" and label != pose, "姿态签英文：%s" % pose)
		assert_eq(_cjk_count(label), 0, "姿态签英文：%s" % label)
	for key in NEW_KEYS:
		var value := I18n.t(str(key), {})
		assert_ne(value, str(key), "英文表有该 key：%s" % key)
		assert_eq(_cjk_count(value), 0, "英文值无中文残留：%s = %s" % [key, value])
	assert_eq(I18n.missing_keys(), [], "切英文后无 missing key")
	I18n.reset()


func test_tables_aligned_and_new_keys_placeholders_match() -> void:
	var zh := GameAssets.json("res://data/i18n/zh_CN.json").get("strings", {}) as Dictionary
	var en := GameAssets.json("res://data/i18n/en_US.json").get("strings", {}) as Dictionary
	assert_eq(en.size(), zh.size(), "zh/en key 数一致")
	assert_eq(
		zh.size(),
		493,
		(
			"界面文案表 342 + 37 个残留静态 key - title.daily 去重 + 首页 13 + 图鉴重设计 9"
			+ " + 带队人阶段折叠 2 + 气泡轮换 2 + 我的页 14 + 摊位 16 + 结算本局代价 1 + 关卡规则 5"
			+ " + 每日分享 11 + 图鉴收集 2 + 战斗双方羁绊 2 + 图鉴新遇见 3 + 设置动效 1 + 图鉴搜索 4 + 选关已通关 1"
			+ " + 图鉴羁绊携带者 1 + 图鉴全分段搜索 2 + 技能面板升星提示 2 + 图鉴 3★ 标记 1 + 摊位佩戴提示 1"
			+ " + 结算本局金币 2 + 摊位气泡轮换 2 + 结算已解锁新关卡 1 + 结算下一关入口 1"
			+ " + 图鉴饰品新遇见 3"
		)
	)
	var re := RegEx.new()
	re.compile("\\{[a-z_]+\\}")
	for key in NEW_KEYS:
		assert_true(zh.has(key), "zh_CN 有新 key：%s" % key)
		assert_true(en.has(key), "en_US 有新 key：%s" % key)
		var zh_ph: Array = []
		for m in re.search_all(str(zh.get(key, ""))):
			zh_ph.append(m.get_string())
		zh_ph.sort()
		var en_ph: Array = []
		for m in re.search_all(str(en.get(key, ""))):
			en_ph.append(m.get_string())
		en_ph.sort()
		assert_eq(en_ph, zh_ph, "占位符一致：%s" % key)
		assert_eq(_cjk_count(str(en.get(key, ""))), 0, "英文值无中文：%s" % key)
