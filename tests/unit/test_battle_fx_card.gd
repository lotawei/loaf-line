extends GutTest

## battle-fx-extract：BattleFx 的棋子卡绘制 / HP 叠层块拆到 BattleFxCard 后的行为契约。
## 只验证原样搬迁（节点名 / HP·状态文案 / 阈值 / 回初态 / 薄委托同源 / 源码红线）。


func _opts(extra: Dictionary = {}) -> Dictionary:
	var opts := {
		"idle_tex": null,
		"unit_name": "测试棋子",
		"unit_color": Color.WHITE,
		"highlight": {},
		"status_overlay": {},
		"bubble_text": {},
		"float_text": {},
		"col_pink": Color.PINK,
	}
	for k in extra.keys():
		opts[k] = extra[k]
	return opts


func _battle_unit() -> Combatant:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(7)
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.go_to_lineup()
	run.begin_battle()
	var unit: Combatant = run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_not_null(unit, "前置：拿到一个真实战斗单位")
	return unit


func _new_card() -> PanelContainer:
	var host := Control.new()
	add_child_autofree(host)
	return UnitCard.build(host, false, 0, Callable())


func _paint(
	fx: BattleFx, panel: PanelContainer, unit: Combatant, key: String, extra: Dictionary = {}
) -> void:
	fx.paint_battle_card(panel, unit, key, _opts(extra))


func test_paint_battle_card_writes_the_same_card_nodes() -> void:
	var unit := _battle_unit()
	var panel := _new_card()
	var fx := BattleFx.new()
	var key := "%d:%d" % [Battle.Side.PLAYER, Board.Slot.FRONT_LEFT]
	_paint(fx, panel, unit, key)
	assert_eq(str(panel.get_meta("battle_key", "")), key, "battle_key meta 落位")
	assert_eq(str(panel.get_meta("arena_unit_id", "")), unit.unit_id, "arena_unit_id meta 落位")
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	assert_eq(name_l.text, "测试棋子", "非棋盘卡显示棋子名")
	assert_true(name_l.visible)
	var hp_l: Label = panel.get_node("VBoxContainer/Hp")
	assert_eq(hp_l.text, "%d/%d" % [unit.hp, unit.max_hp], "HP 文本基线")
	assert_true(hp_l.visible)
	var bar: ProgressBar = panel.get_node("VBoxContainer/Bar")
	assert_eq(bar.max_value, float(maxi(unit.max_hp, 1)))
	assert_almost_eq(bar.value, float(unit.hp), 0.001)
	var st: Label = panel.get_node("VBoxContainer/Status")
	assert_false(st.visible, "无状态时 Status 隐藏")
	var bubble: Label = panel.find_child("Bubble", true, false)
	assert_false(bubble.visible, "无气泡时隐藏")
	var flo: Label = panel.find_child("Float", true, false)
	assert_false(flo.visible, "无飘字时隐藏")


func test_hp_state_for_thresholds_and_transitions() -> void:
	var fx := BattleFx.new()
	var cfg := HpBarFx.config()
	var unit := Combatant.new()
	unit.unit_id = "snore_cotton"
	unit.max_hp = 10
	unit.hp = 10
	var st := BattleFxCard.hp_state_for(fx, "0:0", unit, cfg)
	assert_false(bool(st.get("lag_active", true)), "首次出现不动画")
	assert_almost_eq(float(st.get("trail", 0.0)), 1.0, 0.001)
	assert_eq(fx.hp_states.get("0:0"), st, "状态写进 host.hp_states")
	# 掉血 → 拖尾 + 闪白 + 伤害跳动
	unit.hp = 4
	st = BattleFxCard.hp_state_for(fx, "0:0", unit, cfg)
	assert_true(bool(st.get("lag_active", false)), "掉血起拖尾")
	assert_almost_eq(float(st.get("lag_from", 0.0)), 1.0, 0.001, "拖尾从旧血量比例起")
	assert_gt(float(st.get("flash_left", 0.0)), 0.0, "掉血闪白")
	assert_eq(str(st.get("pop_kind", "")), "damage")
	assert_eq(int(st.get("hp", 0)), 4)
	# 回血 → 残影直接归位 + 治疗跳动
	unit.hp = 8
	st = BattleFxCard.hp_state_for(fx, "0:0", unit, cfg)
	assert_false(bool(st.get("lag_active", true)), "回血收起拖尾")
	assert_almost_eq(float(st.get("trail", 0.0)), 0.8, 0.001, "残影直接归位")
	assert_eq(str(st.get("pop_kind", "")), "heal")
	# 换最大生命 → 重开，不继承旧动画
	var prev := st
	unit.max_hp = 20
	unit.hp = 20
	st = BattleFxCard.hp_state_for(fx, "0:0", unit, cfg)
	assert_ne(st, prev, "换 max_hp 视为新状态")
	assert_false(bool(st.get("lag_active", true)))
	assert_almost_eq(float(st.get("trail", 0.0)), 1.0, 0.001)


func test_apply_hp_pop_and_reset_hp_card_return_to_idle() -> void:
	var fx := BattleFx.new()
	var cfg := HpBarFx.config()
	var panel := _new_card()
	var hp_l: Label = panel.get_node("VBoxContainer/Hp")
	var st := {
		"pop_kind": "damage",
		"pop_total": 0.3,
		"pop_left": 0.3,
	}
	BattleFxCard.apply_hp_pop(hp_l, st, cfg, false)
	assert_almost_eq(hp_l.scale.x, float(cfg["hp_pop_scale"]), 0.001, "pop 起点按配置放大")
	var t0: float = hp_l.scale.x
	st["pop_left"] = 0.0
	BattleFxCard.apply_hp_pop(hp_l, st, cfg, false)
	assert_eq(hp_l.scale, Vector2.ONE, "pop 结束精确回 1.0")
	assert_eq(hp_l.pivot_offset, Vector2.ZERO)
	assert_gt(t0, 1.0, "放大档是 >1")
	BattleFxCard.reset_hp_card(panel)
	assert_eq(hp_l.scale, Vector2.ONE)
	assert_eq(hp_l.pivot_offset, Vector2.ZERO)
	var base := Color(UiArt.COL_INK, 0.72)
	assert_eq(hp_l.get_theme_color("font_color"), base, "非棋盘卡回墨色 0.72")
	assert_null(HpBarFx.of(panel), "reset 不新建 HpBarFx 覆层")


func test_hide_card_overlays_clears_texts_bar_and_decal() -> void:
	var unit := _battle_unit()
	var panel := _new_card()
	var fx := BattleFx.new()
	var key := "%d:%d" % [Battle.Side.PLAYER, Board.Slot.FRONT_LEFT]
	_paint(
		fx,
		panel,
		unit,
		key,
		{
			"status_overlay": {key: ["湿"]},
			"highlight": {key: "★"},
			"bubble_text": {key: "呼"},
			"float_text": {key: "-3"},
		}
	)
	var flo: Label = panel.find_child("Float", true, false)
	assert_eq(flo.text, "-3", "飘字写入")
	assert_true(flo.visible)
	var st: Label = panel.get_node("VBoxContainer/Status")
	assert_true(st.visible, "有标记时 Status 显示")
	BattleFx.hide_card_overlays(panel)
	for child_name in ["Star", "Hp", "Status", "Bubble", "Float"]:
		var lab: Label = panel.find_child(child_name, true, false)
		if lab == null:
			continue
		assert_eq(lab.text, "", "%s 清空" % child_name)
		assert_false(lab.visible, "%s 隐藏" % child_name)
	var bar: ProgressBar = panel.get_node("VBoxContainer/Bar")
	assert_false(bar.visible)
	assert_eq(bar.value, 0.0)
	var decal: Control = panel.find_child("Decal", true, false)
	if decal != null:
		assert_false(decal.visible, "Decal 隐藏")


func test_clear_card_fx_uses_host_state_and_resets_sprite() -> void:
	var unit := _battle_unit()
	var panel := _new_card()
	var fx := BattleFx.new()
	var key := "%d:%d" % [Battle.Side.PLAYER, Board.Slot.FRONT_LEFT]
	_paint(fx, panel, unit, key)
	assert_true(fx.hp_states.has(key), "绘制后 host.hp_states 有本格")
	fx.clear_card_fx(panel)
	assert_false(fx.hp_states.has(key), "clear_card_fx 清掉本格 hp 状态")
	var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
	assert_eq(sprite.scale, Vector2.ONE, "立绘复位")
	assert_eq(sprite.rotation_degrees, 0.0)
	var hp_l: Label = panel.get_node("VBoxContainer/Hp")
	assert_eq(hp_l.scale, Vector2.ONE)


func test_thin_delegates_match_helper_and_source_contract() -> void:
	var unit := _battle_unit()
	var key := "%d:%d" % [Battle.Side.PLAYER, Board.Slot.FRONT_LEFT]
	var fx_a := BattleFx.new()
	var panel_a := _new_card()
	_paint(fx_a, panel_a, unit, key, {"float_text": {key: "-2"}})
	var fx_b := BattleFx.new()
	var panel_b := _new_card()
	BattleFxCard.paint_battle_card(fx_b, panel_b, unit, key, _opts({"float_text": {key: "-2"}}))
	assert_eq(
		(panel_a.get_node("VBoxContainer/Hp") as Label).text,
		(panel_b.get_node("VBoxContainer/Hp") as Label).text,
		"薄委托与 helper 同源"
	)
	assert_eq(
		(panel_a.find_child("Float", true, false) as Label).text,
		(panel_b.find_child("Float", true, false) as Label).text
	)
	assert_eq(
		(panel_a.get_node("VBoxContainer/Name") as Label).text,
		(panel_b.get_node("VBoxContainer/Name") as Label).text
	)
	var src := FileAccess.get_file_as_string("res://view/battle_fx.gd")
	assert_lte(src.split("\n").size(), 520, "battle_fx.gd 应 ≤520 行")
	var helper := FileAccess.get_file_as_string("res://view/battle_fx_card.gd")
	assert_gt(helper.length(), 0, "helper 文件存在")
	assert_false(helper.contains("BattleFx."), "helper 不得反向引用 BattleFx")
	assert_true(src.contains("const POSE_KEYS := BattleFxCard.POSE_KEYS"), "POSE_KEYS 别名同源")
	assert_true(src.contains("BattleFxCard.paint_battle_card(self, panel, unit, key, opts)"))
	assert_true(src.contains("static func hide_card_overlays"))
	assert_true(src.contains("static func reset_hp_card"))
