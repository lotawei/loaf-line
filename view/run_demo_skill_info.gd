class_name RunDemoSkillInfo
extends RefCounted

## run_demo 的技能说明接线：面板、货架「?」、选中同步、敌方/战斗只读。
## 不改模拟规则；把逻辑从 run_demo 抽走以守住 max-file-lines。

var panel: SkillInfoPanel
var _demo: Node
var _shop_offer_index: int = -1


func setup(host: Control, demo: Node) -> void:
	_demo = demo
	panel = SkillInfoPanel.new()
	panel.name = "SkillInfoPanel"
	host.add_child(panel)
	panel.buy_pressed.connect(_on_buy_from_panel)
	panel.closed.connect(_on_panel_closed)
	## 说明遮罩外扩到宿主视口，避免逻辑画布 letterbox 露缝
	if host is LogicalCanvas:
		(host as LogicalCanvas).register_host_bleed(panel.get_mask())


func wire_shop_button(btn: Button, index: int) -> void:
	ShopInfoChip.wire(btn, index, Callable(self, "open_shop_offer"))


func wire_bench_buttons(buttons: Array, on_piece: Callable, on_empty: Callable) -> void:
	## 备战席接线：短按走原处理（选中/撤回），长按只开该格只读详情；「?」等价于长按。
	for b in buttons:
		var btn := b as Button
		if btn.has_meta("bench_index"):
			var index := int(btn.get_meta("bench_index"))
			PieceGestures.wire(
				btn, on_piece.bind(index), Callable(self, "open_bench_slot").bind(index)
			)
			ShopInfoChip.wire_bench(btn, index, Callable(self, "open_bench_slot"))
		else:
			btn.pressed.connect(on_empty)


func open_bench_slot(index: int) -> void:
	## 备战席「?」/ 长按：只打开该格只读说明，不改选中，不装备、不上阵、不换位、不撤回。
	var run: RunLoop = _demo._run
	var phase := int(run.snapshot()["phase"])
	if phase != RunLoop.Phase.SHOP and phase != RunLoop.Phase.LINEUP:
		return
	if index < 0 or index >= run.bench_count():
		return
	_shop_offer_index = -1
	_apply_dock()
	var piece: Dictionary = run.bench_piece(index)
	var item_id := str(piece.get("item_id", ""))
	if str(piece.get("unit_id", "")) == "":
		if item_id == "":
			return
		_present(SkillInfoCopy.build_item(item_id), "readonly", ItemArt.texture_for(item_id))
		return
	_show_piece(piece, "readonly", I18n.t("skill_info.side_player"))


func open_field_slot(slot: int) -> void:
	## 我方棋盘棋子长按：只读详情，不改选中、不落子。
	var run: RunLoop = _demo._run
	var phase := int(run.snapshot()["phase"])
	if phase != RunLoop.Phase.SHOP and phase != RunLoop.Phase.LINEUP:
		return
	if slot < 0 or slot >= Board.SLOT_COUNT or run.field_unit_id(slot) == "":
		return
	_shop_offer_index = -1
	_apply_dock()
	_show_piece(run.field_piece(slot), "readonly", I18n.t("skill_info.side_player"))


func open_slot_detail(is_player: bool, slot: int) -> void:
	## 长按棋盘格：战斗/敌方看只读详情；我方布阵相位看该格棋子详情。
	var phase := int(_demo._run.snapshot()["phase"])
	if phase == RunLoop.Phase.BATTLE:
		show_battle_slot(is_player, slot)
		return
	if phase != RunLoop.Phase.SHOP and phase != RunLoop.Phase.LINEUP:
		return
	if not is_player:
		if phase == RunLoop.Phase.LINEUP:
			show_enemy_slot(slot)
		return
	open_field_slot(slot)


func open_shop_offer(index: int) -> void:
	var run: RunLoop = _demo._run
	var offers: Array = run.shop_offers()
	if index < 0 or index >= offers.size():
		return
	var offer: Dictionary = offers[index]
	if bool(offer.get("sold", false)):
		return
	_shop_offer_index = index
	_apply_dock()
	var unit_id := str(offer.get("unit_id", ""))
	var item_id := str(offer.get("item_id", ""))
	var price := run.shop_price_for_offer(offer)
	var model: Dictionary
	var tex: Texture2D = null
	if unit_id != "":
		model = (
			SkillInfoCopy
			. build(
				_demo._catalog,
				unit_id,
				1,
				{
					"price": price,
					"habit_progress": _habit_progress(),
					"merge_hint": MergeHint.progress(MergeHint.owned_star_counts(run, unit_id)),
				}
			)
		)
		tex = _demo._idle_textures.get(unit_id, null)
	elif item_id != "":
		model = SkillInfoCopy.build_item(item_id, price)
		tex = ItemArt.texture_for(item_id)
	else:
		return
	_present(model, "shop", tex)


func _apply_dock() -> void:
	## 商店的我方棋盘在屏幕上半部：面板停到棋盘下方。上阵/战斗保持上半部。
	var phase := int(_demo._run.snapshot()["phase"])
	panel.set_dock(
		SkillInfoPanel.DOCK_SHOP if phase == RunLoop.Phase.SHOP else SkillInfoPanel.DOCK_UPPER
	)


func sync_selection() -> void:
	## 选中/取消选中不再自动弹出或关闭详情：详情只由长按棋子或点「?」打开。
	## 选中变化时若详情还开着（脚本/测试直调路径），关掉，避免残留模态层。
	if panel != null and panel.is_open():
		panel.close_panel()


func show_enemy_slot(slot: int) -> void:
	var piece: Dictionary = _demo._run.enemy_field_piece(slot)
	if str(piece.get("unit_id", "")) == "":
		return
	_shop_offer_index = -1
	_apply_dock()
	_show_piece(piece, "readonly", I18n.t("skill_info.side_enemy"))


func show_battle_slot(is_player: bool, slot: int) -> void:
	var battle: Battle = _demo._run.battle()
	if battle == null:
		return
	var side := Battle.Side.PLAYER if is_player else Battle.Side.ENEMY
	var unit: Combatant = battle.get_combatant(side, slot)
	if unit == null:
		return
	var unit_id := unit.unit_id
	var star := _guess_star(unit)
	var opts := {
		"hp_now": unit.hp,
		"side_label":
		I18n.t("skill_info.side_player") if is_player else I18n.t("skill_info.side_enemy"),
		"habit_progress": _habit_progress(),
	}
	var item_id := unit.item_id()
	if item_id != "":
		opts["item_id"] = item_id
	## 战斗中攻血以单位当前值为准（已含星级缩放）
	var model := SkillInfoCopy.build(_demo._catalog, unit_id, star, opts)
	## 用实战 atk/hp 覆盖（避免再乘一次）
	model["atk"] = unit.atk
	model["hp"] = unit.max_hp
	model["hp_now"] = unit.hp
	## 技能正文里的当前伤害跟实战 atk
	if str(model.get("unit_id", "")) == "otter_towel":
		var body := str(model.get("skill_body", ""))
		model["skill_body"] = _replace_current_damage(body, unit.atk)
	_shop_offer_index = -1
	_apply_dock()
	_present(model, "readonly", _demo._idle_textures.get(unit_id, null))


func close_panel() -> void:
	_shop_offer_index = -1
	panel.close_panel()


func _show_piece(piece: Dictionary, mode: String, side_label: String) -> void:
	var unit_id := str(piece.get("unit_id", ""))
	if unit_id == "":
		return
	var star := int(piece.get("star", 1))
	var opts := {"side_label": side_label, "habit_progress": _habit_progress()}
	var item_id := str(piece.get("item_id", ""))
	if item_id != "":
		opts["item_id"] = item_id
	var model := SkillInfoCopy.build(_demo._catalog, unit_id, star, opts)
	_present(model, mode, _demo._idle_textures.get(unit_id, null))


func _present(model: Dictionary, mode: String, texture: Texture2D = null) -> void:
	## 打开详情即锁底层：面板打开期间出售按钮不可点；关闭时在 _on_panel_closed 里恢复。
	panel.show_model(model, mode, texture)
	_refresh_sell()


func _on_panel_closed() -> void:
	_shop_offer_index = -1
	_refresh_sell()


func _refresh_sell() -> void:
	if _demo != null and _demo._copy != null:
		_demo._copy.refresh_sell_button()


func _on_buy_from_panel() -> void:
	if _shop_offer_index < 0:
		return
	var idx := _shop_offer_index
	close_panel()
	if _demo.has_method("_on_buy"):
		_demo._on_buy(idx)


func _habit_progress() -> Dictionary:
	## 当前玩家场上阵容的羁绊进度（复用 SynergyModel / Battle.habit_count）。
	return SynergyModel.analyze(_demo._catalog, _demo._run).get("by_habit", {})


func _guess_star(unit: Combatant) -> int:
	## 用攻血反推星级，便于说明面板展示 ★N；对不上就当 1。
	var def: Dictionary = _demo._catalog.get_unit(unit.unit_id)
	var base_atk := int(def.get("atk", 1))
	var base_hp := int(def.get("hp", 1))
	var rarity := str(def.get("rarity", "common"))
	for star in [3, 2, 1]:
		if (
			SkillInfoCopy.scaled_stat(base_atk, star, rarity) == unit.atk
			and SkillInfoCopy.scaled_stat(base_hp, star, rarity) == unit.max_hp
		):
			return star
	## 创可贴开场 -1 血：只比 atk
	for star in [3, 2, 1]:
		if SkillInfoCopy.scaled_stat(base_atk, star, rarity) == unit.atk:
			return star
	return 1


func _replace_current_damage(body: String, atk: int) -> String:
	var key := "当前伤害 "
	var i := body.find(key)
	if i < 0:
		return body
	var start := i + key.length()
	var end := start
	while end < body.length() and body[end] >= "0" and body[end] <= "9":
		end += 1
	return body.substr(0, start) + str(atk) + body.substr(end)
