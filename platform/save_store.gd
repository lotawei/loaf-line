class_name SaveStore
extends RefCounted

## 存档接口占位。平台实现（iOS / 桌面）后置。


func save(_slot: String, _payload: Dictionary) -> Error:
	return ERR_UNAVAILABLE


func load(_slot: String) -> Dictionary:
	return {}


func clear(_slot: String) -> Error:
	return ERR_UNAVAILABLE
