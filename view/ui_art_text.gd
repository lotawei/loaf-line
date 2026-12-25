class_name UiArtText
extends RefCounted

## 扁平 UI 的文本与滚动小件（从 UiArt 尾部原样拆出，全 static、不反向引用 UiArt）：
## 星级符号串 / 墨字标签 / 无灰条滚动容器。UiArt 保留同名 static 薄委托，调用路径不变。

const COL_OUTLINE := UiPalette.COL_OUTLINE


static func stars(star: int) -> String:
	return "★".repeat(clampi(star, 1, 3))


static func style_scroll(scroll: ScrollContainer) -> void:
	## 所有滚动视图的统一入口：隐藏水平/垂直滚动条（不画灰条），但保留滑动本身。
	## 新建 ScrollContainer 后调用一次，别再逐处手写 scroll_mode。
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER


static func ink_text(label: Label, size := -1) -> void:
	if size < 0:
		size = UiThemeConfig.font_size("caption")
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", COL_OUTLINE)
