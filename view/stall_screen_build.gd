class_name StallScreenBuild
extends RefCounted

## 摊位页界面构建块：原样从 view/stall_screen.gd 迁出（队列 `stall-screen-build-extract`，行为零变化）。
## 全 static，`host` 为 StallScreen 实例：动态读写 `_root` / `_content` / `_hooks` / `_meta` / `_shelf` /
## `_cards` / `_balance_value` / `_cta_*` / `_toast` / `_bubble_anim` 并调 host 既有方法与 StallScreenParts
## （不写具体类型以避免 class_name 循环引用，同 view/stall_screen_parts.gd / view/profile_screen_parts.gd）。
## stall_screen.gd 保留同名薄委托与常量别名，调用路径不变。

const TITLE_POS := Vector2(28, 44)
const HEADER_SIZE := Vector2(664, 100)
const TITLE_SIZE := Vector2(440, 74)
const SUBTITLE_SIZE := Vector2(440, 30)
const BALANCE_POS := Vector2(492, 44)
const BALANCE_SIZE := Vector2(200, 60)
const KEEPER_POS := Vector2(44, 164)
const KEEPER_SIZE := Vector2(176, 258)
const KEEPER_PLATE_POS := Vector2(22, 430)
const KEEPER_PLATE_SIZE := Vector2(220, 36)
const BUBBLE_POS := Vector2(256, 176)
const BUBBLE_SIZE := Vector2(436, 116)
const BUBBLE_KEYS: Array[String] = ["stall.bubble", "stall.bubble_2", "stall.bubble_3"]
const SHELF_POS := Vector2(28, 500)
const TOAST_POS := Vector2(48, 1300)
const TOAST_SIZE := Vector2(624, 36)
const TOAST_HOLD_S := 1.4
const TOAST_FADE_S := 0.35
const WEAR_HINT_POS := Vector2(48, 1348)
const WEAR_HINT_SIZE := Vector2(624, 32)


static func initial_meta(hooks: Dictionary) -> Dictionary:
	var raw: Variant = hooks.get("meta", null)
	if typeof(raw) == TYPE_DICTIONARY:
		return (raw as Dictionary).duplicate(true)
	return GameSave.new().load_meta()


static func build_header(host) -> void:
	var header := Control.new()
	header.name = "StallHeader"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.position = TITLE_POS
	header.size = HEADER_SIZE
	host._content.add_child(header)

	var title := Label.new()
	title.name = "StallTitle"
	title.text = I18n.t("stall.title")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_font_override("font", HomeTabBar.bold_font())
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title.position = Vector2.ZERO
	title.size = TITLE_SIZE
	header.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "StallSubtitle"
	subtitle.text = I18n.t("stall.subtitle")
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	subtitle.position = Vector2(0, 68)
	subtitle.size = SUBTITLE_SIZE
	header.add_child(subtitle)

	var capsule := Panel.new()
	capsule.name = "StallBalance"
	capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capsule.add_theme_stylebox_override(
		"panel",
		StallScreenParts.flat(
			Color(UiArt.COL_PAPER_HI, 0.96), 30, Color(UiArt.COL_SHADOW, 0.14), 12, Vector2(0, 4)
		)
	)
	capsule.position = BALANCE_POS
	capsule.size = BALANCE_SIZE
	host._content.add_child(capsule)

	var icon := TextureRect.new()
	icon.name = "StallCoinIcon"
	icon.texture = UiIcons.texture("coin", UiArt.COL_ACCENT)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.position = Vector2(18, 15)
	icon.size = Vector2(30, 30)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capsule.add_child(icon)

	host._balance_value = Label.new()
	host._balance_value.name = "StallBalanceValue"
	host._balance_value.text = host.balance_text(host._meta)
	host._balance_value.position = Vector2(58, 8)
	host._balance_value.size = Vector2(126, 44)
	host._balance_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._balance_value.clip_text = true
	host._balance_value.add_theme_font_size_override("font_size", 28)
	host._balance_value.add_theme_font_override("font", HomeTabBar.bold_font())
	host._balance_value.add_theme_color_override("font_color", UiArt.COL_INK)
	host._balance_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capsule.add_child(host._balance_value)


static func build_keeper(host) -> void:
	var boss := BossLady.new()
	boss.name = "StallKeeper"
	boss.custom_minimum_size = KEEPER_SIZE
	boss.position = KEEPER_POS
	boss.size = KEEPER_SIZE
	boss.tapped.connect(host._on_keeper_tapped)
	host._content.add_child(boss)

	var plate := Panel.new()
	plate.name = "StallKeeperPlate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override(
		"panel", StallScreenParts.flat(Color(UiArt.COL_INK, 0.85), 18)
	)
	plate.position = KEEPER_PLATE_POS
	plate.size = KEEPER_PLATE_SIZE
	host._content.add_child(plate)

	var label := Label.new()
	label.name = "StallKeeperLabel"
	label.text = I18n.t("stall.keeper")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.add_child(label)


static func on_keeper_tapped(host) -> void:
	if host._bubble_anim != null and is_instance_valid(host._bubble_anim):
		host._bubble_anim.restart()


static func build_bubble(host) -> void:
	var bubble := Panel.new()
	bubble.name = "StallBubble"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_theme_stylebox_override(
		"panel",
		StallScreenParts.flat(
			Color(UiArt.COL_PAPER_HI, 0.96), 28, Color(UiArt.COL_SHADOW, 0.12), 10, Vector2(0, 4)
		)
	)
	bubble.position = BUBBLE_POS
	bubble.size = BUBBLE_SIZE
	host._content.add_child(bubble)

	var label := Label.new()
	label.name = "StallBubbleLabel"
	label.text = I18n.t("stall.bubble")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = Vector2(20, 14)
	label.size = Vector2(396, 88)
	bubble.add_child(label)
	host._bubble_anim = UiMotionAnimator.attach_pop(bubble)
	HomeBubbleRotator.attach(label, host._bubble_anim, BUBBLE_KEYS)


static func build_shelf(host) -> void:
	host._shelf = Control.new()
	host._shelf.name = "StallShelf"
	host._shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._shelf.position = SHELF_POS
	host._shelf.size = StallScreenParts.SHELF_SIZE
	host._content.add_child(host._shelf)


static func build_cta(host) -> void:
	StallScreenParts.build_cta(host)


static func build_wear_hint(host) -> void:
	## 佩戴说明常驻一行（队列 `stall-title-wear-visible`）：CTA 下、toast 下、底部 tab 之上。
	var hint := Label.new()
	hint.name = "StallWearHint"
	hint.text = I18n.t("stall.wear_hint")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.position = WEAR_HINT_POS
	hint.size = WEAR_HINT_SIZE
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.62))
	host._content.add_child(hint)


static func build_toast(host) -> void:
	host._toast = Label.new()
	host._toast.name = "StallToast"
	host._toast.text = ""
	host._toast.modulate.a = 0.0
	host._toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host._toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._toast.add_theme_font_size_override("font_size", 22)
	host._toast.add_theme_font_override("font", HomeTabBar.bold_font())
	host._toast.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	host._toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._toast.position = TOAST_POS
	host._toast.size = TOAST_SIZE
	host._content.add_child(host._toast)
	host._toast_timer = Timer.new()
	host._toast_timer.name = "StallToastTimer"
	host._toast_timer.one_shot = true
	host._toast_timer.wait_time = TOAST_HOLD_S
	host._toast_timer.timeout.connect(host._on_toast_timeout)
	host._content.add_child(host._toast_timer)


static func build_tab_bar(host) -> void:
	var tab_bar := HomeTabBar.new()
	tab_bar.build(
		host._content,
		{
			"on_home": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_MAIN),
			"on_collection": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_COLLECTION),
			"on_stall": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_STALL),
			"on_profile": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_PROFILE),
		},
		"store"
	)
