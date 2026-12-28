class_name UnitCard
extends RefCounted

## 棋子卡的唯一构造点：半透明圆角底 + 大精灵 + 11px 暗名字 + 细血条 + 药丸状态。
## 整卡无描边：层级只靠底色明度 / 透明度 / 投影。精灵必须完全不透明。
## 节点路径（VBoxContainer/Sprite|Name|Hp|Bar|Status|Decal|Bubble|Float）是既有契约，别改名。

## 通用卡构建常量真值在 UnitCardBuild（单向引用避免 class_name 循环），这里保留同名别名给外部读。
const CARD_WIDTH := UnitCardBuild.CARD_WIDTH
const SPRITE_SIZE := UnitCardBuild.SPRITE_SIZE
const NAME_HEIGHT := UnitCardBuild.NAME_HEIGHT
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
	return UnitCardBuild.build(parent, clickable, slot, on_press, fill_alpha, on_long_press)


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
