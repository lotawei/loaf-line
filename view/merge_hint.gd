class_name MergeHint
extends RefCounted

## 「2 张同名合 1 升星」可见化（view 层只读 run 的公开查询，不改 sim 规则 / 存档 / 平衡）：
## 从备战席 + 场上数同队已有的同名棋子，折算成「张数」（1★=1 / 2★=2 / 3★=4，2 合 1 级联），
## 给出下一星级还差几张；商店货架「?」的技能说明面板（RunDemoSkillInfo.open_shop_offer）把它
## 作为 `merge_hint` 放进模型，`SkillInfoPaint` 画成一行 `MergeHintLine`。
## 全 static 纯函数 + 一个 Label 构建器；不反向引用 RunDemoSkillInfo / SkillInfoPanel / SkillInfoPaint。

const MAX_STAR := 3


static func star_copies(star: int) -> int:
	## 一张 N★ 折合多少张 1★（2 合 1：1★=1 / 2★=2 / 3★=4）。
	match clampi(star, 1, MAX_STAR):
		2:
			return 2
		3:
			return 4
		_:
			return 1


static func owned_star_counts(run, unit_id: String) -> Dictionary:
	## 跨备战席 + 场上数同名棋子的星级分布：{"1": n, "2": n, "3": n}；纯饰品散件（unit_id 为空）自然不计。
	var out := {"1": 0, "2": 0, "3": 0}
	if run == null or unit_id == "":
		return out
	for i in run.bench_count():
		_add_piece(out, run.bench_piece(i), unit_id)
	for slot in Board.SLOT_COUNT:
		_add_piece(out, run.field_piece(slot), unit_id)
	return out


static func _add_piece(counts: Dictionary, piece: Dictionary, unit_id: String) -> void:
	if str(piece.get("unit_id", "")) != unit_id:
		return
	var star := clampi(int(piece.get("star", 1)), 1, MAX_STAR)
	var key := str(star)
	counts[key] = int(counts.get(key, 0)) + 1


static func progress(counts: Dictionary) -> Dictionary:
	## 折算张数 → 下一星级：{"copies", "need", "target_star", "maxed"}（满 3★ 时 need=0 / maxed=true）。
	var copies := 0
	for star in range(1, MAX_STAR + 1):
		copies += int(counts.get(str(star), 0)) * star_copies(star)
	for star in range(2, MAX_STAR + 1):
		var req := star_copies(star)
		if copies < req:
			return {"copies": copies, "need": req - copies, "target_star": star, "maxed": false}
	return {"copies": copies, "need": 0, "target_star": MAX_STAR, "maxed": true}


static func text_for_progress(p: Dictionary) -> String:
	if bool(p.get("maxed", false)):
		return I18n.t("skill_info.merge_max", {"copies": int(p.get("copies", 0))})
	return (
		I18n
		. t(
			"skill_info.merge_hint",
			{
				"copies": int(p.get("copies", 0)),
				"need": int(p.get("need", 0)),
				"star": int(p.get("target_star", 2)),
			}
		)
	)


static func text(counts: Dictionary) -> String:
	return text_for_progress(progress(counts))


static func line_text(model: Dictionary) -> String:
	## 面板入口：模型里没有 merge_hint（非货架棋子）返回空串，调用方不建节点。
	var raw: Variant = model.get("merge_hint", null)
	if typeof(raw) != TYPE_DICTIONARY:
		return ""
	return text_for_progress(raw)


static func make_line(p: Dictionary) -> Label:
	## 面板一行提示（无描边、caption 字号）：满 3★ 用深绿，其余用橙暗强调「再买几张」。
	var label := Label.new()
	label.name = "MergeHintLine"
	## 面板重绘时旧 body 子节点还排着 queue_free，同名新节点会被 Godot 改名成 @Label@N：
	## 认这条提示用 meta（测试/调用方别只靠节点名）。
	label.set_meta("merge_hint", true)
	label.text = text_for_progress(p)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	var maxed := bool(p.get("maxed", false))
	label.add_theme_color_override(
		"font_color", Color(UiArt.COL_LEAF_DK, 0.95) if maxed else Color(UiArt.COL_ACCENT_DK, 0.95)
	)
	return label
