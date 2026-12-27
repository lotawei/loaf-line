extends GutTest

## view/unit_card_arena_layout.gd（UnitCardArenaLayout，竞技场棋盘卡缩放/几何块）直测 +
## UnitCardArena 同名薄委托 / 常量别名 / 源码契约。与 unit-card-arena-layout-extract 拆分前逐值一致。

const FOOT := Vector2(60.0, 150.0)
const UNIT_ID := "otter_towel"
const ARENA_SRC := "res://view/unit_card_arena.gd"
const LAYOUT_SRC := "res://view/unit_card_arena_layout.gd"
const ARENA_SCRIPT := preload("res://view/unit_card_arena.gd")
const LAYOUT_SCRIPT := preload("res://view/unit_card_arena_layout.gd")


func _panel(slot := Board.Slot.FRONT_LEFT, is_player := true, piece_scale := 0.7) -> PanelContainer:
	var host := Control.new()
	add_child_autofree(host)
	var panel := UnitCardArena.build_arena(host, is_player, slot, func(_slot: int) -> void: pass)
	panel.size = Vector2(120.0, 180.0)
	panel.set_meta("foot_local", FOOT)
	panel.set_meta("arena_unit_id", UNIT_ID)
	## stage_size 归零 → 舞台缩放回退 1.0，只留 piece_scale 这一份缩放因子
	panel.set_meta("stage_size", Vector2.ZERO)
	panel.set_meta("piece_scale", piece_scale)
	return panel


func _method_names(script: Script) -> Array:
	var out: Array = []
	for m in script.get_script_method_list():
		out.append(str(m.get("name", "")))
	return out


func test_layout_constants_true_source_and_host_aliases() -> void:
	assert_eq(UnitCardArenaLayout.ARENA_META, "arena_piece", "ARENA_META 真值")
	assert_eq(UnitCardArenaLayout.ARENA_SPRITE, 104.0, "ARENA_SPRITE 真值")
	assert_eq(UnitCardArenaLayout.STAR_SIZE, Vector2(40.0, 21.0), "STAR_SIZE 真值")
	assert_eq(UnitCardArenaLayout.STAR_INSET, Vector2(4.0, 10.0), "STAR_INSET 真值")
	assert_eq(UnitCardArena.ARENA_META, UnitCardArenaLayout.ARENA_META, "宿主 ARENA_META 别名")
	assert_eq(UnitCardArena.ARENA_SPRITE, UnitCardArenaLayout.ARENA_SPRITE, "宿主 ARENA_SPRITE 别名")
	assert_eq(UnitCardArena.STAR_SIZE, UnitCardArenaLayout.STAR_SIZE, "宿主 STAR_SIZE 别名")
	assert_eq(UnitCardArena.STAR_INSET, UnitCardArenaLayout.STAR_INSET, "宿主 STAR_INSET 别名")
	assert_eq(UnitCard.ARENA_SPRITE, UnitCardArenaLayout.ARENA_SPRITE, "UnitCard 别名仍同源")


func test_layout_scale_and_foot_local_baselines() -> void:
	var panel := _panel()
	assert_eq(UnitCardArenaLayout.arena_scale(panel), 0.7, "k = 舞台缩放(1.0) × piece_scale")
	assert_eq(UnitCardArenaLayout.arena_foot_local(panel), FOOT, "显式 foot_local 直接采用")
	var host := Control.new()
	add_child_autofree(host)
	var bare := UnitCardArena.build_arena(
		host, true, Board.Slot.FRONT_LEFT, func(_s: int) -> void: pass
	)
	bare.size = Vector2(100.0, 200.0)
	bare.set_meta("foot_ratio", 0.6)
	assert_eq(
		UnitCardArenaLayout.arena_foot_local(bare),
		Vector2(50.0, 120.0),
		"无 foot_local 时按 foot_ratio 兜底"
	)
	bare.size = Vector2(0.5, 60.0)
	assert_eq(UnitCardArenaLayout.arena_scale(bare), 1.0, "宽 ≤1 时 arena_scale 回退 1.0")
	bare.size = Vector2(120.0, 180.0)
	bare.set_meta("piece_scale", 1.0)
	bare.set_meta("stage_size", Vector2(351.0, 400.0))
	assert_almost_eq(
		UnitCardArenaLayout.arena_scale(bare),
		ArenaBoard.stage_scale(Vector2(351.0, 400.0)),
		0.0001,
		"stage_size meta → stage_k"
	)
	bare.set_meta("stage_size", Vector2.ZERO)
	assert_eq(UnitCardArenaLayout.arena_scale(bare), 1.0, "stage_size 归零 → stage_k 回退 1.0")


func test_layout_sprite_and_star_rects_match_formula_and_delegate() -> void:
	var panel := _panel()
	var k := 0.7
	var art := UnitCardArenaLayout.arena_sprite_rect(panel, k)
	var s := UnitCardArenaLayout.ARENA_SPRITE * k
	var pivot := UnitArtFlat.pivot_feet(UNIT_ID)
	var bottom := UnitArtFlat.ground_bottom(UNIT_ID)
	assert_almost_eq(art.size.x, s, 0.0001, "立绘框边长 = ARENA_SPRITE × k")
	assert_almost_eq(art.size.y, s, 0.0001, "立绘框方形")
	assert_almost_eq(
		art.position.x, FOOT.x - s * pivot.x / UnitArtFlat.UNIT_SPACE, 0.0001, "枢轴 x 对草垫中轴"
	)
	assert_almost_eq(
		art.position.y, FOOT.y - s * bottom / UnitArtFlat.UNIT_SPACE, 0.0001, "实际最低点落锚点"
	)
	var star := UnitCardArenaLayout.arena_star_rect(panel, k)
	assert_almost_eq(star.size.x, 40.0 * k, 0.0001, "星级宽随 k 缩放")
	assert_almost_eq(star.size.y, 21.0 * k, 0.0001, "星级高随 k 缩放")
	assert_almost_eq(star.end.x, art.end.x - 4.0 * k, 0.0001, "星级右缘贴立绘框右上角内缩")
	assert_almost_eq(star.position.y, art.position.y + 10.0 * k, 0.0001, "星级顶缘内缩")
	assert_eq(art, UnitCardArena.arena_sprite_rect(panel, k), "helper 与宿主薄委托同值")
	assert_eq(star, UnitCardArena.arena_star_rect(panel, k), "helper 星矩形与宿主薄委托同值")
	## 换一个 piece_scale / 换一只棋子，矩形随之变化（同源派生仍在 helper 内）
	var whale := _panel(Board.Slot.BACK_RIGHT, false, 1.0)
	whale.set_meta("arena_unit_id", "whale_float")
	assert_ne(UnitCardArenaLayout.arena_sprite_rect(whale, 1.0), art, "换棋子 / 换 k 时立绘框按枢轴重算")


func test_layout_apply_scale_relays_parts_and_skips_non_arena() -> void:
	var panel := _panel()
	var twin := _panel()
	var k := 0.7
	UnitCardArenaLayout.apply_arena_scale(panel)
	UnitCardArena.apply_arena_scale(twin)
	var box := panel.get_node("VBoxContainer") as Control
	var ax := FOOT.x
	var ay := FOOT.y
	var info_dy := ArenaLayout.info_offset_y_for("player", Board.Slot.FRONT_LEFT) * k
	var ring := box.get_node("Ring") as Control
	assert_almost_eq(ring.offset_left, ax - 56.0 * k, 0.0001, "椭圆圈左")
	assert_almost_eq(ring.offset_top, ay - 18.0 * k, 0.0001, "椭圆圈上")
	assert_almost_eq(ring.offset_right, ax + 56.0 * k, 0.0001, "椭圆圈右")
	assert_almost_eq(ring.offset_bottom, ay + 18.0 * k, 0.0001, "椭圆圈下")
	var art := UnitCardArenaLayout.arena_sprite_rect(panel, k)
	var sprite := box.get_node("Sprite") as Control
	assert_almost_eq(sprite.offset_left, art.position.x, 0.0001, "立绘框左 = arena_sprite_rect")
	assert_almost_eq(sprite.offset_bottom, art.end.y, 0.0001, "立绘框下")
	var decal := sprite.get_node("Decal") as Control
	assert_eq(decal.custom_minimum_size, Vector2(28.0, 28.0) * k, "贴花尺寸随 k")
	var bar := box.get_node("Bar") as Control
	assert_almost_eq(bar.offset_top, ay - 117.0 * k + info_dy, 0.0001, "血条上含行偏移")
	var bar_fx := box.get_node(HpBarFx.NODE_NAME) as Control
	assert_almost_eq(bar_fx.offset_top, ay - 117.0 * k + info_dy, 0.0001, "血条残影同矩形")
	var hp_l := box.get_node("Hp") as Label
	assert_almost_eq(hp_l.offset_top, ay - 138.0 * k + info_dy, 0.0001, "HP 文本上含行偏移")
	var star_l := box.get_node("Star") as Label
	var star_r := UnitCardArenaLayout.arena_star_rect(panel, k)
	assert_almost_eq(star_l.offset_left, star_r.position.x, 0.0001, "Star 左 = arena_star_rect")
	var pill := box.get_node("Status") as Label
	assert_almost_eq(pill.offset_top, ay - 162.0 * k + info_dy, 0.0001, "Status 上含行偏移")
	## 委托与 helper 逐部件同落位
	var twin_box := twin.get_node("VBoxContainer") as Control
	for part in ["Ring", "Sprite", "Bar", HpBarFx.NODE_NAME, "Hp", "Name", "Star", "Status"]:
		var a := box.get_node(part) as Control
		var b := twin_box.get_node(part) as Control
		assert_eq(
			Vector4(a.offset_left, a.offset_top, a.offset_right, a.offset_bottom),
			Vector4(b.offset_left, b.offset_top, b.offset_right, b.offset_bottom),
			"%s 落位与宿主薄委托一致" % part
		)
	## 非竞技场面板 / null / 无 VBoxContainer 早退不改结构
	var other := PanelContainer.new()
	add_child_autofree(other)
	other.size = Vector2(120.0, 180.0)
	UnitCardArenaLayout.apply_arena_scale(other)
	assert_null(other.get_node_or_null("VBoxContainer"), "非竞技场面板早退不改结构")
	UnitCardArenaLayout.apply_arena_scale(null)
	var stub := PanelContainer.new()
	add_child_autofree(stub)
	stub.set_meta(UnitCardArenaLayout.ARENA_META, true)
	stub.size = Vector2(120.0, 180.0)
	UnitCardArenaLayout.apply_arena_scale(stub)
	assert_eq(stub.size, Vector2(120.0, 180.0), "缺 VBoxContainer 时安全早退")


func test_layout_font_helpers_floor_at_9_and_clamp_above_one() -> void:
	var label := Label.new()
	add_child_autofree(label)
	UnitCardArenaLayout._scale_arena_font(label, 16, 0.2)
	assert_eq(label.get_theme_font_size("font_size"), 9, "缩到 3px 时夹到下限 9px")
	UnitCardArenaLayout._scale_arena_font(label, 20, 1.6)
	assert_eq(label.get_theme_font_size("font_size"), 20, "k>1 时字号不放大（minf(k,1)）")
	UnitCardArenaLayout._scale_arena_font_token(label, "caption", 0.7)
	var expect := maxi(int(round(float(UiThemeConfig.font_size("caption")) * 0.7)), 9)
	assert_eq(
		label.get_theme_font_size("font_size"), expect, "_scale_arena_font_token 按 caption × k"
	)
	## 宿主薄委托同源
	var via_host := Label.new()
	add_child_autofree(via_host)
	UnitCardArena._scale_arena_font_token(via_host, "caption", 0.7)
	assert_eq(
		via_host.get_theme_font_size("font_size"),
		expect,
		"UnitCardArena._scale_arena_font_token 委托与 helper 同值"
	)
	UnitCardArena._scale_arena_font(via_host, 16, 0.2)
	assert_eq(via_host.get_theme_font_size("font_size"), 9, "UnitCardArena._scale_arena_font 委托同值")


func test_layout_source_contract_and_thin_delegates() -> void:
	var arena_text := FileAccess.get_file_as_string(ARENA_SRC)
	var layout_text := FileAccess.get_file_as_string(LAYOUT_SRC)
	var arena_lines := arena_text.split("\n").size() - 1
	var layout_lines := layout_text.split("\n").size() - 1
	assert_lte(arena_lines, 340, "view/unit_card_arena.gd ≤340 行（实得 %d）" % arena_lines)
	assert_lte(layout_lines, 300, "view/unit_card_arena_layout.gd ≤300 行（实得 %d）" % layout_lines)
	assert_true(
		layout_text.find("class_name UnitCardArenaLayout") >= 0, "class_name 是 UnitCardArenaLayout"
	)
	assert_true(layout_text.find("extends RefCounted") >= 0, "helper 是 RefCounted 纯静态")
	assert_true(layout_text.find("UnitCardArena.") < 0, "helper 不反向引用 UnitCardArena")
	var arena_names := _method_names(ARENA_SCRIPT)
	var layout_names := _method_names(LAYOUT_SCRIPT)
	for moved in [
		"arena_scale",
		"arena_foot_local",
		"arena_sprite_rect",
		"arena_star_rect",
		"apply_arena_scale",
		"_scale_arena_font_token",
		"_scale_arena_font",
	]:
		assert_true(arena_names.has(moved), "UnitCardArena.%s 薄委托仍在" % moved)
		assert_true(layout_names.has(moved), "UnitCardArenaLayout.%s 为迁出实现" % moved)
		assert_true(
			arena_text.find("UnitCardArenaLayout.%s(" % moved) >= 0,
			"UnitCardArena.%s 是一行薄委托" % moved
		)
	## 宿主保留原职块
	for kept in ["build_arena", "is_arena", "empty_panel_style", "_anchor_rect", "set_arena_ring"]:
		assert_true(arena_names.has(kept), "UnitCardArena.%s 仍留宿主" % kept)
	for moved_impl in [
		"ArenaBoard.stage_scale",
		"UnitArtFlat.pivot_feet",
		"info_offset_y_for",
		"ArenaLayout.stage_rect"
	]:
		assert_true(
			arena_text.find(moved_impl) < 0, "布局实现 %s 已迁出 view/unit_card_arena.gd" % moved_impl
		)
	var arena: Script = ARENA_SCRIPT
	assert_true(arena.get_script_constant_map().has("ArenaRing"), "ArenaRing 仍在宿主")
	assert_true(layout_text.find("class ArenaRing") < 0, "ArenaRing 不随布局块迁移")
