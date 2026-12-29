class_name ProfileScreen
extends RefCounted

## 玩家数据总览页组件（`profile` 路由页复用；队列 `profile-screen`）：
## Header（我的 56 粗标题 + 副标）+ 三张高光纸卡（战绩 / 每日挑战 / 手记）+ 底部 HomeTabBar（我的 active）。
## 只读传入的 meta（不读写存档、不改 sim 规则）：数值全部来自 hooks.meta 或 UnlockTable / DailyChallenge 派生，
## 空存档显示 0 或「—」，不写示例数字。视觉沿首页重设计（森林底 + 暖纸洗色 + LogicalCanvas 安全区 + 纸卡无描边）。
## 文案全部走 i18n key（profile.*）。
## 卡片 / 数值块构建与静态样式块已拆到 view/profile_screen_parts.gd（ProfileScreenParts），
## 这里保留同名薄委托与常量别名。

const HEADER_POS := ProfileScreenParts.HEADER_POS
const HEADER_SIZE := ProfileScreenParts.HEADER_SIZE
const CARD_POS_X := ProfileScreenParts.CARD_POS_X
const CARD_WIDTH := ProfileScreenParts.CARD_WIDTH
const CARDS_TOP := ProfileScreenParts.CARDS_TOP
const CARD_GAP := ProfileScreenParts.CARD_GAP
const CARD_RADIUS := ProfileScreenParts.CARD_RADIUS
const TILE_RADIUS := ProfileScreenParts.TILE_RADIUS
const TILE_GAP := ProfileScreenParts.TILE_GAP
const TILE_H := ProfileScreenParts.TILE_H
const TITLE_BADGE_GAP := ProfileScreenParts.TITLE_BADGE_GAP
const TITLE_BADGE_H := ProfileScreenParts.TITLE_BADGE_H
const TITLE_BADGE_FONT_SIZE := ProfileScreenParts.TITLE_BADGE_FONT_SIZE
const TITLE_BADGE_PAD := ProfileScreenParts.TITLE_BADGE_PAD
const TITLE_BADGE_MIN_W := ProfileScreenParts.TITLE_BADGE_MIN_W
const BATTLE_CARD_H := ProfileScreenParts.BATTLE_CARD_H
const DAILY_CARD_H := ProfileScreenParts.DAILY_CARD_H
const JOURNAL_CARD_H := ProfileScreenParts.JOURNAL_CARD_H
const TITLES_CARD_H := ProfileScreenParts.TITLES_CARD_H
const STAT_KEYS := ProfileScreenParts.STAT_KEYS
const ROLL_KEYS := ProfileScreenParts.ROLL_KEYS

var _root: Control
var _canvas: LogicalCanvas
var _content: Control
var _hooks: Dictionary = {}
var _meta: Dictionary = {}
var _values: Dictionary = {}
var _card_index: int = 0
var _rollers: Dictionary = {}


func build(parent: Control, hooks: Dictionary = {}) -> Control:
	_hooks = hooks
	var raw_meta: Variant = hooks.get("meta", {})
	_meta = raw_meta if typeof(raw_meta) == TYPE_DICTIONARY else {}

	_root = Control.new()
	_root.name = "ProfileScreen"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	parent.add_child(_root)

	_root.add_child(UiArt.make_background())
	## 首页同款暖纸洗色：让墨字 / 纸卡在森林底上可读。
	var scrim := ColorRect.new()
	scrim.name = "ProfileScrim"
	scrim.color = Color(UiArt.COL_PAPER, 0.68)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(scrim)

	_canvas = LogicalCanvas.new()
	_canvas.name = "ProfileCanvas"
	_root.add_child(_canvas)
	_canvas.set_safe_insets(DisplayLayout.current_insets())
	var vp := _root.get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_insets):
		vp.size_changed.connect(_apply_safe_insets)

	_content = Control.new()
	_content.name = "ProfileContent"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(_content)

	_values = collect_values(_meta)
	_build_header()
	_build_battle_card()
	_build_daily_card()
	_build_journal_card()
	_build_titles_card()
	_build_tab_bar()
	return _root


func apply_safe_insets(insets: Dictionary) -> void:
	if _canvas == null:
		return
	_canvas.set_safe_insets(insets)


func _apply_safe_insets() -> void:
	apply_safe_insets(DisplayLayout.current_insets())


## 显示值（纯函数，便于单测）：全部读 meta 派生，空存档 0 或「—」。
static func collect_values(meta: Dictionary) -> Dictionary:
	var journal_unlocked := UnlockTable.unlocked_count(meta)
	var journal_total := UnlockTable.entries().size()
	var best_round := maxi(_as_int(meta.get("best_round", 0)), 0)
	var streak_days := DailyChallenge.streak_days(
		meta.get("daily_best", {}), DailyChallenge.today_date_key()
	)
	var offers := StallOffers.offers()
	var titles_owned := 0
	for offer in offers:
		if StallOffers.is_owned(meta, str((offer as Dictionary).get("id", ""))):
			titles_owned += 1
	return {
		"runs_cleared": str(maxi(_as_int(meta.get("runs_cleared", 0)), 0)),
		"runs_lost": str(maxi(_as_int(meta.get("runs_lost", 0)), 0)),
		"runs_started": str(maxi(_as_int(meta.get("runs_started", 0)), 0)),
		"best_round": str(best_round) if best_round > 0 else I18n.t("profile.empty_value"),
		"daily_cleared": str(UnlockTable.metric_value(UnlockTable.METRIC_DAILY_CLEARED, meta)),
		"daily_streak": str(streak_days),
		"daily_streak_days": str(streak_days),
		"journal_unlocked": str(journal_unlocked),
		"journal_total": str(journal_total),
		"journal":
		I18n.t("profile.journal_fraction", {"unlocked": journal_unlocked, "total": journal_total}),
		"titles_owned": str(titles_owned),
		"titles_total": str(offers.size()),
	}


static func _as_int(value: Variant) -> int:
	match typeof(value):
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return int(value)
		TYPE_STRING:
			return int(str(value)) if str(value).is_valid_int() else 0
	return 0


static func _flat(
	fill: Color,
	radius: int,
	shadow_color: Color = Color(0, 0, 0, 0),
	shadow_size: int = 0,
	shadow_offset: Vector2 = Vector2.ZERO
) -> StyleBoxFlat:
	return ProfileScreenParts.flat(fill, radius, shadow_color, shadow_size, shadow_offset)


func _paper_card(node_name: String, pos: Vector2, card_size: Vector2) -> Panel:
	return ProfileScreenParts.paper_card(self, node_name, pos, card_size)


func _build_header() -> void:
	ProfileScreenParts.build_header(self)


func _build_title_badge(header: Control, title: Label) -> void:
	ProfileScreenParts.build_title_badge(self, header, title)


func _text_width(text: String, font_size: int) -> float:
	return ProfileScreenParts.text_width(text, font_size)


func _stat_tile(
	parent: Control, key: String, label_key: String, pos: Vector2, tile_size: Vector2
) -> void:
	ProfileScreenParts.stat_tile(self, parent, key, label_key, pos, tile_size)


func _display_value(key: String) -> String:
	return ProfileScreenParts.display_value(self, key)


func _attach_roller(key: String, label: Label, final_text: String) -> void:
	ProfileScreenParts.attach_roller(self, key, label, final_text)


func _build_battle_card() -> void:
	ProfileScreenParts.build_battle_card(self)


func _build_daily_card() -> void:
	ProfileScreenParts.build_daily_card(self)


func _build_journal_card() -> void:
	ProfileScreenParts.build_journal_card(self)


func _build_titles_card() -> void:
	ProfileScreenParts.build_titles_card(self)


func _build_tab_bar() -> void:
	ProfileScreenParts.build_tab_bar(self)


func _on_title_tile_pressed() -> void:
	var hook: Variant = _hooks.get("on_stall", null)
	if hook is Callable:
		(hook as Callable).call()
		return
	GameRouter.switch_tab(GameRouter.ROUTE_STALL)


func _on_battle_pressed() -> void:
	var hook: Variant = _hooks.get("on_stage_select", null)
	if hook is Callable:
		(hook as Callable).call()
		return
	GameRouter.to_scene(GameRouter.ROUTE_STAGE_SELECT)


func _on_journal_pressed() -> void:
	GameRouter.switch_tab(GameRouter.ROUTE_COLLECTION, {"tab": "journal"})


func _on_daily_pressed() -> void:
	var hook: Variant = _hooks.get("on_daily", null)
	if hook is Callable:
		(hook as Callable).call()
		return
	GameRouter.switch_tab(GameRouter.ROUTE_MAIN, {"action": "daily"})


func _on_back_hook() -> void:
	if _hooks.has("on_back"):
		_hooks["on_back"].call()
