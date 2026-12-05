class_name IosShell
extends RefCounted

## iOS 发行壳与触觉抽象。桌面 / 无触觉设备：play_haptic 为 no-op（仅记日志供单测）。
## iOS 优先映射 UIImpactFeedback / UINotificationFeedback；禁止 Android 专用震动 API。
## 签名与 TestFlight 在 Mac + Xcode 完成，本次不做出包。

const ALLOWED_HAPTICS := {
	"light": true,
	"soft": true,
	"medium": true,
	"rigid": true,
	"heavy": true,
	"success": true,
	"warning": true,
}

## 用户系统关闭触觉时置 false。
var haptic_enabled: bool = true

var _haptic_log: Array = []


func is_ios() -> bool:
	return OS.get_name() == "iOS"


func prepare_export() -> Error:
	return ERR_UNAVAILABLE


func play_haptic(kind: StringName) -> void:
	if not haptic_enabled:
		return
	var key := String(kind)
	if not ALLOWED_HAPTICS.has(key):
		return
	_haptic_log.append(key)
	if not is_ios():
		## 桌面 / CI：空操作，不调用任何震动后端。
		return
	## iOS 桥接后置：UIImpactFeedbackStyle* / UINotificationFeedbackType*


func haptic_log() -> Array:
	return _haptic_log.duplicate()


func clear_haptic_log() -> void:
	_haptic_log.clear()
