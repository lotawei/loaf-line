class_name UnitCard
extends RefCounted

## 棋子卡的唯一构造点：半透明圆角底 + 大精灵 + 11px 暗名字 + 细血条 + 药丸状态。
## 整卡无描边：层级只靠底色明度 / 透明度 / 投影。精灵必须完全不透明。
## 节点路径（VBoxContainer/Sprite|Name|Hp|Bar|Status|Decal|Bubble|Float）是既有契约，别改名。

const CARD_WIDTH := 152.0
const SPRITE_SIZE := 112.0
const NAME_HEIGHT := 26.0
## 竞技场标记 / 尺寸常量真值在 UnitCardArena（单向引用避免 class_name 循环），这里保留同名别名给外部读。
const ARENA_META := UnitCardArena.ARENA_META
const ARENA_SPRITE := UnitCardArena.ARENA_SPRITE
const STAR_SIZE := UnitCardArena.STAR_SIZE
const STAR_INSET := UnitCardArena.STAR_INSET
## 货架 / 备战席常量真值在 UnitCardShop（单向引用避免 class_name 循环），这里保留同名别名给外部读。
const SHOP_CARD_WIDTH := UnitCardShop.SHOP_CARD_WIDTH
const SHOP_CARD_HEIGHTS := UnitCardShop.SHOP_CARD_HEIGHTS
const SHOP_SPRITE_SIZE := UnitCardShop.SHOP_SPRITE_SIZE
const SHOP_TIER_BAND := UnitCardShop.SHOP_TIER_BAND
const SHOP_TIER_PRICE := UnitCardShop.SHOP_TIER_PRICE


static func is_arena(panel: Control) -> bool:
	return UnitCardArena.is_arena(panel)


static func bind_rig(sprite: TextureRect, unit_id: String) -> UnitRig:
	## 给棋盘立绘挂分件签名动作 rig；有 rig 时挂起旧 UnitMotion（同一属性只有一个写入者）。
	if sprite == null or not is_instance_valid(sprite):
		return null
	var rig := UnitRig.attach(sprite, unit_id)
	var motion := UnitMotion.of(sprite)
	if motion != null:
		motion.set_suspended(rig != null)
	return rig


static func empty_panel_style() -> StyleBox:
	return UnitCardArena.empty_panel_style()


static func name_color(panel: Control, alpha := 0.88) -> Color:
	## 名单卡（备战席/商店）用墨色；竞技场棋盘上压在草地上，用描边亮纸色。
	return Color(UiArt.COL_PAPER_HI, alpha) if is_arena(panel) else Color(UiArt.COL_INK, alpha)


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
	sprite.texture_filter = UnitArtFlat.FILTER_FLAT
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
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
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
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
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


static func build_arena(
	parent: Control,
	is_player: bool,
	slot: int,
	on_press: Callable,
	on_long_press: Callable = Callable()
) -> PanelContainer:
	return UnitCardArena.build_arena(parent, is_player, slot, on_press, on_long_press)


static func arena_scale(panel: Control) -> float:
	return UnitCardArena.arena_scale(panel)


static func arena_foot_local(panel: Control) -> Vector2:
	return UnitCardArena.arena_foot_local(panel)


static func arena_sprite_rect(panel: Control, k: float) -> Rect2:
	return UnitCardArena.arena_sprite_rect(panel, k)


static func arena_star_rect(panel: Control, k: float) -> Rect2:
	return UnitCardArena.arena_star_rect(panel, k)


static func apply_arena_scale(panel: PanelContainer) -> void:
	UnitCardArena.apply_arena_scale(panel)


static func set_arena_ring(panel: Control, state: String) -> void:
	UnitCardArena.set_arena_ring(panel, state)


## 占用 / 空位 / 选中：无描边；状态靠底毡换挡（暗毡 / 亮毡 / 肚皮底）+ 厚度边换色。
## 不做缩放（像素风保持 1:1 整像素，选中靠色块与投影说话）。
static func set_state(
	panel: PanelContainer, occupied: bool, selected := false, placeable := false
) -> void:
	if is_arena(panel):
		## 竞技场：格位不换底色/不描边，只切脚下椭圆圈（选中/可放置）
		panel.add_theme_stylebox_override("panel", empty_panel_style())
		panel.pivot_offset = Vector2.ZERO
		panel.scale = Vector2.ONE
		var ring_state := ""
		if selected:
			ring_state = "selected"
		elif placeable:
			ring_state = "placeable"
		set_arena_ring(panel, ring_state)
		EmptySlotMark.sync(panel, occupied, selected or placeable)
		return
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


static func shop_card_tier(price: int) -> int:
	return UnitCardShop.shop_card_tier(price)


static func shop_card_height(price: int) -> float:
	return UnitCardShop.shop_card_height(price)


static func shop_tier_band_color(price: int) -> Color:
	return UnitCardShop.shop_tier_band_color(price)


static func shop_tier_price_color(price: int) -> Color:
	return UnitCardShop.shop_tier_price_color(price)


static func shop_offer_button(offer: Dictionary, tex: Texture2D, preferred: String) -> Button:
	return UnitCardShop.shop_offer_button(offer, tex, preferred)


static func mark_sold(btn: Button) -> void:
	UnitCardShop.mark_sold(btn)


static func bench_slot_button(
	text: String,
	tex: Texture2D,
	selected: bool,
	width := 78.0,
	slot_index := 0,
	show_name_tag := true
) -> Button:
	return UnitCardShop.bench_slot_button(text, tex, selected, width, slot_index, show_name_tag)


static func _attach_bench_name_tag(btn: Button, text: String) -> void:
	UnitCardShop._attach_bench_name_tag(btn, text)


static func _shop_style(alpha: float) -> StyleBox:
	return UnitCardShop._shop_style(alpha)


static func _bench_style(selected: bool, alpha: float, pressed := false) -> StyleBox:
	return UnitCardShop._bench_style(selected, alpha, pressed)
