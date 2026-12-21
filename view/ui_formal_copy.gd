class_name UiFormalCopy
extends RefCounted

## 正式 UI 文案清单：供 CJK 字体覆盖测试与文案盘点。不含玩法规则。


static func all_strings() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	_append_unique(out, BoardViewLayout.enemy_side_label())
	_append_unique(out, BoardViewLayout.player_side_label())
	_append_unique(out, BoardViewLayout.enemy_deploying_label())
	_append_unique(out, RunPhaseChrome.lineup_deploy_hint())
	_append_unique(out, RunPhaseChrome.empty_field_fight_hint())
	## 空格位的站位提示（前 / 后）
	_append_unique(out, EmptySlotMark.station_text(Board.Slot.FRONT_LEFT))
	_append_unique(out, EmptySlotMark.station_text(Board.Slot.BACK_LEFT))
	for text in _chrome_strings():
		_append_unique(out, text)
	for text in _settle_strings():
		_append_unique(out, text)
	for text in UnitSprites.LEAN_NAMES.values():
		_append_unique(out, str(text))
	var catalog := UnitCatalog.new()
	catalog.load_all()
	for unit_id in catalog.unit_ids():
		var unit: Dictionary = catalog.get_unit(unit_id)
		_append_unique(out, str(unit.get("name", "")))
		## 上阵敌卡正式名带星级，如「负鼠翻车★1」
		_append_unique(out, "%s★1" % str(unit.get("name", "")))
	for text in _habit_names():
		_append_unique(out, text)
	for text in _event_copy():
		_append_unique(out, text)
	_append_unique(out, I18n.t(RunLoop.BANDAGE_COPY_KEY))
	return out


static func _chrome_strings() -> PackedStringArray:
	return PackedStringArray(
		[
			"回商店",
			"开战",
			"去上阵",
			"开始冒险",
			"设置",
			"音效",
			"开",
			"关",
			"返回",
			"趴趴战线",
			"Loaf Line",
			"接受 1 金",
			"跳过",
			"刷新 1 金",
			"备战席 · 8",
			"货架 · 5 格",
			"本场阵容预览 · 前2上后3下",
			"本回合无商店事件",
			"请先接受或跳过商店事件再去上阵",
			"备战席已满，无法撤回",
			"空",
			"暂停",
			"继续",
			"放弃本场（掉 1 心）",
			"速度 ×1",
			"敌方（上）",
			"我方（下）前2后3",
			"我方获胜",
			"敌方获胜",
			"平局",
			"❤ 3/3 · 胜 0/4 · 第 1 回合 · 10 金 · 利息 +1",
			"已售",
			"空",
			"翻肚皮",
			"湿毛巾",
			"歇一拍",
			"掉了一团毛",
			"毛团挡下",
			"组合技",
			"踩出水洼",
			"翻肚皮装死",
			"爬起来了",
			"同伴凑上来补一下",
			"关闭",
			"?",
			"买入 1 金",
			"技能说明",
			"推荐站位 前",
			"推荐站位 后",
			"我方",
			"敌方",
			"常见",
			"少见",
			"稀有",
			## 处世哲学首批 6 只：战斗气泡 / 状态签用字（字体覆盖测试要扫到）
			"免疫",
			"犹豫",
			"和光同尘",
			"无为而治",
			"德不配位",
			"躺平悟道 · 歇一拍",
			"习性（同习性凑够件数才生效）",
			"我方羁绊",
			"上阵棋子凑同羁绊 2 只生效",
			"差1",
			"✓2",
			"全部羁绊",
			"全部羁绊 · 共 7 条",
			"展开全部羁绊",
			"已激活",
			"未激活",
			"已生效",
			"当前队伍：1/2 · 差1",
			"当前队伍：2/2 · 已激活",
			"当前队伍 2 只 · 已激活 2 档 · 下一档 4 只（还差 2 只）",
			"携带棋子：呼噜棉棉★1、猫头鹰歪头★1",
			"午睡俱乐部 2 生效 · 行动后打哈欠，让对面相邻一只犯困 1 拍",
			"点遮罩或「关闭」返回 · 长按货架卡仍是冻结",
			"只读说明 · 点遮罩或「关闭」返回 · 底层点击已锁定",
			"功能菜单",
			"设置",
			"回主页",
			"退出",
			"预留",
			"以后再扩展：这里留一个空位",
			"音效：开",
			"音效：关",
			"回主页？",
			"退出游戏？",
			"继续冒险",
			"回主页会离开本趟冒险，进度不保留。",
			"退出会关闭游戏，本趟冒险进度不保留。",
		]
	)


static func _settle_strings() -> PackedStringArray:
	return PackedStringArray(
		[
			"本场胜利",
			"本场落败",
			"本趟通关",
			"冒险失败",
			"再来一局",
			"回标题",
		]
	)


static func _habit_names() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir := DirAccess.open("res://data/habits")
	if dir == null:
		return out
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if file_name.ends_with(".json"):
			var raw := FileAccess.get_file_as_string("res://data/habits/%s" % file_name)
			var parsed: Variant = JSON.parse_string(raw)
			if typeof(parsed) == TYPE_DICTIONARY:
				var hd: Dictionary = parsed
				_append_unique(out, str(hd.get("name", "")))
				_append_unique(out, str(hd.get("blurb", "")))
				for tier in hd.get("tiers", []):
					if typeof(tier) == TYPE_DICTIONARY:
						_append_unique(out, str((tier as Dictionary).get("name", "")))
						_append_unique(out, str((tier as Dictionary).get("desc", "")))
		file_name = dir.get_next()
	var badges_path := "res://data/ui/habit_badges.json"
	if FileAccess.file_exists(badges_path):
		var parsed_badges: Variant = JSON.parse_string(FileAccess.get_file_as_string(badges_path))
		if typeof(parsed_badges) == TYPE_DICTIONARY:
			var specs: Variant = (parsed_badges as Dictionary).get("habits", {})
			if typeof(specs) == TYPE_DICTIONARY:
				for key in (specs as Dictionary).keys():
					var spec: Variant = (specs as Dictionary)[key]
					if typeof(spec) == TYPE_DICTIONARY:
						_append_unique(out, str((spec as Dictionary).get("glyph", "")))
	return out


static func _event_copy() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir := DirAccess.open("res://data/events")
	if dir == null:
		return out
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if file_name.ends_with(".json"):
			var raw := FileAccess.get_file_as_string("res://data/events/%s" % file_name)
			var parsed: Variant = JSON.parse_string(raw)
			if typeof(parsed) == TYPE_DICTIONARY:
				_append_unique(out, str(parsed.get("name", "")))
				_append_unique(out, str(parsed.get("summary", "")))
		file_name = dir.get_next()
	return out


static func _append_unique(out: PackedStringArray, text: String) -> void:
	if text.is_empty():
		return
	if out.has(text):
		return
	out.append(text)
