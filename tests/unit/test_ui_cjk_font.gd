extends GutTest

## 项目自带可商用简体中文字体；关掉系统回退后，正式 UI 文案须全部有字形。

const FONT_PATH := "res://fonts/NotoSansSC-Regular.otf"
const SYMBOLS_PATH := "res://fonts/NotoSansSymbols2-Regular.ttf"
const THEME_PATH := "res://view/ui_theme.tres"
const LICENSE_PATH := "res://fonts/OFL.txt"


func test_project_ships_ofl_cjk_font_and_theme() -> void:
	assert_true(FileAccess.file_exists(FONT_PATH), "须打包 Noto Sans SC Regular")
	assert_true(FileAccess.file_exists(SYMBOLS_PATH), "须打包符号回退字体以覆盖❤等")
	assert_true(FileAccess.file_exists(LICENSE_PATH), "须附带 SIL OFL")
	assert_true(FileAccess.file_exists("res://fonts/LICENSE"), "须保留上游 LICENSE")
	assert_eq(
		str(ProjectSettings.get_setting("gui/theme/custom", "")),
		THEME_PATH,
		"项目默认 Theme 须指向 ui_theme.tres"
	)
	assert_true(ResourceLoader.exists(THEME_PATH), "缺少 ui_theme.tres")
	var theme: Theme = load(THEME_PATH) as Theme
	assert_not_null(theme, "Theme 资源须可加载")
	assert_not_null(theme.default_font, "Theme 须设置 default_font")
	assert_not_null(theme.get_font("font", "Label"), "Label 须走项目字体")
	assert_not_null(theme.get_font("font", "Button"), "Button 须走项目字体")
	assert_not_null(theme.get_font("normal_font", "RichTextLabel"), "RichTextLabel 须走项目字体")


func test_formal_ui_copy_has_glyphs_without_system_fallback() -> void:
	assert_true(ResourceLoader.exists(THEME_PATH), "先挂 Theme 再验字形")
	var theme: Theme = load(THEME_PATH) as Theme
	var font: Font = theme.default_font.duplicate(true)
	_disable_system_fallback(font)
	var missing: PackedStringArray = PackedStringArray()
	var strings: PackedStringArray = UiFormalCopy.all_strings()
	assert_gt(strings.size(), 20, "正式文案清单不应过空")
	assert_true(strings.has(BoardViewLayout.enemy_side_label()), "须含敌方侧标签")
	assert_true(strings.has("呼噜棉棉"), "须含六只正式名")
	assert_true(strings.has("负鼠翻车★1"), "须含带星正式名")
	for text in strings:
		for i in text.length():
			var codepoint: int = text.unicode_at(i)
			if codepoint <= 0x1F:
				continue
			if not _has_glyph(font, codepoint):
				missing.append("%s U+%04X（%s）" % [String.chr(codepoint), codepoint, text])
	assert_eq(missing.size(), 0, "缺字形：%s" % "；".join(missing))


func _disable_system_fallback(font: Font) -> void:
	if font is FontFile:
		(font as FontFile).allow_system_fallback = false
	elif font is FontVariation:
		var variation := font as FontVariation
		if variation.base_font != null:
			_disable_system_fallback(variation.base_font)
	for fallback in font.fallbacks:
		if fallback != null:
			_disable_system_fallback(fallback)


func _has_glyph(font: Font, codepoint: int) -> bool:
	if font.has_char(codepoint):
		return true
	if font is FontVariation:
		var base: Font = (font as FontVariation).base_font
		if base != null and _has_glyph(base, codepoint):
			return true
	for fallback in font.fallbacks:
		if fallback != null and _has_glyph(fallback, codepoint):
			return true
	return false
