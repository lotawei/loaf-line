class_name RunDemoLayout
extends RefCounted

## run_demo 外壳区块的固定逻辑像素坐标（720×1560 逻辑画布内）。
## 画布整体等比缩放仅由 LogicalCanvas 负责；这里所有数值都是逻辑像素，不读容器尺寸。

const CANVAS_SIZE := Vector2(720.0, 1560.0)
const HUD_RECT := Rect2(8.0, 8.0, 704.0, 86.0)
## 战斗相位「双方羁绊」简洁条：HUD 底 94 之下、战斗舞台顶 351 之上的空带；不压 HUD / 棋盘 / 技能横幅。
const BATTLE_SYNERGY_RECT := Rect2(12.0, 98.0, 696.0, 40.0)
## 商店贴底区：去掉「货架」标题行、底部提示行与中间页按钮后，货架内容最小高度 460
## （+ 上下内边距 38 = 498），固定 504 留 6px 余量；上沿从 908 提到 1048，让给棋盘。
## 为什么仍用固定矩形而不是让 VBoxContainer 反推：棋盘舞台是 JSON 固定逻辑矩形，
## 不同步锚定的话卡片自撑高只会留空/压到棋盘；固定矩形 + 测试校验内容最小高度 ≤ 区域高度，
## 既保持 deterministic golden，也让内容变高时测试立刻报警。
const SHOP_RECT := Rect2(8.0, 1048.0, 704.0, 504.0)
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
