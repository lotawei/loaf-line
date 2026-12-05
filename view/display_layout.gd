class_name DisplayLayout
extends RefCounted

## 正式对战场设计分辨率：约 19.5:9 高竖屏（与概念稿 390×844 同比例）。
## 16:9 设备靠 stretch/aspect=keep 留边，不把布局压回 16:9。

const DESIGN_WIDTH := 720
const DESIGN_HEIGHT := 1560

## 刘海 / 状态栏安全区（设计坐标像素）。
const SAFE_TOP := 88
## Home Indicator 安全区。
const SAFE_BOTTOM := 64
const SAFE_SIDE := 24

const STRETCH_MODE := "canvas_items"
const STRETCH_ASPECT := "keep"
