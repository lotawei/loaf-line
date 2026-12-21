extends BaseScene

## 图鉴页路由（`-- --route=collection` 可开 / GameRouter.to_scene("collection")）：
## 复用 CollectionScreen 组件（棋子 / 饰品 / 羁绊 三标签全数据驱动）；「返回」回上一路由 / 主流程。

var _screen: CollectionScreen
var _screen_root: Control


func _on_route_enter(_args: Dictionary) -> void:
	_screen = CollectionScreen.new()
	_screen_root = _screen.build(self, {"on_back": _on_back})
	_screen_root.visible = true


func _on_back() -> void:
	if GameRouter.history.is_empty():
		GameRouter.to_scene(GameRouter.ROUTE_MAIN)
		return
	GameRouter.back()
