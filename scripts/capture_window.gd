extends RefCounted

## 抽帧/录帧脚本的统一窗口配置（队列 `capture-1080p-borderless`）。
##
## 1080p 屏上 macOS 会把普通窗口夹到屏高（720×1560 → 441×956），真渲染抽帧就取不到 720×1560。
## 整个截屏期间保持无边框窗口，系统才不会再按屏幕可用高度裁窗口。
## 用法：
##   const CaptureWindow := preload("res://scripts/capture_window.gd")
##   CaptureWindow.configure(root, Vector2i(720, 1560))
## 只改窗口标志与尺寸；`content_scale_mode = DISABLED` / 时间冻结仍由各脚本按需自己设。

static func configure(window: Window, size: Vector2i) -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	window.size = size
