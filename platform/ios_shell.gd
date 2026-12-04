class_name IosShell
extends RefCounted

## iOS 发行壳接口占位。签名与 TestFlight 在 Mac + Xcode 完成，本次不做出包。


func is_ios() -> bool:
	return OS.get_name() == "iOS"


func prepare_export() -> Error:
	return ERR_UNAVAILABLE
