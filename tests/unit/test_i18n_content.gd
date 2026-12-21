extends GutTest

## 国际化：数据内容文本（content text）覆写底座（core/i18n.gd）。
## 约定 data/i18n/<locale>/content.json：{schema_version, locale, content: {<kind>: {<id>: {<field>: "..."}}}}；
## 查表 I18n.content_text(kind, id, field, fallback, args)：
##   当前语言有非空覆写 → 用覆写（可带 {name} 占位符）；缺译 / 空串 / 表坏 → 原样返回调用方给的原数据文本
##   （不记 missing_keys()、不 warn、不吞字）。本周期不改任何 UI 消费方（中文逐字不变）。

const TMP_LOCALE := "tst_zz"
const TMP_DIR := "res://data/i18n/tst_zz"
const TMP_CONTENT := "res://data/i18n/tst_zz/content.json"

const EN_CONTENT := {
	"units":
	{
		"capybara_soothe":
		{
			"name": "Capybara Soothe",
			"blurb": "The calmest one on the bench.",
		},
	},
	"skills":
	{
		"soothe_rain":
		{
			"name": "Soothe Rain",
			"desc": "Grants {amount} shield to {target}.",
		},
	},
}


func before_each() -> void:
	I18n.reset()
	_cleanup_tmp()


func after_each() -> void:
	_cleanup_tmp()
	I18n.reset()


func _cleanup_tmp() -> void:
	var abs_dir := ProjectSettings.globalize_path(TMP_DIR)
	if FileAccess.file_exists(TMP_CONTENT):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_CONTENT))
	if DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.remove_absolute(abs_dir)
	GameAssets.clear_cache()


func _install_en(content: Dictionary = EN_CONTENT) -> void:
	I18n.install_table("en_US", {})
	I18n.install_content("en_US", content)
	assert_true(I18n.set_locale("en_US"), "注入 en_US 表后应能切到 en_US")


func test_default_locale_returns_original_text_and_records_no_missing() -> void:
	assert_eq(I18n.locale(), "zh_CN")
	assert_eq(
		I18n.content_text("units", "capybara_soothe", "name", "呼噜棉棉"),
		"呼噜棉棉",
		"没有 zh_CN 内容覆写表时原样返回数据文本"
	)
	assert_eq(
		I18n.content_text("skills", "soothe_rain", "desc", "给我方前排 +{amount} 护盾", {"amount": 3}),
		"给我方前排 +3 护盾",
		"回退文本同样做 {name} 占位符替换"
	)
	assert_eq(I18n.missing_keys().size(), 0, "内容文本缺译不算界面 key 缺口，不记 missing_keys()")
	assert_false(I18n.has_content("units", "capybara_soothe", "name"), "无覆写表时 has_content 为 false")


func test_injected_en_us_overrides_unit_and_skill_fields() -> void:
	_install_en()
	assert_eq(I18n.content_text("units", "capybara_soothe", "name", "呼噜棉棉"), "Capybara Soothe")
	assert_eq(
		I18n.content_text("units", "capybara_soothe", "blurb", "午睡公园里最沉得住气的家伙"),
		"The calmest one on the bench."
	)
	assert_eq(I18n.content_text("skills", "soothe_rain", "name", "细雨抚慰"), "Soothe Rain")
	assert_eq(I18n.content_text("units", "hamster_puff", "name", "仓鼠腮帮"), "仓鼠腮帮", "未翻译的条目回退原数据文本")
	assert_true(I18n.has_content("units", "capybara_soothe", "name"))
	assert_false(I18n.has_content("units", "hamster_puff", "name"))
	assert_eq(I18n.missing_keys().size(), 0)


func test_skill_template_override_formats_numbers_passed_by_caller() -> void:
	_install_en()
	var text := I18n.content_text(
		"skills", "soothe_rain", "desc", "给我方前排 +{amount} 护盾", {"amount": 2, "target": "前排"}
	)
	assert_eq(text, "Grants 2 shield to 前排.", "模板来自语言表，数值/名字由调用方传入，不翻译数字")
	assert_eq(
		I18n.content_text("skills", "soothe_rain", "desc", "原模板", {"amount": 9}),
		"Grants 9 shield to {target}.",
		"没传的占位符保持原样，不吞字"
	)


func test_partial_and_empty_overrides_fall_back_per_field() -> void:
	_install_en(
		{
			"units":
			{
				"capybara_soothe": {"name": "Capybara Soothe", "blurb": ""},
			},
			"skills":
			{
				"soothe_rain": {"name": 123, "desc": ["not", "a", "string"]},
			},
		}
	)
	assert_eq(I18n.content_text("units", "capybara_soothe", "name", "呼噜棉棉"), "Capybara Soothe")
	assert_eq(
		I18n.content_text("units", "capybara_soothe", "blurb", "午睡公园里最沉得住气的家伙"),
		"午睡公园里最沉得住气的家伙",
		"空串覆写按缺译处理"
	)
	assert_eq(I18n.content_text("skills", "soothe_rain", "name", "细雨抚慰"), "细雨抚慰", "非字符串值按缺译处理")
	assert_eq(I18n.content_text("skills", "soothe_rain", "desc", "原描述"), "原描述", "数组值按缺译处理")
	assert_false(I18n.has_content("skills", "soothe_rain", "name"))


func test_bad_or_empty_content_tables_do_not_crash() -> void:
	_install_en(
		{"units": "broken", "skills": {"soothe_rain": "broken"}, "items": {"x": {"name": ""}}}
	)
	assert_eq(I18n.content_text("units", "capybara_soothe", "name", "呼噜棉棉"), "呼噜棉棉")
	assert_eq(I18n.content_text("skills", "soothe_rain", "name", "细雨抚慰"), "细雨抚慰")
	assert_eq(I18n.content_text("items", "x", "name", "原饰品名"), "原饰品名")
	assert_eq(I18n.content_text("", "id", "name", "原文本"), "原文本", "空 kind 直接回退")
	assert_eq(I18n.content_text("units", "", "name", "原文本"), "原文本", "空 id 直接回退")
	assert_eq(I18n.content_text("units", "capybara_soothe", "", "原文本"), "原文本", "空 field 直接回退")
	I18n.install_content("en_US", {})
	assert_eq(I18n.content_text("units", "capybara_soothe", "name", "呼噜棉棉"), "呼噜棉棉")
	assert_eq(I18n.missing_keys().size(), 0)


func test_locale_switch_picks_that_locales_content_and_reset_clears_it() -> void:
	_install_en()
	assert_eq(I18n.content_text("units", "capybara_soothe", "name", "呼噜棉棉"), "Capybara Soothe")
	assert_true(I18n.set_locale("zh_CN"))
	assert_eq(
		I18n.content_text("units", "capybara_soothe", "name", "呼噜棉棉"),
		"呼噜棉棉",
		"切回 zh_CN 后读不到 en_US 覆写"
	)
	assert_true(I18n.set_locale("en_US"))
	I18n.reset()
	assert_eq(I18n.locale(), "zh_CN")
	assert_eq(
		I18n.content_text("units", "capybara_soothe", "name", "呼噜棉棉"), "呼噜棉棉", "reset() 清掉注入的内容表"
	)


func test_unknown_locale_without_table_keeps_current_locale() -> void:
	var before := I18n.locale()
	assert_false(I18n.set_locale(TMP_LOCALE), "没有文案表的语言不能被切到")
	assert_eq(I18n.locale(), before)
	assert_eq(I18n.content_text("units", "capybara_soothe", "name", "呼噜棉棉"), "呼噜棉棉")


func test_content_file_in_locale_dir_is_read_through_assets() -> void:
	assert_true(
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP_DIR)) == OK,
		"建临时语言目录"
	)
	var f := FileAccess.open(TMP_CONTENT, FileAccess.WRITE)
	assert_not_null(f, "写临时 content.json")
	if f == null:
		return
	(
		f
		. store_string(
			(
				JSON
				. stringify(
					{
						"schema_version": 1,
						"locale": TMP_LOCALE,
						"content":
						{
							"units": {"capybara_soothe": {"name": "Temp Capybara"}},
						},
					}
				)
			)
		)
	)
	f.close()
	GameAssets.clear_cache()
	I18n.reset()
	I18n.install_table(TMP_LOCALE, {})
	assert_true(I18n.set_locale(TMP_LOCALE), "装了空文案表就能切到该语言")
	assert_eq(I18n.content_text("units", "capybara_soothe", "name", "呼噜棉棉"), "Temp Capybara")
	assert_eq(I18n.content_text("units", "hamster_puff", "name", "仓鼠腮帮"), "仓鼠腮帮", "表里没有的条目回退原文")
	assert_false(I18n.has_content("units", "hamster_puff", "name"))


func test_content_file_with_bad_schema_falls_back_without_crashing() -> void:
	## 坏 JSON 语法由 GameAssets.json 按既有约定 push_error 并返回空字典（不在此重复）；
	## 这里守「合法 JSON 但 content 结构不对 / 缺 content 字段」→ 当空表、回退原文、不崩。
	for body in [
		{"schema_version": 1, "locale": TMP_LOCALE, "content": []},
		{"schema_version": 1, "locale": TMP_LOCALE},
		{
			"schema_version": 1,
			"locale": TMP_LOCALE,
			"content": {"units": {"capybara_soothe": "flat string"}}
		},
	]:
		assert_true(
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP_DIR)) == OK
		)
		var f := FileAccess.open(TMP_CONTENT, FileAccess.WRITE)
		assert_not_null(f)
		if f == null:
			return
		f.store_string(JSON.stringify(body))
		f.close()
		GameAssets.clear_cache()
		I18n.reset()
		I18n.install_table(TMP_LOCALE, {})
		assert_true(I18n.set_locale(TMP_LOCALE))
		assert_eq(
			I18n.content_text("units", "capybara_soothe", "name", "呼噜棉棉"),
			"呼噜棉棉",
			"坏结构的内容表当空表，回退原数据文本：%s" % str(body)
		)
		assert_eq(I18n.missing_keys().size(), 0)
