extends GutTest

## view/unit_card_shop.gd（从 view/unit_card.gd 迁出的货架 / 备战席卡块）直测 +
## UnitCard 同名薄委托 / 常量别名契约。节点名、meta、价格档色、Sold 覆盖、备战席草窝三态与原实现逐字一致。

const CARD_SCRIPT := preload("res://view/unit_card.gd")
const SHOP_SCRIPT := preload("res://view/unit_card_shop.gd")


func _offer(price: int, unit_id := "otter_towel", item_id := "") -> Dictionary:
	return {
		"unit_id": unit_id,
		"item_id": item_id,
		"name": "水獭毛巾",
		"price": price,
		"cost": "",
		"habits": [],
	}


func _tex() -> Texture2D:
	return ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))


func test_shop_card_nodes_and_price_tier_colors_baseline() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var tex := _tex()
	for price in [1, 2, 3]:
		var btn := UnitCardShop.shop_offer_button(_offer(price), tex, "前排")
		host.add_child(btn)
		assert_eq(btn.custom_minimum_size, Vector2(116.0, 148.0), "%d 金卡统一 116×148" % price)
		assert_eq(btn.size_flags_vertical, Control.SIZE_SHRINK_CENTER, "卡片垂直居中不拉伸")
		assert_eq(int(btn.get_meta("price_tier", 0)), price, "price_tier meta")
		var want_key := "card_shop_normal" if price == 1 else "card_shop_t%d_normal" % price
		assert_eq(str(btn.get_meta("card_texture", "")), want_key, "card_texture meta 按档")
		for style_state in ["normal", "hover", "pressed", "disabled", "focus"]:
			assert_true(
				btn.get_theme_stylebox(style_state) is StyleBoxEmpty,
				"%d 金卡 %s 态透明热区（无纸底无描边）" % [price, style_state]
			)
		var box := btn.get_node_or_null("CardBox") as VBoxContainer
		assert_not_null(box, "CardBox 路径契约")
		var plate := box.get_node_or_null("SpritePlate") as Panel if box != null else null
		assert_not_null(plate, "SpritePlate 路径契约")
		if plate != null:
			assert_eq(plate.custom_minimum_size, Vector2(60.0, 60.0), "软垫 = 立绘 48 + 12")
			var psb := plate.get_theme_stylebox("panel") as StyleBoxFlat
			assert_not_null(psb, "软垫半透明圆角底")
			if psb != null:
				var want_band := UnitCardShop.shop_tier_band_color(price)
				assert_almost_eq(psb.bg_color.r, want_band.r, 0.001, "软垫色 = tier band")
				assert_almost_eq(psb.bg_color.g, want_band.g, 0.001, "软垫色 = tier band")
				assert_almost_eq(psb.bg_color.a, 0.28, 0.01, "软垫 alpha 0.28")
				assert_eq(psb.border_width_left + psb.border_width_top, 0, "软垫无描边")
			var sprite := plate.get_node_or_null("Sprite") as TextureRect
			assert_not_null(sprite, "Sprite 在软垫内")
			if sprite != null:
				assert_eq(sprite.texture, tex, "立绘原样挂上")
		assert_not_null(box.get_node_or_null("Name") as Label, "Name 路径契约")
		assert_null(btn.find_child("CostLine", true, false), "空代价不出 CostLine")
		var price_l := btn.find_child("Price", true, false) as Label
		assert_not_null(price_l, "Price 路径契约")
		if price_l != null:
			assert_eq(price_l.text, I18n.t("shop.price", {"price": price}), "价格文案走 i18n")
			assert_eq(
				price_l.get_theme_color("font_color"),
				UnitCardShop.shop_tier_price_color(price),
				"价格字色 = tier price"
			)
		assert_not_null(btn.find_child("Pref", true, false), "前/后排标签 Pref")
		var band := btn.get_node_or_null("TierBand") as ColorRect
		assert_not_null(band, "TierBand 兼容节点仍在")
		if band != null:
			assert_almost_eq(band.color.a, 0.0, 0.01, "顶栏实色条透明占位")
			assert_eq(int(band.get_meta("price_tier", 0)), price, "色带记录价格档")


func test_shop_offer_item_placeholder_icon_and_habits_badge() -> void:
	var host := Control.new()
	add_child_autofree(host)
	## 纯饰品（无 unit_id、tex=null）：按 item id 取占位图标，不留空白
	var item_btn := UnitCardShop.shop_offer_button(
		{"unit_id": "", "item_id": "warm_pad", "name": "暖垫", "price": 2, "cost": ""}, null, "饰品"
	)
	host.add_child(item_btn)
	var sprite := item_btn.find_child("Sprite", true, false) as TextureRect
	assert_not_null(sprite, "饰品卡仍有 Sprite")
	if sprite != null:
		var want_icon := ItemArt.texture_for("warm_pad")
		assert_not_null(sprite.texture, "饰品卡不空白，有占位图标")
		assert_not_null(want_icon, "warm_pad 有占位图标")
		if sprite.texture != null and want_icon != null:
			assert_eq(
				sprite.texture.get_image().get_data(),
				want_icon.get_image().get_data(),
				"饰品按 item id 取占位图标"
			)
	var offer := _offer(1)
	offer["habits"] = ["fluffy"]
	var habit_btn := UnitCardShop.shop_offer_button(offer, _tex(), "")
	assert_not_null(habit_btn.find_child("HabitBadges", true, false), "习性强加角标行")
	var cost_offer := _offer(1)
	cost_offer["cost"] = "卖掉后回到货架"
	var cost_btn := UnitCardShop.shop_offer_button(cost_offer, _tex(), "")
	var cost_l := cost_btn.find_child("CostLine", true, false) as Label
	assert_not_null(cost_l, "有代价时出 CostLine")
	if cost_l != null:
		assert_eq(cost_l.get_theme_color("font_color"), UiArt.COL_PINK, "代价用粉字")
		assert_true(cost_l.clip_text, "长代价单行省略")


func test_mark_sold_overrides_card_and_adds_tag() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var btn := UnitCardShop.shop_offer_button(_offer(1), _tex(), "")
	host.add_child(btn)
	UnitCardShop.mark_sold(btn)
	assert_true(btn.disabled, "已售禁用")
	assert_almost_eq(btn.modulate.a, 0.55, 0.001, "整卡压暗到 0.55")
	var plate := btn.find_child("SpritePlate", true, false) as Panel
	assert_not_null(plate, "SoldTag 覆盖层仍挂在软垫上")
	if plate != null:
		var psb := plate.get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(psb, "软垫换成墨色半透明")
		if psb != null:
			assert_eq(psb.bg_color, Color(UiArt.COL_INK, 0.22), "已售软垫色")
			assert_eq(psb.border_width_left + psb.border_width_top, 0, "已售软垫无描边")
		var tag := plate.get_node_or_null("SoldTag") as Label
		assert_not_null(tag, "SoldTag 在软垫内")
		if tag != null:
			assert_eq(tag.text, I18n.t("shop.sold"), "已售文案走 i18n")
			assert_eq(tag.get_theme_color("font_color"), Color(UiArt.COL_PAPER_HI, 0.78), "已售字色")
			assert_eq(tag.mouse_filter, Control.MOUSE_FILTER_IGNORE, "已售标不挡点击")
	var sprite := btn.find_child("Sprite", true, false) as TextureRect
	if sprite != null:
		assert_almost_eq(sprite.modulate.a, 0.35, 0.001, "立绘压到 0.35")
	## 没有 SpritePlate 的按钮：SoldTag 退到按钮本体
	var bare := Button.new()
	add_child_autofree(bare)
	UnitCardShop.mark_sold(bare)
	var bare_tag := bare.get_node_or_null("SoldTag") as Label
	assert_not_null(bare_tag, "无软垫时 SoldTag 挂按钮上")


func test_bench_slot_button_three_states_and_name_tag() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var tex := _tex()
	var empty := UnitCardShop.bench_slot_button("+", null, false, 78.0, 2)
	host.add_child(empty)
	var empty_nest := empty.get_node_or_null("BenchNest") as BenchNestArt
	assert_not_null(empty_nest, "空位仍有草窝 BenchNest")
	if empty_nest != null:
		assert_eq(empty_nest.state, "empty", "空位 → 深凹空窝")
		assert_eq(empty_nest.seed_val, 7919 + 2 * 131, "各格形状 seed 按 slot_index")
	assert_almost_eq(empty.get_theme_color("font_color").a, 0.0, 0.01, "空位「+」透明")
	assert_null(empty.get_node_or_null("NameTag"), "空位无名字标签")
	assert_eq(empty.custom_minimum_size, Vector2(78.0, 108.0), "格位尺寸 78×108")
	assert_eq(
		empty.get_theme_font_size("font_size"), UiThemeConfig.font_size("body"), "空位用 body 字号"
	)

	var occ := UnitCardShop.bench_slot_button("水獭毛巾★1·柠檬片", tex, false, 76.0, 0)
	host.add_child(occ)
	var occ_nest := occ.get_node_or_null("BenchNest") as BenchNestArt
	if occ_nest != null:
		assert_eq(occ_nest.state, "occupied", "占位 → 浅草垫窝")
	var tag := occ.get_node_or_null("NameTag") as Label
	assert_not_null(tag, "占位出 NameTag")
	if tag != null:
		assert_eq(tag.text, "水獭毛巾★1", "NameTag 只画名字★N，饰品后缀裁掉")
		assert_eq(tag.get_theme_color("font_color"), UiArt.COL_PAPER_HI, "名牌亮奶白字")
		assert_eq(tag.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
		assert_eq(tag.offset_top, -27.0, "名牌贴格位底部")
		assert_eq(tag.offset_bottom, -2.0, "名牌贴格位底部")
		var style := tag.get_theme_stylebox("normal") as StyleBoxFlat
		assert_not_null(style, "名牌有小药丸底")
		if style != null:
			assert_eq(style.border_width_left + style.border_width_top, 0, "名牌无描边")
	assert_almost_eq(occ.get_theme_color("font_color").a, 0.0, 0.01, "出名牌时按钮自绘字隐藏")
	assert_true(occ.clip_text, "长文案省略不撑宽")
	assert_eq(occ.icon, tex, "图标原样挂上")
	assert_eq(occ.get_theme_constant("icon_max_width"), 48, "图标最大宽 48")

	var sel := UnitCardShop.bench_slot_button("水獭毛巾★1", tex, true, 76.0, 0)
	host.add_child(sel)
	var sel_nest := sel.get_node_or_null("BenchNest") as BenchNestArt
	if sel_nest != null:
		assert_eq(sel_nest.state, "selected", "选中 → 焦糖亮窝")

	var plain := UnitCardShop.bench_slot_button("水獭毛巾★1", tex, false, 76.0, 0, false)
	host.add_child(plain)
	assert_null(plain.get_node_or_null("NameTag"), "show_name_tag=false 不出名牌")
	assert_eq(plain.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.86), "退回墨色字")
	assert_eq(plain.get_theme_color("font_disabled_color"), Color(UiArt.COL_INK, 0.52), "禁用字色")
	var sel_empty := UnitCardShop.bench_slot_button("+", null, true, 76.0, 0)
	host.add_child(sel_empty)
	var se_nest := sel_empty.get_node_or_null("BenchNest") as BenchNestArt
	if se_nest != null:
		assert_eq(se_nest.state, "empty", "空格不因 selected 变选中态")


func test_shop_card_tier_and_height_and_color_mapping() -> void:
	assert_eq(UnitCardShop.shop_card_tier(0), 1, "0 金夹到 1 档")
	assert_eq(UnitCardShop.shop_card_tier(-3), 1, "负价夹到 1 档")
	assert_eq(UnitCardShop.shop_card_tier(1), 1, "1 金 → 1 档")
	assert_eq(UnitCardShop.shop_card_tier(2), 2, "2 金 → 2 档")
	assert_eq(UnitCardShop.shop_card_tier(3), 3, "3 金 → 3 档")
	assert_eq(UnitCardShop.shop_card_tier(9), 3, "超 3 金夹到 3 档")
	assert_eq(UnitCardShop.shop_card_height(1), 148.0, "1 档高 148")
	assert_eq(UnitCardShop.shop_card_height(2), 148.0, "2 档高 148")
	assert_eq(UnitCardShop.shop_card_height(3), 148.0, "3 档高 148")
	assert_eq(UnitCardShop.shop_card_height(9), 148.0, "越界按 3 档")
	assert_eq(UnitCardShop.shop_tier_band_color(1), Color("C4A06A"), "1 档色带宽")
	assert_eq(UnitCardShop.shop_tier_band_color(2), Color("7EC8C4"), "2 档色带")
	assert_eq(UnitCardShop.shop_tier_band_color(3), Color("F29AA8"), "3 档色带")
	assert_eq(UnitCardShop.shop_tier_price_color(1), Color("EE8640"), "1 档价色")
	assert_eq(UnitCardShop.shop_tier_price_color(2), Color("3A7A8C"), "2 档价色")
	assert_eq(UnitCardShop.shop_tier_price_color(3), Color("9C3446"), "3 档价色")
	assert_eq(UnitCardShop.SHOP_CARD_WIDTH, 116.0, "货架卡宽 116")
	assert_eq(UnitCardShop.SHOP_SPRITE_SIZE, Vector2(48.0, 48.0), "货架立绘 48")


func test_unit_card_keeps_thin_delegates_and_constant_aliases() -> void:
	for price in [1, 2, 3]:
		assert_eq(UnitCard.shop_card_tier(price), UnitCardShop.shop_card_tier(price), "tier 委托")
		assert_eq(
			UnitCard.shop_card_height(price), UnitCardShop.shop_card_height(price), "height 委托"
		)
		assert_eq(
			UnitCard.shop_tier_band_color(price),
			UnitCardShop.shop_tier_band_color(price),
			"band 色委托"
		)
		assert_eq(
			UnitCard.shop_tier_price_color(price),
			UnitCardShop.shop_tier_price_color(price),
			"price 色委托"
		)
	var host := Control.new()
	add_child_autofree(host)
	var btn := UnitCard.shop_offer_button(_offer(1), _tex(), "")
	host.add_child(btn)
	var shop_btn := UnitCardShop.shop_offer_button(_offer(1), _tex(), "")
	host.add_child(shop_btn)
	var btn_price := btn.find_child("Price", true, false) as Label
	var shop_price := shop_btn.find_child("Price", true, false) as Label
	assert_not_null(btn_price, "委托按钮有 Price")
	assert_not_null(shop_price, "直调按钮有 Price")
	if btn_price != null and shop_price != null:
		assert_eq(btn_price.text, shop_price.text, "shop_offer_button 委托同源")
	UnitCard.mark_sold(btn)
	UnitCardShop.mark_sold(shop_btn)
	assert_eq(btn.disabled, shop_btn.disabled, "mark_sold 委托同源")
	assert_not_null(btn.get_node_or_null("CardBox/SpritePlate/SoldTag"), "委托后 SoldTag 落点一致")
	var bench := UnitCard.bench_slot_button("水獭毛巾★1", _tex(), false, 76.0, 0)
	host.add_child(bench)
	var tag := bench.get_node_or_null("NameTag") as Label
	assert_not_null(tag, "bench_slot_button 委托后名牌仍在")
	var plain := Button.new()
	add_child_autofree(plain)
	UnitCard._attach_bench_name_tag(plain, "水獭毛巾★1")
	assert_not_null(plain.get_node_or_null("NameTag"), "_attach_bench_name_tag 薄委托仍可达")
	var shop_style := UnitCard._shop_style(0.4)
	assert_not_null(shop_style, "_shop_style 薄委托")
	assert_eq(
		shop_style.get_class(),
		UnitCardShop._shop_style(0.4).get_class(),
		"_shop_style 委托与 helper 同类样式"
	)
	assert_not_null(UnitCard._bench_style(true, 0.9), "_bench_style 薄委托")
	assert_eq(UnitCard.SHOP_CARD_WIDTH, UnitCardShop.SHOP_CARD_WIDTH, "SHOP_CARD_WIDTH 别名")
	assert_eq(UnitCard.SHOP_CARD_HEIGHTS, UnitCardShop.SHOP_CARD_HEIGHTS, "SHOP_CARD_HEIGHTS 别名")
	assert_eq(UnitCard.SHOP_SPRITE_SIZE, UnitCardShop.SHOP_SPRITE_SIZE, "SHOP_SPRITE_SIZE 别名")
	assert_eq(UnitCard.SHOP_TIER_BAND, UnitCardShop.SHOP_TIER_BAND, "SHOP_TIER_BAND 别名")
	assert_eq(UnitCard.SHOP_TIER_PRICE, UnitCardShop.SHOP_TIER_PRICE, "SHOP_TIER_PRICE 别名")


func test_unit_card_shop_source_contract() -> void:
	var card_text := FileAccess.get_file_as_string("res://view/unit_card.gd")
	var lines := card_text.split("\n").size() - 1
	assert_lte(lines, 330, "view/unit_card.gd ≤330 行（实得 %d）" % lines)
	var card: Script = CARD_SCRIPT
	var shop: Script = SHOP_SCRIPT
	var card_names: Array = []
	for m in card.get_script_method_list():
		card_names.append(str(m.get("name", "")))
	var shop_names: Array = []
	for m in shop.get_script_method_list():
		shop_names.append(str(m.get("name", "")))
	for pub in [
		"shop_card_tier",
		"shop_card_height",
		"shop_tier_band_color",
		"shop_tier_price_color",
		"shop_offer_button",
		"mark_sold",
		"bench_slot_button",
		"_attach_bench_name_tag",
		"_shop_style",
		"_bench_style",
	]:
		assert_true(card_names.has(pub), "UnitCard.%s 薄委托仍在" % pub)
		assert_true(shop_names.has(pub), "UnitCardShop.%s 为迁出实现" % pub)
	var shop_text := FileAccess.get_file_as_string("res://view/unit_card_shop.gd")
	assert_true(shop_text.find("UnitCard.") < 0, "helper 不反向引用 UnitCard")
	assert_true(shop_text.find("class_name UnitCardShop") >= 0, "class_name 仍是 UnitCardShop")
