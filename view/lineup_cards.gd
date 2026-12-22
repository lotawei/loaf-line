class_name LineupCards
extends RefCounted

## 上阵 / 商店屏棋盘卡片的绘制（从 run_demo 抽出，守住 max-file-lines）。
## 数据格走 IdleCardPainter 的待机卡；数据空、但本场阵亡后被创可贴规则送回备战席的格子，
## 画成「回备战席」幽灵格 —— 否则玩家在棋盘上一个棋都看不到，只能靠一键上阵反推棋子还在。


static func snapshot_field(run: RunLoop) -> Dictionary:
	## 开战前一瞬的「站位 → uid」。阵亡回备战席之后，靠它对上「这格原来是哪一只」。
	var out: Dictionary = {}
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = run.field_piece(slot)
		if piece.is_empty():
			continue
		var uid := int(piece.get("uid", 0))
		if uid > 0:
			out[slot] = uid
	return out


static func ghost_piece(slot: int, run: RunLoop, pre_battle: Dictionary) -> Dictionary:
	## 这格空了，但开战那会儿站着的棋子现在已经带创可贴躺在备战席 → 就是它回席了。
	if run.field_unit_id(slot) != "":
		return {}
	if not pre_battle.has(slot):
		return {}
	var uid := int(pre_battle[slot])
	if uid <= 0:
		return {}
	for i in run.bench_count():
		var piece: Dictionary = run.bench_piece(i)
		if int(piece.get("uid", 0)) != uid:
			continue
		if bool(piece.get("bandage", false)):
			return piece
	return {}


static func ghost_count(run: RunLoop, pre_battle: Dictionary) -> int:
	var count := 0
	for slot in Board.SLOT_COUNT:
		if not ghost_piece(slot, run, pre_battle).is_empty():
			count += 1
	return count


static func ghost_hint(count: int) -> String:
	return I18n.t("lineup.ghost_hint", {"count": count})


static func refresh_player(
	run: RunLoop,
	panels: Dictionary,
	catalog: UnitCatalog,
	idle_textures: Dictionary,
	pre_battle: Dictionary,
	selected_field: int,
	has_selected_bench: bool
) -> void:
	for slot in Board.SLOT_COUNT:
		var panel: PanelContainer = panels[slot]
		var piece: Dictionary = run.field_piece(slot)
		var unit_id := str(piece.get("unit_id", "")) if not piece.is_empty() else ""
		if unit_id == "":
			var ghost: Dictionary = ghost_piece(slot, run, pre_battle)
			if not ghost.is_empty():
				UnitCard.set_state(panel, false, false, false)
				IdleCardPainter.paint_ghost(
					panel,
					str(ghost.get("unit_id", "")),
					int(ghost.get("star", 1)),
					catalog,
					idle_textures
				)
				continue
		var star := int(piece.get("star", 1)) if not piece.is_empty() else 1
		IdleCardPainter.paint(panel, unit_id, 1, 1, star, catalog, idle_textures)
		UnitCard.set_state(
			panel, unit_id != "", slot == selected_field, has_selected_bench and unit_id == ""
		)


static func refresh_enemy(
	run: RunLoop, panels: Dictionary, catalog: UnitCatalog, idle_textures: Dictionary
) -> void:
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = run.enemy_field_piece(slot)
		var unit_id := str(piece.get("unit_id", "")) if not piece.is_empty() else ""
		var star := int(piece.get("star", 1)) if not piece.is_empty() else 1
		IdleCardPainter.paint(panels[slot], unit_id, 1, 1, star, catalog, idle_textures)
		UnitCard.set_state(panels[slot], unit_id != "", false)


static func refresh_cards(demo: Node) -> void:
	## run_demo 的棋盘卡刷新入口（原 _refresh_lineup_field_cards / _refresh_lineup_enemy_cards 原样迁出）。
	refresh_player(
		demo._run,
		demo._player_slots,
		demo._catalog,
		demo._idle_textures,
		demo._pre_battle_field,
		demo._selected_field,
		demo._selected_bench >= 0
	)
	refresh_enemy(demo._run, demo._enemy_slots, demo._catalog, demo._idle_textures)


static func idle_texture_cache() -> Dictionary:
	## 待机卡立绘缓存（unit_id → Texture；缺图的跳过）：原 run_demo._cache_idle_textures。
	var out: Dictionary = {}
	for unit_id in RunLoop.lean_unit_ids():
		var tex := UnitSprites.load_idle_texture(unit_id)
		if tex != null:
			out[unit_id] = tex
	return out
