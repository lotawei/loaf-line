# P1-05 安全区写死常量，未用系统安全区 API

- **优先级**：P1（真机 / iPad / 灵动岛必现）
- **位置**：`view/display_layout.gd:10-15`
- **状态**：未修

## 现状

```gdscript
const DESIGN_WIDTH := 720
const DESIGN_HEIGHT := 1560
const SAFE_TOP := 88        ## 刘海 / 状态栏安全区（设计坐标像素）
const SAFE_BOTTOM := 64     ## Home Indicator 安全区
const SAFE_SIDE := 24
```

`run_demo._build_ui()` 直接用这三个常量给 `_root` 设 offset（`run_demo.gd:156-159`）。

## 影响

- 设计坐标 720×1560 与真机逻辑分辨率按 `stretch/aspect=keep` 缩放，常量只在「基准机型 + 竖屏」成立；
- 灵动岛、iPad（无 Home Indicator 但有不同 inset）、横屏、以及 iOS 上「状态栏隐藏/显示」切换时，会压刘海或底部被手势条盖住；
- 项目已有 `test_display_layout.gd`，但它测的是常量本身，测不出真机偏差。

## 建议

- 运行时取 `DisplayServer.get_display_safe_area()`（Godot 4.2+），换算到 canvas 坐标后作为 `_root` 的 offset；`DisplayLayout` 只保留设计尺寸与兜底常量；
- 注意 Godot 的 `window/stretch` 下该 API 返回的是**屏幕像素**，需要除以 `content_scale_factor` 或用 `get_viewport().get_visible_rect()` 换算——建议封装成 `DisplayLayout.apply_safe_area(control)`；
- 加一条 headless 用例：模拟非零 safe area → `_root.offset_top` 等于换算值。

## 验收标准

真机（含灵动岛机型）与 iPad 竖屏下，标题不压刘海、底部按钮不被手势条遮挡；模拟不同 safe area 的单测通过。
