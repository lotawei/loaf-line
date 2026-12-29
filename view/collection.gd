extends BaseScene

## 图鉴页路由（`-- --route=collection` 可开 / GameRouter.to_scene("collection")）：
## 复用 CollectionScreen 组件（棋子 / 饰品 / 羁绊 / 手记 四标签全数据驱动）；「返回」回上一路由 / 主流程。
## 手记标签读 meta（解锁派生自通关/失败/每日挑战计数，条目在 data/meta/unlocks.json）。
## 监听 GameEvents locale_changed：切语言后重建图鉴组件并保持当前标签；离开路由退订。
## 路由参数 `tab` 可直达指定分段（我的页手记卡 → journal；未知 / 缺省 units）。

var _screen: CollectionScreen
var _screen_root: Control
var _locale_event_handle: int = 0


func _on_route_enter(args: Dictionary) -> void:
	## 路由参数 `tab`（如我的页手记卡 → `{"tab": "journal"}`）；未知 / 缺省保持 units。
	_build_screen(str(args.get("tab", "")))
	_locale_event_handle = GameEvents.subscribe(
		LocalePrefs.EVENT_LOCALE_CHANGED, _on_locale_changed, "collection"
	)


func _on_route_exit() -> void:
	if _locale_event_handle > 0:
		GameEvents.unsubscribe(_locale_event_handle)
		_locale_event_handle = 0


func _on_locale_changed(_payload: Dictionary) -> void:
	var tab := _screen.current_tab() if _screen != null else ""
	if _screen_root != null and is_instance_valid(_screen_root):
		remove_child(_screen_root)
		_screen_root.queue_free()
	_screen = null
	_screen_root = null
	_build_screen(tab)


func _build_screen(tab: String = "") -> void:
	_screen = CollectionScreen.new()
	_screen_root = _screen.build(self, {"on_back": _on_back, "meta": GameSave.new().load_meta()})
	_screen_root.visible = true
	if tab != "" and tab != _screen.current_tab():
		_screen.select_tab(tab)


func _on_back() -> void:
	if GameRouter.history.is_empty():
		GameRouter.to_scene(GameRouter.ROUTE_MAIN)
		return
	GameRouter.back()
