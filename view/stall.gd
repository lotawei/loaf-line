extends BaseScene

## 摊位页路由（`-- --route=stall` 可开 / GameRouter.to_scene("stall")）：
## 复用 StallScreen 组件（Header 杂货摊 + 余额胶囊读真实 meta.coins + 摊主阿橘 + 货架称号卡 + 唯一主 CTA）；
## 底部 HomeTabBar 的「摊位」active，点首页 tab 回主流程外壳；监听 locale_changed 重建保持页面；离开路由退订。

var _screen: StallScreen
var _screen_root: Control
var _locale_event_handle: int = 0


func _on_route_enter(_args: Dictionary) -> void:
	_build_screen()
	_locale_event_handle = GameEvents.subscribe(
		LocalePrefs.EVENT_LOCALE_CHANGED, _on_locale_changed, "stall"
	)


func _on_route_exit() -> void:
	if _locale_event_handle > 0:
		GameEvents.unsubscribe(_locale_event_handle)
		_locale_event_handle = 0


func _on_locale_changed(_payload: Dictionary) -> void:
	if _screen_root != null and is_instance_valid(_screen_root):
		remove_child(_screen_root)
		_screen_root.queue_free()
	_screen = null
	_screen_root = null
	_build_screen()


func _build_screen() -> void:
	_screen = StallScreen.new()
	_screen_root = _screen.build(self, {"on_back": _on_back, "meta": GameSave.new().load_meta()})
	_screen_root.visible = true


func _on_back() -> void:
	if GameRouter.history.is_empty():
		GameRouter.to_scene(GameRouter.ROUTE_MAIN)
		return
	GameRouter.back()
