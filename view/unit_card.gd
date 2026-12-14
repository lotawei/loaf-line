class_name UnitCard
extends RefCounted

## 棋子卡的唯一构造点：半透明圆角底 + 大精灵 + 11px 暗名字 + 细血条 + 药丸状态。
## 整卡无描边：层级只靠底色明度 / 透明度 / 投影。精灵必须完全不透明。
## 节点路径（VBoxContainer/Sprite|Name|Hp|Bar|Status|Decal|Bubble|Float）是既有契约，别改名。

const CARD_WIDTH := 152.0
const SPRITE_SIZE := 112.0
const NAME_HEIGHT := 26.0


static func section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	return label


static func build(
	parent: Control,
	clickable: bool,
	slot: int,
	on_press: Callable,
	fill_alpha := 0.16,
	on_long_press: Callable = Callable()
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	panel.clip_contents = true
	## 静止填充由调用方给（敌方格位更实、我方更淡），状态切换时按同一档位加减。
	panel.set_meta("fill_alpha", fill_alpha)
	panel.add_theme_stylebox_override("panel", UiArt.wood_pad_style(fill_alpha, 8))
	var col := VBoxContainer.new()
	col.name = "VBoxContainer"
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	panel.add_child(col)
	var sprite := TextureRect.new()
	sprite.name = "Sprite"
	sprite.custom_minimum_size = Vector2(SPRITE_SIZE, SPRITE_SIZE)
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	## 落地柔影画在精灵后面：只加子节点，不动 VBoxContainer/Sprite 的既有路径
	var shadow := TextureRect.new()
	shadow.name = "Pedestal"
	shadow.texture = UiArt.soft_shadow()
	shadow.show_behind_parent = true
	shadow.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	shadow.offset_left = 14
	shadow.offset_right = -14
	shadow.offset_top = -16
	shadow.offset_bottom = -2
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.add_child(shadow)
	## 命中星花：受击瞬间由 BattleFx 打开，平时隐藏
	var spark := TextureRect.new()
	spark.name = "Spark"
	spark.texture = UiArt.hit_spark()
	spark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spark.offset_left = -14
	spark.offset_top = -14
	spark.offset_right = 14
	spark.offset_bottom = 14
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spark.visible = false
	sprite.add_child(spark)
	## 空格位的站位记号（极淡「+」+ 前/后）：只加子节点，不动既有节点路径
	EmptySlotMark.attach(sprite)
	panel.set_meta("board_slot", slot)
	col.add_child(sprite)
	for child_name in ["Name", "Hp", "Bar", "Status"]:
		match child_name:
			"Bar":
				var bar := ProgressBar.new()
				bar.name = child_name
				bar.min_value = 0
				bar.max_value = 1
				bar.value = 1
				bar.show_percentage = false
				bar.custom_minimum_size = Vector2(0, 4)
				bar.add_theme_stylebox_override("background", UiArt.bar_bg_style())
				bar.add_theme_stylebox_override("fill", UiArt.bar_fill_style())
				bar.visible = false
				col.add_child(bar)
			"Name":
				var name_l := Label.new()
				name_l.name = child_name
				name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
				name_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.88))
				name_l.add_theme_stylebox_override("normal", UiArt.nameplate_style())
				col.add_child(name_l)
			"Hp":
				var hp_l := Label.new()
				hp_l.name = child_name
				hp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				hp_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
				hp_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
				hp_l.visible = false
				col.add_child(hp_l)
			"Status":
				var pill := Label.new()
				pill.name = child_name
				pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				pill.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
				pill.add_theme_color_override("font_color", Color(UiArt.COL_CARD, 0.95))
				pill.add_theme_stylebox_override(
					"normal", UiArt.chip_style(Color(UiArt.COL_TEAL, 0.88))
				)
				pill.visible = false
				col.add_child(pill)
	## 气泡 / 贴花 / 跳字压在立绘上的浮层
	var badge := Label.new()
	badge.name = "Bubble"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	badge.add_theme_color_override("font_color", UiArt.COL_INK)
	badge.add_theme_stylebox_override("normal", UiArt.chip_style(UiArt.COL_CREAM))
	badge.set_anchors_preset(Control.PRESET_TOP_WIDE)
	badge.offset_top = -8
	badge.offset_bottom = 12
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	sprite.add_child(badge)

	var decal := TextureRect.new()
	decal.name = "Decal"
	decal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	decal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	decal.custom_minimum_size = Vector2(28, 28)
	decal.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	decal.offset_top = -28
	decal.offset_bottom = 0
	decal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decal.visible = false
	sprite.add_child(decal)

	var flo := Label.new()
	flo.name = "Float"
	flo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	## 参数化字号：固定 24px 会让两位数的伤害占掉半张卡，体量由 FloatNumberStyle 决定
	flo.add_theme_font_size_override("font_size", int(FloatNumberStyle.config()["font_size_max"]))
	flo.add_theme_color_override("font_color", UiArt.COL_PINK)
	flo.add_theme_color_override("font_outline_color", UiArt.COL_SHADOW)
	flo.add_theme_constant_override("outline_size", 4)
	flo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flo.visible = false
	sprite.add_child(flo)

	if clickable:
		var btn := Button.new()
		btn.flat = true
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if on_long_press.is_valid():
			PieceGestures.wire(btn, on_press.bind(slot), on_long_press.bind(slot))
		else:
			btn.pressed.connect(on_press.bind(slot))
		panel.add_child(btn)
	parent.add_child(panel)
	return panel


## 占用 / 空位 / 选中：无描边；状态靠底毡换挡（暗毡 / 亮毡 / 肚皮底）+ 厚度边换色。
## 不做缩放（像素风保持 1:1 整像素，选中靠色块与投影说话）。
static func set_state(
	panel: PanelContainer, occupied: bool, selected := false, placeable := false
) -> void:
	var style: StyleBox
	if selected:
		style = UiArt.wood_pad_state_style("selected")
	elif occupied:
		style = UiArt.wood_pad_state_style("occupied")
	else:
		style = UiArt.wood_pad_state_style("empty")
	panel.add_theme_stylebox_override("panel", style)
	panel.pivot_offset = Vector2.ZERO
	panel.scale = Vector2.ONE
	## 空格记号只在「选中 / 手上正拿着一只棋」时提亮
	EmptySlotMark.sync(panel, occupied, selected or placeable)


static func _slot_style(_alpha: float, elevated: bool) -> StyleBox:
	return UiArt.wood_pad_state_style("occupied" if elevated else "empty")


static func shop_offer_button(offer: Dictionary, tex: Texture2D, preferred: String) -> Button:
	var unit_id := str(offer.get("unit_id", ""))
	var item_id := str(offer.get("item_id", ""))
	if tex == null and unit_id == "" and item_id != "":
		## 纯饰品 / 零食没有棋子立绘，按 item id 取占位图标，避免货架空白
		tex = ItemArt.texture_for(item_id)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(116, 256)
	btn.add_theme_stylebox_override("normal", UiArt.pixel_style("card_shop_normal", 6, 6, 6, 6))
	btn.add_theme_stylebox_override("hover", UiArt.pixel_style("card_shop_hover", 6, 6, 6, 6))
	btn.add_theme_stylebox_override("pressed", UiArt.pixel_style("card_shop_pressed", 6, 8, 6, 4))
	btn.add_theme_stylebox_override("disabled", UiArt.pixel_style("card_shop_disabled", 6, 6, 6, 6))
	btn.add_theme_stylebox_override("focus", UiArt.soft_panel_style(Color(0, 0, 0, 0), 18, 0))
	btn.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.9))
	btn.add_theme_color_override("font_disabled_color", Color(UiArt.COL_INK, 0.35))
	var box := VBoxContainer.new()
	box.name = "CardBox"
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_right = -8
	box.offset_top = 10
	box.offset_bottom = -8
	box.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(box)
	var sprite := TextureRect.new()
	sprite.name = "Sprite"
	sprite.custom_minimum_size = Vector2(64, 64)
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = tex
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sprite)
	var name_l := Label.new()
	name_l.name = "Name"
	name_l.text = str(offer.get("name", "?"))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	name_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.92))
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_l)
	var cost_text := SkillInfoCopy.cost_line(str(offer.get("cost", "")))
	if cost_text != "":
		var cost_l := Label.new()
		cost_l.name = "CostLine"
		cost_l.text = cost_text
		cost_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cost_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
		cost_l.add_theme_color_override("font_color", UiArt.COL_PINK)
		cost_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cost_l)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(foot)
	var price_l := Label.new()
	price_l.name = "Price"
	price_l.text = "%d 金" % int(offer.get("price", 1))
	price_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	price_l.add_theme_color_override("font_color", UiArt.COL_ACCENT)
	price_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(price_l)
	if preferred != "":
		var pref_l := Label.new()
		pref_l.name = "Pref"
		pref_l.text = preferred
		pref_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
		pref_l.add_theme_color_override("font_color", UiArt.COL_TEAL)
		pref_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		foot.add_child(pref_l)
	return btn


static func mark_sold(btn: Button) -> void:
	btn.disabled = true
	var tag := Label.new()
	tag.name = "SoldTag"
	tag.text = "已售"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	tag.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.55))
	tag.add_theme_stylebox_override("normal", UiArt.chip_style(Color(UiArt.COL_SURFACE, 0.92)))
	tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(tag)


static func bench_slot_button(
	text: String, tex: Texture2D, selected: bool, width := 78.0
) -> Button:
	var btn := Button.new()
	## 空格位一律中性暖白（0.12），不参与 accent：之前「选中场上棋子」会让整排空槽
	## 一起亮橙，抢走真正选中项的注意力。
	var empty := tex == null
	var pick := selected and not empty
	btn.add_theme_stylebox_override("normal", _bench_style(pick, 0.12 if empty else 0.34))
	btn.add_theme_stylebox_override("hover", _bench_style(pick, 0.16 if empty else 0.44))
	btn.add_theme_stylebox_override("pressed", _bench_style(pick, 0.30, true))
	btn.add_theme_stylebox_override("disabled", _bench_style(false, 0.12 if empty else 0.34))
	btn.add_theme_stylebox_override("focus", UiArt.soft_panel_style(Color(0, 0, 0, 0), 16, 0))
	## 空格位不写「空」字，只留一个很淡的「+」：占位感靠明度分层，不靠文字
	btn.add_theme_font_size_override(
		"font_size",
		UiThemeConfig.font_size("body") if empty else UiThemeConfig.font_size("caption")
	)
	btn.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.34 if empty else 0.86))
	btn.add_theme_color_override(
		"font_disabled_color", Color(UiArt.COL_INK, 0.28 if empty else 0.52)
	)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	if tex != null:
		btn.icon = tex
		btn.add_theme_constant_override("icon_max_width", 48)
	btn.text = text
	## 宽度由调用方按格数算（720 宽下 8 格约 78，6 格可给 100）
	btn.custom_minimum_size = Vector2(width, 108)
	return btn


static func _shop_style(alpha: float) -> StyleBox:
	## 兼容旧签名：亮纸卡 / 已售抖动卡二选一。
	if alpha <= 0.5:
		return UiArt.pixel_style("card_shop_disabled", 6, 6, 6, 6)
	return UiArt.pixel_style("card_shop_normal", 6, 6, 6, 6)


static func _bench_style(selected: bool, alpha: float, pressed := false) -> StyleBox:
	if selected:
		return UiArt.pixel_style("card_selected", 2, 3, 2, 3)
	if alpha <= 0.2:
		return UiArt.pixel_style("wood_pad_empty", 2, 3, 2, 3)
	if pressed:
		return UiArt.pixel_style("card_shop_pressed", 2, 5, 2, 1)
	return UiArt.pixel_style("card_shop_normal", 2, 3, 2, 3)
