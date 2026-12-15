class_name RunDemoLayout
extends RefCounted

## run_demo 外壳区块的固定逻辑像素坐标（720×1560 逻辑画布内）。
## 画布整体等比缩放仅由 LogicalCanvas 负责；这里所有数值都是逻辑像素，不读容器尺寸。

const CANVAS_SIZE := Vector2(720.0, 1560.0)
const HUD_RECT := Rect2(8.0, 8.0, 704.0, 86.0)
const HINT_RECT := Rect2(8.0, 106.0, 704.0, 59.0)
const BENCH_RECT := Rect2(8.0, 1339.0, 704.0, 147.0)
const ACTIONS_RECT := Rect2(8.0, 1498.0, 704.0, 54.0)
const SHOP_RECT := Rect2(8.0, 749.0, 704.0, 803.0)
const LOG_RECT := Rect2(8.0, 1414.0, 704.0, 78.0)
const BATTLE_BAR_RECT := Rect2(8.0, 1504.0, 704.0, 48.0)


static func place(control: Control, rect: Rect2) -> void:
	## 固定逻辑像素落位：不依赖父级容器反推尺寸，任何视口/相位都得到同一逻辑矩形。
	if control == null:
		return
	control.position = rect.position
	control.size = rect.size
