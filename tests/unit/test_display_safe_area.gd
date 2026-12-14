extends GutTest

## 安全区按 DisplayServer 真实几何换算到 720×1560 设计坐标：
## 竖屏刘海 / 非刘海 / 横屏 / 空安全区（不报错），以及左右加和的比例一致性。
## iPhone 15：1179×2556 物理像素，顶 59pt=177px、底 34pt=102px，
## 所以安全区高 = 2556-177-102 = 2277（顶 108.1、底 62.3 设计像素）。

const DESIGN_WIDTH := 720.0


func _assert_insets(insets: Dictionary, want: Dictionary, label: String) -> void:
	for key in ["top", "bottom", "left", "right"]:
		assert_almost_eq(
			float(insets.get(key, -999.0)), float(want[key]), 2.0, "%s：%s" % [label, key]
		)


func test_iphone15_portrait_matches_notch_and_home_indicator() -> void:
	var insets := DisplayLayout.safe_insets(Vector2i(1179, 2556), Rect2i(0, 177, 1179, 2277))
	_assert_insets(
		insets, {"top": 108.1, "bottom": 62.3, "left": 0.0, "right": 0.0}, "iPhone 15 竖屏"
	)
	assert_gt(float(insets["top"]), float(DisplayLayout.SAFE_TOP), "真实刘海比写死 88 更深")


func test_non_notch_full_screen_safe_area_has_zero_insets() -> void:
	var insets := DisplayLayout.safe_insets(Vector2i(1179, 2556), Rect2i(0, 0, 1179, 2556))
	_assert_insets(insets, {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}, "非刘海全屏")


func test_landscape_safe_area_lands_on_sides() -> void:
	var insets := DisplayLayout.safe_insets(Vector2i(2556, 1179), Rect2i(177, 0, 2202, 1179))
	_assert_insets(insets, {"top": 0.0, "bottom": 0.0, "left": 49.9, "right": 49.9}, "横屏")


func test_empty_safe_area_returns_zeros_without_error() -> void:
	var insets := DisplayLayout.safe_insets(Vector2i(1179, 2556), Rect2i())
	_assert_insets(insets, {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}, "空安全区")
	var zero_window := DisplayLayout.safe_insets(Vector2i.ZERO, Rect2i(0, 0, 1179, 2556))
	_assert_insets(zero_window, {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}, "零尺寸窗口")


func test_side_insets_plus_safe_width_fill_design_width() -> void:
	var insets := DisplayLayout.safe_insets(Vector2i(1179, 2556), Rect2i(30, 177, 1119, 2277))
	var safe_width_design := 1119.0 * (DESIGN_WIDTH / 1179.0)
	var total := float(insets["left"]) + safe_width_design + float(insets["right"])
	assert_almost_eq(total, DESIGN_WIDTH, 0.5, "左右 + 安全区宽 = 设计宽")


func test_current_insets_on_desktop_do_not_shrink_content() -> void:
	if not OS.has_feature("pc"):
		return
	var insets: Dictionary = DisplayLayout.current_insets()
	_assert_insets(insets, {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}, "桌面")
