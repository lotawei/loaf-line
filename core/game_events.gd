class_name GameEvents
extends RefCounted

## 轻量同步事件总线（core 层）：StringName 事件名 → 订阅者列表。
## 订阅者在回调里退订安全（遍历快照 + 回调前复查句柄仍有效）；回调里新订阅不会收到本次 emit。
## emit 同步调用，payload 为 Dictionary（约定只读，需要改的订阅者自行 duplicate）。
## 句柄全局递增不复用：过期句柄不会误删新订阅。无效 Callable 不订阅（返回 0）。

static var _subs: Dictionary = {}
static var _next_handle: int = 1


## 订阅事件，返回订阅句柄（<=0 表示无效）。tag 只作语义标注，供调用方记录/批量管理。
static func subscribe(event: StringName, callable: Callable, tag: String = "") -> int:
	if not callable.is_valid():
		return 0
	var key := StringName(event)
	var handle := _next_handle
	_next_handle += 1
	if not _subs.has(key):
		_subs[key] = []
	(_subs[key] as Array).append({"handle": handle, "callable": callable, "tag": tag})
	return handle


## 退订：按句柄移除，返回是否找到并移除。
static func unsubscribe(handle: int) -> bool:
	if handle <= 0:
		return false
	for key in _subs.keys():
		var list: Array = _subs[key]
		for i in list.size():
			var entry: Dictionary = list[i]
			if int(entry.get("handle", 0)) == handle:
				list.remove_at(i)
				if list.is_empty():
					_subs.erase(key)
				return true
	return false


## 发布事件：按订阅顺序同步调用（遍历快照；回调中退订的订阅者若还没轮到会被跳过）。
## 返回实际投递次数。
static func emit(event: StringName, payload: Dictionary = {}) -> int:
	var key := StringName(event)
	if not _subs.has(key):
		return 0
	var snapshot: Array = (_subs[key] as Array).duplicate()
	var delivered := 0
	for entry in snapshot:
		var handle := int((entry as Dictionary).get("handle", 0))
		if not _still_subscribed(key, handle):
			continue
		var cb: Variant = (entry as Dictionary).get("callable", null)
		if not (cb is Callable):
			continue
		var callable: Callable = cb
		if not callable.is_valid():
			continue
		callable.call(payload)
		delivered += 1
	return delivered


## 清空所有订阅（句柄计数保持递增，不复用旧句柄）。
static func clear() -> void:
	_subs.clear()


## 某事件的当前订阅数（调试 / 测试用）。
static func subscriber_count(event: StringName = &"") -> int:
	if event == &"":
		var total := 0
		for key in _subs.keys():
			total += (_subs[key] as Array).size()
		return total
	var key := StringName(event)
	if not _subs.has(key):
		return 0
	return (_subs[key] as Array).size()


static func _still_subscribed(key: StringName, handle: int) -> bool:
	if not _subs.has(key):
		return false
	for entry in _subs[key] as Array:
		if int((entry as Dictionary).get("handle", 0)) == handle:
			return true
	return false
