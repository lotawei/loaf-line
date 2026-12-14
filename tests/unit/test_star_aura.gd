extends GutTest

## 棋子星级视觉三档：`data/vfx/star_aura.json` 决定 1★/2★/3★ 各画什么。
## 这里只验能验的部分：表字段与安全上下限、星级→档位、升星/降星/换卡在**同一张卡**上切换、
## 降星不残留上一档的光、同一张卡不会叠出两套光环、缺表退化成素身。
## 像素长什么样（三档一眼分得出高低、脸没被遮、无边框、粒子不越界）交给截图与肉眼。

const TABLE_PATH := "res://data/vfx/star_aura.json"
const UNIT_ID := "otter_towel"
const AURA_NODE := "StarAura"

var _catalog: UnitCatalog = null
var _textures: Dictionary = {}


func before_all() -> void:
	_catalog = UnitCatalog.new()
	_catalog.load_all()
	_textures = {UNIT_ID: UnitSprites.load_idle_texture(UNIT_ID)}


func _raw_table() -> Dictionary:
	var text := FileAccess.get_file_as_string(TABLE_PATH)
	assert_ne(text, "", "必须存在 %s" % TABLE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "光环表必须是 JSON 对象")
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _tier(star: int) -> Dictionary:
	return ((_raw_table().get("tiers", {}) as Dictionary).get(str(star), {})) as Dictionary


func _host() -> Control:
	var host := Control.new()
	host.size = Vector2(200, 220)
	add_child_autofree(host)
	return host


## 和现有刷新路径一样：先建卡，再走 IdleCardPainter.paint 重画（这里就是在测这条路径）。
func _paint(panel: PanelContainer, star: int, unit_id: String = UNIT_ID) -> void:
	IdleCardPainter.paint(panel, unit_id, 1, 1, star, _catalog, _textures)


func _card(host: Control) -> PanelContainer:
	return UnitCard.build(host, false, 0, Callable())


func _aura_count(panel: PanelContainer) -> int:
	var sprite := panel.get_node("VBoxContainer/Sprite")
	var count := 0
	for child in sprite.get_children():
		if child.name == AURA_NODE:
			count += 1
	return count


func test_table_has_all_three_star_tiers_and_is_valid() -> void:
	var raw := _raw_table()
	assert_true(StarAura.is_valid_table(raw), "光环表结构必须合法")
	var tiers: Dictionary = raw.get("tiers", {})
	for star in [1, 2, 3]:
		assert_true(tiers.has(str(star)), "缺 %d★ 那一档" % star)


func test_tier_numbers_stay_inside_the_safety_bounds() -> void:
	## alpha 超了会糊白、周期太短会闪烁、粒子太多成噪点、半径太大越出卡片内框。
	for star in [2, 3]:
		var tier := _tier(star)
		var glow: Dictionary = tier.get("glow", {})
		var motes: Dictionary = tier.get("motes", {})
		var ground: Dictionary = tier.get("ground_ring", {})
		assert_lte(float(glow.get("alpha", 1.0)), StarAura.MAX_ALPHA, "%d★ 外光太亮" % star)
		assert_lte(float(glow.get("rim_alpha", 1.0)), StarAura.MAX_ALPHA, "%d★ 轮廓光太亮" % star)
		assert_between(
			float(glow.get("pulse_sec", 0.0)),
			StarAura.MIN_PULSE_SEC,
			StarAura.MAX_PULSE_SEC,
			"%d★ 外光呼吸周期要落在 1~4 秒" % star
		)
		assert_lte(float(glow.get("radius", 999.0)), StarAura.MAX_RADIUS, "%d★ 外光越出卡片" % star)
		assert_lte(int(motes.get("count", 99)), StarAura.MAX_PARTICLES, "%d★ 粒子太多" % star)
		assert_between(
			float(motes.get("period_sec", 0.0)),
			StarAura.MIN_PULSE_SEC,
			StarAura.MAX_PULSE_SEC,
			"%d★ 粒子周期要落在 1~4 秒" % star
		)
		assert_lte(float(ground.get("alpha", 0.0)), StarAura.MAX_ALPHA, "%d★ 脚下光环太亮" % star)


func test_one_star_draws_nothing_at_all() -> void:
	## 1★ 素身：不画光、不跑粒子，连 _process 都不开。
	assert_true(StarAura.spec_for(1).is_empty(), "1★ 不该有任何光效参数")


func test_two_and_three_star_get_stronger() -> void:
	var two := StarAura.spec_for(2)
	var three := StarAura.spec_for(3)
	assert_false(two.is_empty(), "2★ 要有柔光")
	assert_false(three.is_empty(), "3★ 要有轮廓光")
	assert_gt(float(three["glow"]["alpha"]), float(two["glow"]["alpha"]), "3★ 必须比 2★ 亮")
	assert_gt(float(three["glow"]["radius"]), float(two["glow"]["radius"]), "3★ 光晕更大")
	assert_eq(int(two["motes"]["count"]), 1, "2★ 一颗漂浮光点")
	assert_between(int(three["motes"]["count"]), 4, StarAura.MAX_PARTICLES, "3★ 4~6 颗上浮粒子")
	assert_almost_eq(float(two["ground"]["alpha"]), 0.0, 0.001, "2★ 没有脚下光环")
	assert_gt(float(three["ground"]["alpha"]), 0.0, "3★ 要有脚下光环")
	assert_lt(
		float(three["glow"]["pulse_sec"]), float(two["glow"]["pulse_sec"]), "3★ 呼吸更快（1.8s < 2.4s）"
	)


func test_painting_a_card_mounts_exactly_one_aura() -> void:
	var panel := _card(_host())
	_paint(panel, 2)
	_paint(panel, 2)
	_paint(panel, 3)
	assert_eq(_aura_count(panel), 1, "同一张卡只能有一个光环节点，不许叠两套光")
	assert_not_null(StarAura.of(panel), "光环节点要挂得上")


func test_star_up_switches_the_same_card_without_rebuilding_it() -> void:
	var panel := _card(_host())
	_paint(panel, 1)
	var node := StarAura.of(panel)
	assert_not_null(node, "1★ 也要留有节点，升星时才不用重建卡")
	assert_false(node.is_active(), "1★ 素身时不应激活")
	assert_almost_eq(node.glow_alpha(), 0.0, 0.001)
	assert_eq(node.mote_count(), 0)
	var instance_id := node.get_instance_id()

	_paint(panel, 3)
	var upgraded := StarAura.of(panel)
	assert_eq(upgraded.get_instance_id(), instance_id, "升星必须复用同一张卡上的同一个节点")
	assert_true(upgraded.is_active(), "3★ 必须激活")
	assert_between(upgraded.mote_count(), 4, StarAura.MAX_PARTICLES, "3★ 粒子数要跟上")
	assert_gt(upgraded.glow_alpha(), 0.0)
	assert_gt(upgraded.ground_alpha(), 0.0)
	assert_true(upgraded.visible, "3★ 光效要看得见")


func test_star_down_leaves_no_residue() -> void:
	## 降星（3★ → 1★）必须逐项归零，不许留上一层的光。
	var panel := _card(_host())
	_paint(panel, 3)
	var node := StarAura.of(panel)
	assert_true(node.is_active(), "前提：先真的挂上了 3★ 光效")
	_paint(panel, 1)
	var after := StarAura.of(panel)
	assert_almost_eq(after.glow_alpha(), 0.0, 0.001, "降星后外光 alpha 必须归零")
	assert_almost_eq(after.ground_alpha(), 0.0, 0.001, "降星后脚下光环 alpha 必须归零")
	assert_eq(after.mote_count(), 0, "降星后粒子数必须归零")
	assert_false(after.is_active(), "降星后不许还标着激活")
	assert_false(after.visible, "降星后节点必须隐藏")
	assert_eq(_aura_count(panel), 1, "降星不许留下第二个节点")


func test_swapping_the_unit_repaints_the_aura_not_the_card() -> void:
	## 换卡：同一张卡从 3★ 水獭换成 1★ 另一只，光效跟着走。
	var panel := _card(_host())
	_paint(panel, 3)
	assert_true(StarAura.of(panel).is_active(), "前提：3★ 亮着")
	_paint(panel, 1, "corgi_wiggle")
	assert_false(StarAura.of(panel).is_active(), "换了 1★ 的卡，光效必须跟着降档")


func test_empty_slot_clears_the_aura() -> void:
	var panel := _card(_host())
	_paint(panel, 3)
	_paint(panel, 1, "")
	var node := StarAura.of(panel)
	if node != null:
		assert_false(node.is_active(), "空格不许留光")
		assert_false(node.visible, "空格不许留可见节点")


func test_missing_table_degrades_to_plain_body() -> void:
	## 表缺失 / 结构坏掉：不是崩，也不是全场发光——一律当 1★ 素身。
	assert_false(StarAura.is_valid_table({}), "空表必须判为不合法")
	for star in [1, 2, 3]:
		assert_true(StarAura.spec_in({}, star).is_empty(), "缺表时 %d★ 也要素身" % star)
	assert_false(StarAura.is_valid_table({"tiers": {"2": {"glow": {"alpha": 0.9}}}}))
	assert_false(StarAura.is_valid_tier({"glow": {"alpha": 0.9}}), "alpha 越界必须拒绝该档")


func test_aura_never_repaints_the_sprite_itself() -> void:
	## 硬约束：立绘必须完全不透明。星级光只加层，绝不改立绘的 modulate / self_modulate。
	var panel := _card(_host())
	var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
	_paint(panel, 3)
	assert_eq(sprite.self_modulate, Color(1, 1, 1, 1), "3★ 立绘也必须完全不透明")
	assert_eq(sprite.modulate, Color(1, 1, 1, 1), "3★ 不许调亮立绘")
	var node := StarAura.of(panel)
	assert_true(node.show_behind_parent, "光效必须画在立绘后面，才不可能盖住脸")
	assert_eq(node.mouse_filter, Control.MOUSE_FILTER_IGNORE, "光效不许挡住卡片点击")
