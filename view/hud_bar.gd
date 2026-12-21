class_name HudBar
extends HBoxContainer

## 顶部 HUD：两侧木框小牌（左：标题 + 心/胜/利息 · 右：回合 + 金币）+ 最右给环形功能菜单按钮留位。
## 图标化：金币 / 利息走 UiIcons 平滑矢量图标 + 数字，不写「金」「利息」长文字；
## 回合标签半透明低对比，把主次让给金币与生命。字号/间距全部走 data/ui/theme.json token。
## 掉心时生命数字复用战斗受击反馈的同一套配方（VfxRecipe impact_burst + VfxHitFeedback 曲线）逐点衰减。

## 回合标签：低对比退后（不和金币/生命争主次）
const ALPHA_ROUND := 0.5
## 右信息框与主菜单圆钮之间的留白：圆钮独立成区，不和回合/金币面板挤在一起。
const MENU_SLOT_GAP := 28.0
## HUD 信息小牌里的图标边长：原 64px 会把小牌撑到 117 高、顶出 86px HUD 条并让主按钮错位。
const STAT_ICON_SIZE := 26.0
## 状态里的分隔点：更淡一档
const ALPHA_DOT := 0.32
## 生命衰减：每掉 1 点心的节拍（秒）。比战斗受击的 140ms 慢一点，HUD 小字才看清「逐点掉」。
const HEART_STEP_SEC := 0.5
## 受击配方时长整体放慢的倍数：曲线与相对数值照搬，只把 HUD 上的节奏拉长到看得见。
const HEART_TIME_SCALE := 3.0
## 闪白最强的瞬间再叠一点缩放鼓包（同一条 flash 包络），小标签上才看得出「被打了一下」。
const HEART_PUNCH := 0.35
## 配方读不到时的兜底：与 data/vfx/impact_burst.json 的 impact 同值（仍走 VfxHitFeedback 曲线）。
const HEART_IMPACT_FALLBACK := {
	"hitflash_ms": 100,
	"hitflash_alpha": 0.55,
	"jitter_px": 5.0,
	"jitter_deg": 2.4,
	"jitter_ms": 140,
}

var _hearts_box: Control
var _hearts: Label
var _wins: Label
var _interest: Label
var _round: Label
var _gold: Label
## —— 生命衰减动画（只动 HUD 显示，不碰 RunLoop 数字）——
var _hearts_value: int = -1
## 本关开局心数（快照 max_hearts；-1 时回退全局默认）——关卡可覆盖 starting_hearts
var _max_hearts: int = -1
var _decay_target: int = -1
var _decay_total: int = 0
var _decay_step: int = 0
var _decay_age: float = 0.0
var _decay_active: bool = false
var _decay_impact: Dictionary = {}


func _ready() -> void:
	set_process(false)


func build(parent: Control) -> void:
	name = "HudBar"
	add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	parent.add_child(self)
	_left_pill()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(spacer)
	_right_pill()
	_menu_gap()
	_menu_slot()


func _left_pill() -> void:
	var pill := PanelContainer.new()
	pill.name = "HudLeft"
	pill.custom_minimum_size = Vector2(320, 76)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.add_theme_stylebox_override("panel", _frame_style())
	add_child(pill)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	pill.add_child(box)
	var title := Label.new()
	title.text = I18n.t("title.main")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	box.add_child(title)
	var stats := HBoxContainer.new()
	stats.name = "HudStats"
	stats.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	box.add_child(stats)
	## 生命数字装进固定小盒：掉心抖动只动盒内 Label，不被 HBox 重排复写。
	_hearts_box = Control.new()
	_hearts_box.name = "HudHeartsBox"
	_hearts_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hearts_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(_hearts_box)
	_hearts = _stat_label("HudHearts")
	_hearts.add_theme_color_override("font_color", UiArt.COL_PINK)
	_hearts_box.add_child(_hearts)
	stats.add_child(_stat_dot())
	_wins = _stat_label("HudWins")
	_wins.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	stats.add_child(_wins)
	stats.add_child(_stat_dot())
	stats.add_child(_stat_icon("interest", UiArt.COL_ACCENT))
	_interest = _stat_label("HudInterest")
	_interest.add_theme_color_override("font_color", UiArt.COL_ACCENT)
	stats.add_child(_interest)


func _right_pill() -> void:
	var pill := PanelContainer.new()
	pill.name = "HudRight"
	pill.custom_minimum_size = Vector2(158, 0)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill.add_theme_stylebox_override("panel", _frame_style())
	add_child(pill)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	pill.add_child(box)
	## 回合：小号 + 半透明低对比，层级退到金币/生命之后
	_round = Label.new()
	_round.name = "HudRound"
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_round.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
	_round.add_theme_color_override("font_color", Color(UiArt.COL_INK, ALPHA_ROUND))
	box.add_child(_round)
	var row := HBoxContainer.new()
	row.name = "HudGoldRow"
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	box.add_child(row)
	row.add_child(_stat_icon("coin", UiArt.COL_ACCENT))
	_gold = Label.new()
	_gold.name = "HudGold"
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gold.add_theme_font_size_override("font_size", UiThemeConfig.font_size("number"))
	_gold.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(_gold)


func _menu_gap() -> void:
	## 固定留白把右信息框往左推，主按钮与回合/金币面板之间留出清晰间隔。
	var gap := Control.new()
	gap.name = "HudMenuGap"
	gap.custom_minimum_size = Vector2(MENU_SLOT_GAP, 0)
	gap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gap)


func _menu_slot() -> void:
	## 环形功能菜单的圆形主按钮由 TopMenu 放在同层最上面；这里只留同尺寸槽位，
	## HBox 把末位子节点右对齐到 HUD 右缘，按钮坐标固定由 RunDemoLayout.menu_button_rect() 给出。
	var slot := Control.new()
	slot.name = "HudMenuSlot"
	slot.custom_minimum_size = Vector2(
		RunDemoLayout.MENU_BUTTON_SIZE, RunDemoLayout.MENU_BUTTON_SIZE
	)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slot)


func _stat_label(node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	return label


func _stat_dot() -> Label:
	var dot := _stat_label("HudDot")
	dot.text = "·"
	dot.add_theme_color_override("font_color", Color(UiArt.COL_INK, ALPHA_DOT))
	return dot


func _stat_icon(icon_name: String, color: Color) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = "HudIcon_%s" % icon_name
	icon.texture = UiIcons.texture(icon_name, color)
	icon.custom_minimum_size = Vector2(STAT_ICON_SIZE, STAT_ICON_SIZE)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func refresh(snap: Dictionary) -> void:
	var hearts := int(snap["hearts"])
	var wins := int(snap["wins"])
	var interest := int(snap.get("interest", 0))
	_max_hearts = int(snap.get("max_hearts", RunEconomy.starting_hearts()))
	_apply_hearts(hearts)
	_wins.text = I18n.t(
		"hud.wins", {"wins": wins, "wins_to_clear": int(snap.get("wins_to_clear", 0))}
	)
	_interest.text = "+%d" % interest
	_round.text = I18n.t("hud.round", {"round": int(snap["round_index"])})
	_gold.text = str(int(snap["gold"]))


func _apply_hearts(hearts: int) -> void:
	if _hearts_value < 0:
		_set_hearts_value(hearts)
		return
	if _decay_active and hearts == _decay_target:
		return
	if hearts < _hearts_value:
		_start_heart_decay(hearts)
		return
	if _decay_active:
		_finish_heart_decay()
	_set_hearts_value(hearts)


func _set_hearts_value(value: int) -> void:
	_hearts_value = value
	var max_hearts := _max_hearts if _max_hearts > 0 else RunEconomy.starting_hearts()
	_hearts.text = "❤ %d/%d" % [value, max_hearts]
	var min_size := _hearts.get_combined_minimum_size()
	var box_size := Vector2(ceilf(min_size.x) + 4.0, ceilf(min_size.y) + 2.0)
	_hearts_box.custom_minimum_size = box_size
	_hearts.size = box_size
	_hearts.pivot_offset = box_size * 0.5
	_hearts.position = Vector2.ZERO
	_hearts.scale = Vector2.ONE


func _start_heart_decay(target: int) -> void:
	_decay_active = true
	_decay_target = target
	_decay_total = maxi(_hearts_value - target, 1)
	_decay_step = 1
	_decay_age = 0.0
	_decay_impact = _heart_impact()
	## 第一点立刻掉，随即起闪/抖；后续每 HEART_STEP_SEC 再掉一点。
	_set_hearts_value(_hearts_value - 1)
	_pose_heart_decay()
	set_process(true)


func _heart_impact() -> Dictionary:
	## 直接读战斗受击（impact_burst）的 impact 块：与棋子受击同一组 hitflash / jitter 数字。
	var recipe := VfxRecipe.load_recipe(VfxLibrary.DEFAULT_VFX)
	var impact: Variant = recipe.get("impact", {})
	if typeof(impact) == TYPE_DICTIONARY and not (impact as Dictionary).is_empty():
		return impact
	return HEART_IMPACT_FALLBACK.duplicate()


func _process(delta: float) -> void:
	if not _decay_active:
		set_process(false)
		return
	_decay_age += delta
	if _decay_age < HEART_STEP_SEC:
		_pose_heart_decay()
		return
	_decay_age -= HEART_STEP_SEC
	if _decay_step >= _decay_total:
		_finish_heart_decay()
		return
	_decay_step += 1
	_set_hearts_value(_hearts_value - 1)
	_pose_heart_decay()


func _pose_heart_decay() -> void:
	## 复用受击反馈曲线：白闪强度走 VfxHitFeedback.flash_alpha，位移/歪斜走 jitter_offset / jitter_angle；
	## 进度到 1 时两个曲线都精确归零，收尾没有残留位移。
	var flash_total := maxf(
		float(_decay_impact.get("hitflash_ms", 100)) * HEART_TIME_SCALE / 1000.0, 0.001
	)
	var jitter_total := maxf(
		float(_decay_impact.get("jitter_ms", 140)) * HEART_TIME_SCALE / 1000.0, 0.001
	)
	var flash := VfxHitFeedback.flash_alpha(
		_decay_age / flash_total, float(_decay_impact.get("hitflash_alpha", 0.55))
	)
	_hearts.add_theme_color_override(
		"font_color", UiArt.COL_PINK.lerp(Color(1.0, 1.0, 1.0, 1.0), flash)
	)
	var progress := clampf(_decay_age / jitter_total, 0.0, 1.0)
	_hearts.position = VfxHitFeedback.jitter_offset(
		progress, float(_decay_impact.get("jitter_px", 5.0))
	)
	_hearts.rotation = VfxHitFeedback.jitter_angle(
		progress, float(_decay_impact.get("jitter_deg", 2.4))
	)
	_hearts.scale = Vector2.ONE * (1.0 + flash * HEART_PUNCH)


func _finish_heart_decay() -> void:
	_decay_active = false
	set_process(false)
	if _decay_target >= 0 and _hearts_value != _decay_target:
		_set_hearts_value(_decay_target)
	_hearts.position = Vector2.ZERO
	_hearts.rotation = 0.0
	_hearts.scale = Vector2.ONE
	_hearts.add_theme_color_override("font_color", UiArt.COL_PINK)


func finish_heart_decay() -> void:
	## 外部定格（截图 / 测试）：立刻落到掉心后的最终显示，不带抖动与闪白。
	if _decay_active:
		_finish_heart_decay()


func is_heart_decay_active() -> bool:
	return _decay_active


func _frame_style() -> StyleBox:
	return UiArt.wood_frame_style(12, 1.0)
