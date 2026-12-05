extends GutTest

## platform 触觉壳：桌面 no-op，调用可记录；禁止依赖 Android API。


func test_play_haptic_records_kind_on_desktop_without_error() -> void:
	var shell := IosShell.new()
	assert_false(shell.is_ios(), "本机 GUT 不在 iOS 上跑")
	shell.play_haptic(&"medium")
	shell.play_haptic(&"rigid")
	assert_eq(shell.haptic_log().size(), 2, "桌面也应记录调用以便单测")
	assert_eq(str(shell.haptic_log()[0]), "medium")
	assert_eq(str(shell.haptic_log()[1]), "rigid")


func test_play_haptic_skips_when_disabled() -> void:
	var shell := IosShell.new()
	shell.haptic_enabled = false
	shell.play_haptic(&"heavy")
	assert_eq(shell.haptic_log().size(), 0, "系统关触觉时全部跳过")


func test_play_haptic_accepts_known_kinds_only_in_allowlist() -> void:
	var shell := IosShell.new()
	for kind in ["light", "soft", "medium", "rigid", "heavy", "success", "warning"]:
		shell.play_haptic(StringName(kind))
	assert_eq(shell.haptic_log().size(), 7)
	shell.clear_haptic_log()
	shell.play_haptic(&"android_vibrator")
	assert_eq(shell.haptic_log().size(), 0, "未知档位与 Android 专用名一律忽略")
