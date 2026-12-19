class_name GameScheduler
extends RefCounted

## 可暂停 / 倍速 / 手动步进的任务调度器（core 层，不依赖 Node / SceneTree timer）。
## 时间轴只在本对象内部推进：测试里按固定秒数 advance() 直接断言，view 用 _process(delta) 统一驱动。
## 到点顺序 = 到期时间升序 → 入队顺序（seq）升序，同帧多回调确定性触发。
## 回调里 schedule / cancel / cancel_tag 安全：触发前先从任务表取出 / 更新，扫描永远看当前活任务。
## 回调里抛脚本错误不会中断本轮其余回调（Godot 调用方继续执行；错误仍由引擎日志记录）。

const MIN_INTERVAL := 0.001
const MAX_STEPS_PER_ADVANCE := 100000
const EPSILON := 0.000001

var _tasks: Dictionary = {}
var _next_id: int = 1
var _seq: int = 0
var _time: float = 0.0


## 延迟执行一次：delay_sec <= 0 表示下一口 advance 立即到期。回调无效返回 0（不排程）。
func schedule(delay_sec: float, callable: Callable, tag: String = "") -> int:
	if not callable.is_valid():
		return 0
	var id := _next_id
	_next_id += 1
	_seq += 1
	_interval_insert(id, callable, maxf(delay_sec, 0.0), 0.0, 1, tag)
	return id


## 周期执行：首次在 interval_sec 后，之后每 interval_sec 一次（固定网格，不漂移）。
## repeat_count = -1 无限；> 0 为总执行次数；0 不排程并返回 0。回调无效返回 0。
## interval_sec 下限 MIN_INTERVAL（防止 0 间隔同帧无限触发）。
func schedule_repeating(
	interval_sec: float, callable: Callable, repeat_count: int = -1, tag: String = ""
) -> int:
	if not callable.is_valid() or repeat_count == 0:
		return 0
	var step := maxf(interval_sec, MIN_INTERVAL)
	var id := _next_id
	_next_id += 1
	_seq += 1
	var remaining := -1 if repeat_count < 0 else repeat_count
	_interval_insert(id, callable, step, step, remaining, tag)
	return id


## 取消单个任务（未找到返回 false）。回调内取消自己/同帧其他任务安全。
func cancel(id: int) -> bool:
	if id <= 0 or not _tasks.has(id):
		return false
	_tasks.erase(id)
	return true


## 取消某 tag 的全部任务，返回取消数量。空 tag 取消所有未标 tag 的任务。
func cancel_tag(tag: String) -> int:
	var doomed: Array = []
	for id in _tasks.keys():
		var task: Dictionary = _tasks[id]
		if str(task.get("tag", "")) == tag:
			doomed.append(id)
	for id in doomed:
		_tasks.erase(id)
	return doomed.size()


## 清空全部任务，保留当前时间轴（时间不归零）。需要彻底重置用 reset()。
func clear() -> void:
	_tasks.clear()


func has_pending() -> bool:
	return not _tasks.is_empty()


func pending_count() -> int:
	return _tasks.size()


## 当前调度器内部时间（秒，不受 speed 之外的外部时钟影响）。
func now() -> float:
	return _time


## 推进 dt_sec（乘 speed）；paused 为 true 时不推进也不触发任何回调。
## 同一口 advance 内到期时间 <= target 的回调按 (due, seq) 顺序全部触发；
## 返回本次触发次数。回调内新排的 0 延迟任务若未超过 target 也会在同一口触发。
func advance(dt_sec: float, speed: float = 1.0, paused: bool = false) -> int:
	if paused or dt_sec <= 0.0 or speed <= 0.0:
		return 0
	var target := _time + dt_sec * speed
	var fired := 0
	var steps := 0
	while steps < MAX_STEPS_PER_ADVANCE:
		var next := _pop_earliest(target)
		if next.is_empty():
			break
		steps += 1
		_time = maxf(_time, float(next["due"]))
		fired += 1
		var cb: Callable = next["callable"]
		if cb.is_valid():
			cb.call()
	_time = target
	return fired


## 清空任务并把时间轴 / 编号全部归零（测试与整局重开用）。
func reset() -> void:
	_tasks.clear()
	_next_id = 1
	_seq = 0
	_time = 0.0


func _interval_insert(
	id: int, callable: Callable, due_offset: float, interval: float, remaining: int, tag: String
) -> void:
	_tasks[id] = {
		"callable": callable,
		"due": _time + due_offset,
		"interval": interval,
		"remaining": remaining,
		"tag": tag,
		"seq": _seq,
	}


func _pop_earliest(target: float) -> Dictionary:
	var best_id := 0
	var best_due := 0.0
	var best_seq := 0
	var found := false
	for id in _tasks.keys():
		var task: Dictionary = _tasks[id]
		var due := float(task["due"])
		if due > target + EPSILON:
			continue
		var seq := int(task["seq"])
		if (
			not found
			or due < best_due - EPSILON
			or (absf(due - best_due) <= EPSILON and seq < best_seq)
		):
			found = true
			best_id = int(id)
			best_due = due
			best_seq = seq
	if not found:
		return {}
	var picked: Dictionary = _tasks[best_id]
	if float(picked["interval"]) <= 0.0:
		_tasks.erase(best_id)
		return _copy_task(best_id, picked)
	var left := int(picked["remaining"])
	if left > 0:
		left -= 1
		if left == 0:
			_tasks.erase(best_id)
			return _copy_task(best_id, picked)
		picked["remaining"] = left
	picked["due"] = float(picked["due"]) + maxf(float(picked["interval"]), MIN_INTERVAL)
	_seq += 1
	picked["seq"] = _seq
	return _copy_task(best_id, picked)


func _copy_task(id: int, task: Dictionary) -> Dictionary:
	return {
		"id": id,
		"callable": task["callable"],
		"due": task["due"],
		"tag": task["tag"],
	}
