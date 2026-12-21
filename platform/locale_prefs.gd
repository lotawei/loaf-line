class_name LocalePrefs
extends RefCounted

## 语言偏好统一入口（platform 层）：串起 GameSave settings.locale（持久化）↔ I18n（运行时当前语言）
## ↔ GameEvents 「locale_changed」事件（订阅者重建页面/刷新文案用）。
## 分层：platform 可依赖 core（I18n / GameEvents）；core 不反向依赖这里。
## 约定：
##   - 启动：view/app_shell._ready() 调 LocalePrefs.apply_saved()——读存档 locale，切到有表的语言；
##     坏值 / 缺表 / 老存档无字段都回退默认语言 zh_CN，不崩、不覆盖存档。
##   - 切换：LocalePrefs.set_locale(id)——只有存在文案表的语言才成功；成功后写回 settings.locale，
##     语言真的变化时发 GameEvents.emit(&"locale_changed", {"locale", "previous"})；
##     坏输入返回 false，当前语言与存档都不动。
##   - 设置页语言选择行（`view/settings_screen.gd`，仅 available_locales() > 1 时显示）与页面刷新
##     已接（见 docs/design/i18n.md §4.10）：app_shell / collection 订阅 locale_changed 重建静态页与图鉴。

const EVENT_LOCALE_CHANGED := &"locale_changed"


static func apply_saved(save: GameSave = null) -> String:
	## 启动应用：用存档里的偏好切语言；缺表/坏值回退默认语言。返回最终生效的 locale。
	var target := _save(save).locale()
	if not I18n.set_locale(target):
		var fallback := I18n.default_locale()
		if not I18n.set_locale(fallback):
			push_warning("LocalePrefs: 默认语言 %s 也不可用" % fallback)
	return I18n.locale()


static func set_locale(locale_id: String, save: GameSave = null) -> bool:
	## 统一切换入口：校验有表 → 切 I18n → 持久化到 GameSave settings.locale → 发 locale_changed。
	## 没有文案表的语言返回 false，不写盘、不发事件。
	if not I18n.set_locale(locale_id):
		return false
	var target := _save(save)
	var previous := target.locale()
	target.set_locale(locale_id)
	if previous != locale_id:
		GameEvents.emit(EVENT_LOCALE_CHANGED, {"locale": locale_id, "previous": previous})
	return true


static func _save(save: GameSave) -> GameSave:
	return save if save != null else GameSave.new()
