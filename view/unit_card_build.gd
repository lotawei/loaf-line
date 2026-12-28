class_name UnitCardBuild
extends RefCounted

## 通用棋子卡构建骨架（从 view/unit_card.gd 迁出，原样搬迁、行为逐字不变）：
## 半透明圆角底 + 大精灵 + 文字行/精灵浮层（交 UnitCardBuildParts）+ 可点击热区。
## 节点路径（VBoxContainer/Sprite|Name|Hp|Bar|Status|Bubble|Decal|Float）是既有契约，别改名。
## UnitCard 保留同名薄委托与常量别名；本文件不反向引用 UnitCard（避免 class_name 双向引用）。

const CARD_WIDTH := 152.0
const SPRITE_SIZE := 112.0
const NAME_HEIGHT := 26.0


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
	UnitCardBuildParts.build_sprite_overlays(sprite)
	panel.set_meta("board_slot", slot)
	col.add_child(sprite)
	UnitCardBuildParts.build_text_rows(col)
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
