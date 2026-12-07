class_name DebugOptions
extends RefCounted

## 调试能力的集中开关。正式包默认全关；编辑器 / 调试导出默认开。
## 覆盖优先级：命令行参数 > 环境变量 > 项目设置 > 默认（OS.is_debug_build()）。
##
## 命令行：godot --path . -- --loaf-battle-log      （强制开）
##         godot --path . -- --loaf-no-battle-log   （强制关）
## 环境变量：LOAF_BATTLE_LOG=0 / 1
## 项目设置：loaf/debug/battle_log（不写这一项就按构建类型判断，
##           所以 release 导出里天然没有战斗日志）

const SETTING_BATTLE_LOG := "loaf/debug/battle_log"


static func battle_log_enabled() -> bool:
	for arg in OS.get_cmdline_args():
		if arg == "--loaf-battle-log":
			return true
		if arg == "--loaf-no-battle-log":
			return false
	var env := OS.get_environment("LOAF_BATTLE_LOG")
	if env != "":
		return env != "0"
	if ProjectSettings.has_setting(SETTING_BATTLE_LOG):
		return bool(ProjectSettings.get_setting(SETTING_BATTLE_LOG))
	return OS.is_debug_build()


static func is_debug_build() -> bool:
	return OS.is_debug_build()
