class_name UnitCardShop
extends RefCounted

## 货架 / 备战席卡块（从 view/unit_card.gd 迁出，原样搬迁、行为逐字不变）：
## 商店五格货架卡（透明热区 + 精灵软垫 + 名字/代价/价格/羁绊小标）、已售覆盖、备战席格位卡（草窝底 + 名牌）。
## 节点路径（CardBox/SpritePlate/Sprite/TierBand/Name/CostLine/Price/Pref/SoldTag/BenchNest/NameTag）是既有契约，别改名。
## UnitCard 保留同名薄委托与常量别名；本文件不反向引用 UnitCard（避免 class_name 双向引用）。

const SHOP_CARD_WIDTH := 116.0
## 货架五张卡统一高度（价格档只换底色/色带/价格颜色，不再换尺寸——饰品卡与棋子卡一样大）。
## 148：再压一截货架卡，整块商店区更矮，棋盘可见区更大；立绘 48 + 名字/价格仍可读。
const SHOP_CARD_HEIGHTS := [148.0, 148.0, 148.0]
const SHOP_SPRITE_SIZE := Vector2(48.0, 48.0)
const SHOP_TIER_BAND := ["C4A06A", "7EC8C4", "F29AA8"]
const SHOP_TIER_PRICE := ["EE8640", "3A7A8C", "9C3446"]


static func shop_card_tier(price: int) -> int:
	return clampi(price, 1, 3)


static func shop_card_height(price: int) -> float:
	return float(SHOP_CARD_HEIGHTS[shop_card_tier(price) - 1])


static func shop_tier_band_color(price: int) -> Color:
	return Color(str(SHOP_TIER_BAND[shop_card_tier(price) - 1]))


static func shop_tier_price_color(price: int) -> Color:
	return Color(str(SHOP_TIER_PRICE[shop_card_tier(price) - 1]))


static func shop_offer_button(offer: Dictionary, tex: Texture2D, preferred: String) -> Button:
	var unit_id := str(offer.get("unit_id", ""))
	var item_id := str(offer.get("item_id", ""))
	if tex == null and unit_id == "" and item_id != "":
		## 纯饰品 / 零食没有棋子立绘，按 item id 取占位图标，避免货架空白
		tex = ItemArt.texture_for(item_id)
	var price := int(offer.get("price", 1))
	var tier := shop_card_tier(price)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(SHOP_CARD_WIDTH, shop_card_height(price))
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## 货架不再铺厚纸卡：透明热区 + 精灵横排；价格档只留软垫色与字色。
	var normal_key := "card_shop_normal" if tier == 1 else "card_shop_t%d_normal" % tier
	for style_state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(
			style_state, UiArt.soft_panel_style(Color(0, 0, 0, 0), 16, 0)
		)
	btn.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.92))
	btn.add_theme_color_override("font_disabled_color", Color(UiArt.COL_PAPER_HI, 0.42))
	btn.set_meta("card_texture", normal_key)
	btn.set_meta("price_tier", tier)
	var box := VBoxContainer.new()
	box.name = "CardBox"
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 4
	box.offset_right = -4
	box.offset_top = 8
	box.offset_bottom = -6
	box.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(box)
	## 精灵脚下一点半透明软垫：透出栅栏底，不再整卡填色；尺寸跟压矮货架走。
	var plate := Panel.new()
	plate.name = "SpritePlate"
	plate.custom_minimum_size = SHOP_SPRITE_SIZE + Vector2(12, 12)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate_fill := shop_tier_band_color(price)
	plate_fill.a = 0.28
	plate.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(plate_fill, UiThemeConfig.radius("lg"), 0)
	)
	box.add_child(plate)
	var sprite := TextureRect.new()
	sprite.name = "Sprite"
	sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sprite.offset_left = 6
	sprite.offset_right = -6
	sprite.offset_top = 6
	sprite.offset_bottom = -6
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = UnitArtFlat.filter_for(tex)
	sprite.texture = tex
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(sprite)
	## 兼容旧测试：价格档色带改成软垫元数据（不再画顶栏实色条）
	var band := ColorRect.new()
	band.name = "TierBand"
	band.color = Color(shop_tier_band_color(price), 0.0)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.custom_minimum_size = Vector2(0, 0)
	band.set_meta("price_tier", tier)
	band.set_meta("card_texture", normal_key)
	btn.add_child(band)
	var name_l := Label.new()
	name_l.name = "Name"
	var display_name := str(offer.get("name", "?"))
	if unit_id != "":
		display_name = I18n.content_text("units", unit_id, "name", display_name)
	elif item_id != "":
		display_name = I18n.content_text("items", item_id, "name", display_name)
	name_l.text = display_name
	## 货架卡宽 116（内宽 108）：长英文名（如 Old Cardboard Box）单行省略，不撑破卡面；
	## 中文名 2~5 字远短于内宽，画面逐像素不变；完整名在技能说明面板 / tooltip。
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.tooltip_text = display_name
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	name_l.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.94))
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_l)
	var cost_text := SkillInfoCopy.cost_line(str(offer.get("cost", "")))
	if cost_text != "":
		var cost_l := Label.new()
		cost_l.name = "CostLine"
		cost_l.text = cost_text
		## 货架卡 148 高只够再放一行代价：长代价单行省略（全文进 tooltip），不撑破卡面/盖价格。
		cost_l.autowrap_mode = TextServer.AUTOWRAP_OFF
		cost_l.clip_text = true
		cost_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cost_l.tooltip_text = cost_text
		cost_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
		cost_l.add_theme_color_override("font_color", UiArt.COL_PINK)
		cost_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cost_l)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(foot)
	var price_l := Label.new()
	price_l.name = "Price"
	price_l.text = I18n.t("shop.price", {"price": int(offer.get("price", 1))})
	price_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	price_l.add_theme_color_override("font_color", shop_tier_price_color(price))
	price_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(price_l)
	if preferred != "":
		var pref_l := Label.new()
		pref_l.name = "Pref"
		pref_l.text = preferred
		pref_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
		pref_l.add_theme_color_override("font_color", Color(UiArt.COL_TEAL).lightened(0.25))
		pref_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		foot.add_child(pref_l)
	## 卡角羁绊小标（旧习性 + 哲学习性）：读 data/ui/habit_badges.json；鼠标穿透不影响买卡/长按。
	var habits: Array = offer.get("habits", [])
	if not habits.is_empty():
		var badges := HabitBadge.make_row(habits, 16.0)
		btn.add_child(badges)
		HabitBadge.pin_top_right(badges, HabitBadge.row_width(habits.size(), 16.0), 16.0, 4.0, 6.0)
	return btn


static func mark_sold(btn: Button) -> void:
	btn.disabled = true
	btn.modulate = Color(1.0, 1.0, 1.0, 0.55)
	var plate := btn.find_child("SpritePlate", true, false) as Panel
	if plate != null:
		plate.add_theme_stylebox_override(
			"panel",
			UiArt.soft_panel_style(Color(UiArt.COL_INK, 0.22), UiThemeConfig.radius("lg"), 0)
		)
	var sprite := btn.find_child("Sprite", true, false) as TextureRect
	if sprite != null:
		sprite.modulate = Color(1.0, 1.0, 1.0, 0.35)
	var tag := Label.new()
	tag.name = "SoldTag"
	tag.text = I18n.t("shop.sold")
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	tag.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.78))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if plate != null:
		tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		plate.add_child(tag)
	else:
		tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.add_child(tag)


static func bench_slot_button(
	text: String,
	tex: Texture2D,
	selected: bool,
	width := 78.0,
	slot_index := 0,
	show_name_tag := true
) -> Button:
	var btn := Button.new()
	var empty := tex == null
	var pick := selected and not empty
	## 备战席格位不再用矩形卡片底：改成代码绘制的草窝/木筐（BenchNestArt），
	## 空格是深凹空窝、占位是浅草垫窝、选中是焦糖亮窝；全部无描边。
	for style_state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(
			style_state, UiArt.soft_panel_style(Color(0, 0, 0, 0), 16, 0)
		)
	var nest := BenchNestArt.new()
	nest.name = "BenchNest"
	nest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nest.show_behind_parent = true
	nest.seed_val = 7919 + slot_index * 131
	nest.set_state("selected" if pick else ("occupied" if not empty else "empty"))
	btn.add_child(nest)
	btn.mouse_entered.connect(nest.set_hover.bind(true))
	btn.mouse_exited.connect(nest.set_hover.bind(false))
	btn.button_down.connect(nest.set_pressed.bind(true))
	btn.button_up.connect(nest.set_pressed.bind(false))
	## 空格位文字「+」保留（旧判定用），但透明不显示，占位完全由空窝承担
	btn.add_theme_font_size_override(
		"font_size",
		UiThemeConfig.font_size("body") if empty else UiThemeConfig.font_size("caption")
	)
	if empty:
		for color_key in [
			"font_color",
			"font_hover_color",
			"font_pressed_color",
			"font_focus_color",
			"font_disabled_color",
		]:
			btn.add_theme_color_override(color_key, Color(UiArt.COL_INK, 0.0))
	elif show_name_tag:
		_attach_bench_name_tag(btn, text)
	else:
		btn.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
		btn.add_theme_color_override("font_disabled_color", Color(UiArt.COL_INK, 0.52))
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	if tex != null:
		btn.icon = tex
		btn.texture_filter = UnitArtFlat.filter_for(tex)
		btn.add_theme_constant_override("icon_max_width", 48)
	btn.text = text
	## 宽度由调用方按格数算（720 宽下 8 格约 78，6 格可给 100）
	btn.custom_minimum_size = Vector2(width, 108)
	return btn


static func _attach_bench_name_tag(btn: Button, text: String) -> void:
	## 备战席棋子名：统一亮奶白字（COL_PAPER_HI），不自绘深墨字；底下垫半透明深色小药丸。
	## 名字★N 单行居中，超长用省略号，不把格位撑宽。
	for color_key in [
		"font_color",
		"font_hover_color",
		"font_pressed_color",
		"font_focus_color",
		"font_disabled_color",
	]:
		btn.add_theme_color_override(color_key, Color(0, 0, 0, 0))
	btn.clip_text = true
	var tag := Label.new()
	tag.name = "NameTag"
	## 格位只有 76 宽：名字★N 刚好完整显示（4 字 + ★ + 数字 = 73px）；
	## 饰品后缀放不下会挤掉星级，所以标签只画名字★N，完整文案仍在 btn.text 与详情里。
	tag.text = text.get_slice("·", 0)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.clip_text = true
	tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tag.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	tag.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	tag.add_theme_stylebox_override("normal", UiArt.bench_tag_style())
	tag.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tag.offset_left = 0
	tag.offset_right = 0
	tag.offset_top = -27
	tag.offset_bottom = -2
	btn.add_child(tag)


static func _shop_style(alpha: float) -> StyleBox:
	## 兼容旧签名：亮纸卡 / 已售抖动卡二选一。
	if alpha <= 0.5:
		return UiArt.flat_style("card_shop_disabled", 6, 6, 6, 6)
	return UiArt.flat_style("card_shop_normal", 6, 6, 6, 6)


static func _bench_style(selected: bool, alpha: float, pressed := false) -> StyleBox:
	if selected:
		return UiArt.flat_style("card_selected", 2, 3, 2, 3)
	if alpha <= 0.2:
		return UiArt.flat_style("wood_pad_empty", 2, 3, 2, 3)
	if pressed:
		return UiArt.flat_style("card_shop_pressed", 2, 5, 2, 1)
	return UiArt.flat_style("card_shop_normal", 2, 3, 2, 3)
