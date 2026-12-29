extends BaseScene

## 选关页路由（`-- --route=stage_select` 可开 / GameRouter.to_scene("stage_select")）：
## 复用 StageSelectScreen 组件（与主流程 标题→带队人→选关 同一个实现，不另画一套）。
## 选中已解锁关卡「出发」→ 写回 StageService 当前关并回主流程；「返回」→ 回上一路由 / 主流程。

var _screen: StageSelectScreen
var _screen_root: Control


func _on_route_enter(args: Dictionary) -> void:
	_screen = StageSelectScreen.new()
	_screen_root = _screen.build(self, {"on_back": _on_back, "on_depart": _on_depart})
	_screen_root.visible = true
	_screen.refresh(GameSave.new().load_meta())
	## 路由参数 `stage_id`（结算卡「下一关」入口带来的）：已解锁则预选并点亮出发，锁定 / 未知忽略。
	var preselect := str(args.get("stage_id", ""))
	if preselect != "":
		_screen.select_stage(preselect)


func _on_back() -> void:
	if GameRouter.history.is_empty():
		GameRouter.to_scene(GameRouter.ROUTE_MAIN)
		return
	GameRouter.back()


func _on_depart(stage_id: String) -> void:
	var meta: Dictionary = GameSave.new().load_meta()
	if not StageService.has_stage(stage_id) or not StageService.is_unlocked(stage_id, meta):
		return
	StageService.select(stage_id)
	## 回主壳并带 depart 动作：外壳直接进带队人页，选完带队人即按该关开局（不再停在标题页断头）。
	GameRouter.to_scene(GameRouter.ROUTE_MAIN, {"action": "depart", "stage_id": stage_id})
