class_name RunDemoLayout
extends RefCounted

## run_demo 外壳区块的固定逻辑像素坐标（720×1560 逻辑画布内）。
## 画布整体等比缩放仅由 LogicalCanvas 负责；这里所有数值都是逻辑像素，不读容器尺寸。

const CANVAS_SIZE := Vector2(720.0, 1560.0)
const HUD_RECT := Rect2(8.0, 8.0, 704.0, 86.0)
const HINT_RECT := Rect2(8.0, 106.0, 704.0, 59.0)
## 上阵屏下半部统一深色磨砂塢（备战席 + 动作）；内部基准矩形约定居中
const LINEUP_DOCK_RECT := Rect2(8.0, 1328.0, 704.0, 224.0)
const BENCH_RECT := Rect2(20.0, 1338.0, 680.0, 146.0)
const ACTIONS_RECT := Rect2(20.0, 1494.0, 680.0, 54.0)
## 商店贴底区：压矮货架后把上沿下移，把垂直空间还给棋盘（约 55%+ 留给舞台可见区）。
## 高度略高于内容最小高度，避免 Panel 被内容撑破固定矩形。
const SHOP_RECT := Rect2(8.0, 872.0, 704.0, 680.0)
const LOG_RECT := Rect2(8.0, 1414.0, 704.0, 78.0)
const BATTLE_BAR_RECT := Rect2(8.0, 1504.0, 704.0, 48.0)
const BATTLE_DOCK_RECT := Rect2(8.0, 1496.0, 704.0, 62.0)
## 顶部环形功能菜单的圆形主按钮：逻辑正方形（直径），固定落在 HUD 最右端的预留槽里。
const MENU_BUTTON_SIZE := 80.0


static func menu_button_rect() -> Rect2:
	## 与 HudBar 的 HudMenuSlot 同一槽位：HUD 右端、垂直居中（HBox 把末位子节点右对齐到 HUD 右缘）。
	return Rect2(
		HUD_RECT.position.x + HUD_RECT.size.x - MENU_BUTTON_SIZE,
		HUD_RECT.position.y + (HUD_RECT.size.y - MENU_BUTTON_SIZE) * 0.5,
		MENU_BUTTON_SIZE,
		MENU_BUTTON_SIZE
	)


static func place(control: Control, rect: Rect2) -> void:
	## 固定逻辑像素落位：不依赖父级容器反推尺寸，任何视口/相位都得到同一逻辑矩形。
	if control == null:
		return
	control.position = rect.position
	control.size = rect.size
