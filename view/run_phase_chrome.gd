class_name RunPhaseChrome
extends RefCounted

## run_demo 四屏铬层可见性与布阵手势契约。


static func shows_action_log(phase: int) -> bool:
	return phase == RunLoop.Phase.BATTLE


static func field_click_without_bench_action() -> String:
	## 未选备战时点场上棋：进入「先点再点」选中，不是卖掉/立刻撤回。
	return "select"


static func empty_field_fight_hint() -> String:
	return "至少上一只才能开战"
