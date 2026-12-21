class_name RunPhaseChrome
extends RefCounted

## run_demo 四屏铬层可见性与布阵手势契约。


static func shows_action_log(phase: int) -> bool:
	return phase == RunLoop.Phase.BATTLE


static func field_click_without_bench_action() -> String:
	## 未选备战时点场上棋：进入「先点再点」选中，不是卖掉/立刻撤回。
	return "select"


static func empty_field_fight_hint() -> String:
	return I18n.t("battle.empty_field_hint")


static func lineup_deploy_hint() -> String:
	## 单一手势说明。不用「布阵中」以免和敌方卡叠字，不用中点以免缺字方块。
	return I18n.t("battle.deploy_hint")
