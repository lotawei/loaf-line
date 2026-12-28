class_name GameSaveSettings
extends RefCounted

## GameSave 的设置块：原样从 platform/game_save.gd 迁出（行为零变化）。
## 全 static，`host` 为 GameSave 实例：动态读 `host.store` 并调 `host.load_settings` 等既有方法
## （不写具体类型以避免 class_name 循环引用，同 platform/ 其它 helper）。
## 规范化走 GameSaveNormalize（单向依赖，不反向引用 GameSave）；宿主保留 const 别名与同名薄委托。

const SLOT_SETTINGS := "settings"

## bgm_volume 默认 60：比音效（0 dB / 100%）轻，旧存档缺字段时也落这个值。
const DEFAULT_BGM_VOLUME := 60
## locale 只存用户偏好；是否可用（有表）由 LocalePrefs 在应用时判定，坏值回退默认。
const DEFAULT_LOCALE := "zh_CN"
const DEFAULT_SETTINGS := {
	"sfx_muted": false,
	"haptics": true,
	"bgm_enabled": true,
	"bgm_volume": DEFAULT_BGM_VOLUME,
	"locale": DEFAULT_LOCALE,
	"motion": true,
}


static func load_settings(host: Variant) -> Dictionary:
	var out: Dictionary = DEFAULT_SETTINGS.duplicate()
	var raw: Variant = host.store.load(SLOT_SETTINGS)
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var d: Dictionary = raw
	out["sfx_muted"] = GameSaveNormalize.as_bool(d.get("sfx_muted", false), false)
	out["haptics"] = GameSaveNormalize.as_bool(d.get("haptics", true), true)
	out["bgm_enabled"] = GameSaveNormalize.as_bool(d.get("bgm_enabled", true), true)
	out["bgm_volume"] = GameSaveNormalize.as_volume(
		d.get("bgm_volume", DEFAULT_BGM_VOLUME), DEFAULT_BGM_VOLUME
	)
	out["locale"] = GameSaveNormalize.as_locale(d.get("locale", DEFAULT_LOCALE), DEFAULT_LOCALE)
	out["motion"] = GameSaveNormalize.as_bool(d.get("motion", true), true)
	return out


static func save_settings(host: Variant, settings: Dictionary) -> Error:
	var clean := {
		"sfx_muted": GameSaveNormalize.as_bool(settings.get("sfx_muted", false), false),
		"haptics": GameSaveNormalize.as_bool(settings.get("haptics", true), true),
		"bgm_enabled": GameSaveNormalize.as_bool(settings.get("bgm_enabled", true), true),
		"bgm_volume":
		GameSaveNormalize.as_volume(
			settings.get("bgm_volume", DEFAULT_BGM_VOLUME), DEFAULT_BGM_VOLUME
		),
		"locale":
		GameSaveNormalize.as_locale(settings.get("locale", DEFAULT_LOCALE), DEFAULT_LOCALE),
		"motion": GameSaveNormalize.as_bool(settings.get("motion", true), true),
	}
	return host.store.save(SLOT_SETTINGS, clean)


static func sfx_muted(host: Variant) -> bool:
	return bool(host.load_settings().get("sfx_muted", false))


static func set_sfx_muted(host: Variant, muted: bool) -> void:
	var settings: Dictionary = host.load_settings()
	settings["sfx_muted"] = muted
	host.save_settings(settings)


static func haptics_enabled(host: Variant) -> bool:
	return bool(host.load_settings().get("haptics", true))


static func set_haptics(host: Variant, enabled: bool) -> void:
	var settings: Dictionary = host.load_settings()
	settings["haptics"] = enabled
	host.save_settings(settings)


static func bgm_enabled(host: Variant) -> bool:
	return bool(host.load_settings().get("bgm_enabled", true))


static func set_bgm_enabled(host: Variant, enabled: bool) -> void:
	var settings: Dictionary = host.load_settings()
	settings["bgm_enabled"] = enabled
	host.save_settings(settings)


static func bgm_volume(host: Variant) -> int:
	return int(host.load_settings().get("bgm_volume", DEFAULT_BGM_VOLUME))


static func set_bgm_volume(host: Variant, percent: int) -> void:
	var settings: Dictionary = host.load_settings()
	settings["bgm_volume"] = clampi(percent, 0, 100)
	host.save_settings(settings)


static func motion_enabled(host: Variant) -> bool:
	return bool(host.load_settings().get("motion", true))


static func set_motion_enabled(host: Variant, enabled: bool) -> void:
	## 界面动效开关（复用 UiMotion.enabled；默认 true，关闭后首页/图鉴动效停用）。
	var settings: Dictionary = host.load_settings()
	settings["motion"] = enabled
	host.save_settings(settings)


static func locale(host: Variant) -> String:
	return str(host.load_settings().get("locale", DEFAULT_LOCALE))


static func set_locale(host: Variant, locale_id: String) -> void:
	## 只写偏好（规范化空串/垃圾值为默认）；真正切换语言并通知走 LocalePrefs.set_locale。
	var settings: Dictionary = host.load_settings()
	settings["locale"] = locale_id
	host.save_settings(settings)
