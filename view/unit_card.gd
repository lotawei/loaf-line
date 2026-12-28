class_name UnitCard
extends RefCounted

## 唯一构造点：圆角底 + 精灵 + 暗名字 + 细血条（无描边、精灵不透明）；节点路径 VBoxContainer/Sprite|Name|Hp|Bar|Status|Decal|Bubble|Float 是契约别改名。

## 常量别名真值在 UnitCardBuild / UnitCardArena / UnitCardShop（单向引用避免 class_name 循环），这里留同名别名给外部读。
const CARD_WIDTH := UnitCardBuild.CARD_WIDTH
const SPRITE_SIZE := UnitCardBuild.SPRITE_SIZE
const NAME_HEIGHT := UnitCardBuild.NAME_HEIGHT
const ARENA_META := UnitCardArena.ARENA_META
const ARENA_SPRITE := UnitCardArena.ARENA_SPRITE
const STAR_SIZE := UnitCardArena.STAR_SIZE
const STAR_INSET := UnitCardArena.STAR_INSET
const SHOP_CARD_WIDTH := UnitCardShop.SHOP_CARD_WIDTH
const SHOP_CARD_HEIGHTS := UnitCardShop.SHOP_CARD_HEIGHTS
const SHOP_SPRITE_SIZE := UnitCardShop.SHOP_SPRITE_SIZE
const SHOP_TIER_BAND := UnitCardShop.SHOP_TIER_BAND
const SHOP_TIER_PRICE := UnitCardShop.SHOP_TIER_PRICE


static func is_arena(panel: Control) -> bool:
	return UnitCardArena.is_arena(panel)


static func bind_rig(sprite: TextureRect, unit_id: String) -> UnitRig:
	return UnitCardMisc.bind_rig(sprite, unit_id)


static func empty_panel_style() -> StyleBox:
	return UnitCardArena.empty_panel_style()


static func name_color(panel: Control, alpha := 0.88) -> Color:
	return UnitCardMisc.name_color(panel, alpha)


static func section_label(text: String) -> Label:
	return UnitCardMisc.section_label(text)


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


static func set_state(
	panel: PanelContainer, occupied: bool, selected := false, placeable := false
) -> void:
	return UnitCardState.set_state(panel, occupied, selected, placeable)


static func _slot_style(alpha: float, elevated: bool) -> StyleBox:
	return UnitCardState._slot_style(alpha, elevated)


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
