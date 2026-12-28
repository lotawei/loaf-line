extends GutTest

## view/unit_card_misc.gd（UnitCardMisc：bind_rig / name_color / section_label 从 view/unit_card.gd 迁出）直测 +
## UnitCard 三个同名薄委托契约与行数锁。

const MISC_SCRIPT := preload("res://view/unit_card_misc.gd")
const CARD_SCRIPT := preload("res://view/unit_card.gd")


func _roster_panel() -> PanelContainer:
	var host := Control.new()
	add_child_autofree(host)
	return UnitCardBuild.build(host, false, 0, Callable(), 0.16)


func _arena_panel() -> PanelContainer:
	var host := Control.new()
	add_child_autofree(host)
	return UnitCardArena.build_arena(host, true, 0, func(_s: int) -> void: pass)


func _sprite() -> TextureRect:
	var sprite := TextureRect.new()
	sprite.size = Vector2(112, 112)
	add_child_autofree(sprite)
	return sprite


func test_source_contract_line_locks_and_thin_delegates() -> void:
	var card_text := FileAccess.get_file_as_string("res://view/unit_card.gd")
	var misc_text := FileAccess.get_file_as_string("res://view/unit_card_misc.gd")
	var card_lines := card_text.split("\n").size() - 1
	var misc_lines := misc_text.split("\n").size() - 1
	assert_lte(card_lines, 140, "view/unit_card.gd ≤140 行（实得 %d）" % card_lines)
	assert_lte(misc_lines, 40, "view/unit_card_misc.gd ≤40 行（实得 %d）" % misc_lines)
	assert_true(misc_text.find("class_name UnitCardMisc") >= 0, "class_name 是 UnitCardMisc")
	assert_true(misc_text.find("\nfunc ") < 0, "helper 无实例方法（全 static）")
	assert_true(misc_text.find("UnitCard.") < 0, "helper 不反向引用 UnitCard")
	for fn in ["bind_rig", "name_color", "section_label"]:
		assert_true(misc_text.find("static func %s(" % fn) >= 0, "helper %s 声明为 static" % fn)
		assert_true(card_text.find("return UnitCardMisc.%s(" % fn) >= 0, "UnitCard.%s 为一行委托" % fn)
	var card: Script = CARD_SCRIPT
	var misc: Script = MISC_SCRIPT
	var card_names: Array = []
	for m in card.get_script_method_list():
		card_names.append(str(m.get("name", "")))
	var misc_names: Array = []
	for m in misc.get_script_method_list():
		misc_names.append(str(m.get("name", "")))
	for fn in ["bind_rig", "name_color", "section_label"]:
		assert_true(card_names.has(fn), "UnitCard.%s 薄委托仍在" % fn)
		assert_true(misc_names.has(fn), "UnitCardMisc.%s 为迁出实现" % fn)


func test_name_color_baseline_roster_arena_alpha() -> void:
	var roster := _roster_panel()
	var arena := _arena_panel()
	assert_eq(UnitCardMisc.name_color(roster), Color(UiArt.COL_INK, 0.88), "名单卡默认墨色 0.88")
	assert_eq(UnitCardMisc.name_color(arena), Color(UiArt.COL_PAPER_HI, 0.88), "棋盘卡默认亮纸色 0.88")
	assert_eq(UnitCardMisc.name_color(roster, 0.5), Color(UiArt.COL_INK, 0.5), "alpha 参数透传")
	assert_eq(UnitCardMisc.name_color(null), Color(UiArt.COL_INK, 0.88), "null 面板按名单卡墨色")
	assert_eq(UnitCard.name_color(roster), UnitCardMisc.name_color(roster), "委托与 helper 同源（名册）")
	assert_eq(UnitCard.name_color(arena), UnitCardMisc.name_color(arena), "委托与 helper 同源（棋盘）")


func test_section_label_baseline() -> void:
	var label := UnitCardMisc.section_label("备战席")
	add_child_autofree(label)
	assert_eq(label.text, "备战席", "标题文本")
	assert_eq(label.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT, "左对齐")
	assert_eq(
		label.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"), "标题字号 caption"
	)
	assert_eq(label.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.86), "标题墨色 0.86")
	var host_label := UnitCard.section_label("备战席")
	add_child_autofree(host_label)
	assert_eq(host_label.text, label.text, "委托文本同源")
	assert_eq(
		host_label.get_theme_color("font_color"), label.get_theme_color("font_color"), "委托字色同源"
	)


func test_bind_rig_null_sprite_returns_null() -> void:
	assert_null(UnitCardMisc.bind_rig(null, "otter_towel"), "null sprite 返 null")
	assert_null(UnitCard.bind_rig(null, "otter_towel"), "UnitCard 委托 null sprite 返 null")
	var sprite := _sprite()
	assert_null(UnitCard.bind_rig(sprite, ""), "空 unit_id 不挂 rig（UnitRig 守门）")
	var motion := UnitMotion.attach(sprite)
	assert_not_null(motion, "先挂旧 UnitMotion 供测量")
	assert_null(UnitCard.bind_rig(sprite, ""), "委托空 id 返 null")
	assert_false(motion._suspended, "未挂 rig 时 UnitMotion 不挂起")


func test_bind_rig_attaches_rig_and_suspends_unit_motion() -> void:
	var sprite := _sprite()
	var motion := UnitMotion.attach(sprite)
	assert_not_null(motion, "旧 UnitMotion 存在")
	var rig := UnitCardMisc.bind_rig(sprite, "otter_towel")
	assert_not_null(rig, "真实 sprite + anim 数据挂出 rig")
	assert_true(UnitRig.of(sprite) == rig, "rig 挂在 Sprite 下")
	assert_true(motion._suspended, "有 rig 时旧 UnitMotion 挂起")
	var again := UnitCardMisc.bind_rig(sprite, "otter_towel")
	assert_true(again == rig, "重复绑定复用同一 rig（幂等）")
	assert_true(motion._suspended, "重复绑定仍挂起")


func test_bind_rig_without_motion_and_unknown_unit() -> void:
	var sprite := _sprite()
	var rig := UnitCardMisc.bind_rig(sprite, "otter_towel")
	assert_not_null(rig, "无 UnitMotion 也能挂 rig")
	assert_null(UnitMotion.of(sprite), "不凭空创建 UnitMotion")
	var sprite2 := _sprite()
	var motion := UnitMotion.attach(sprite2)
	var bad := UnitCardMisc.bind_rig(sprite2, "no_such_unit")
	assert_null(bad, "无 anim 数据回退 null")
	assert_false(motion._suspended, "回退时 UnitMotion 不挂起")
	var d_sprite := _sprite()
	var d_motion := UnitMotion.attach(d_sprite)
	var d_rig := UnitCard.bind_rig(d_sprite, "corgi_wiggle")
	assert_not_null(d_rig, "UnitCard 委托同样挂 rig")
	assert_true(d_motion._suspended, "UnitCard 委托同样挂起 UnitMotion")
