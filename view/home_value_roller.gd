class_name HomeValueRoller
extends Node

## 首页数值滚动（队列 `ui-motion-coin`）：Label 从 0 滚到真实值（`count_roll.duration_ms`，ease_in_out）。
## 只改 Label 文本、不重画、不引位图；参数唯一来源 `data/ui/motion.json`（经 UiMotion）。
## 关键约定：**首帧 _process 才应用起始态（0）**，所以节点初始（稳态 / 暂停截图）Label 就是真实值——
## golden 零差异；`UiMotion.enabled = false` 时直接落到真实值并停手。

var target: Label
var _formatter: Callable
var _to: int = 0
var _from: int = 0
var _final_text: String = ""
var _t: float = 0.0
var _duration: float = 0.4
var _started: bool = false
var _done: bool = false


## 挂到数值 Label 上：formatter 把整数 → 显示文本（千分位 / "N / M" / i18n 模板）。
## section_key 选时长参数段：首页 `count_roll`（默认），我的页 `profile_roll`。
static func attach(
	label: Label, formatter: Callable, section_key: String = "count_roll"
) -> HomeValueRoller:
	var roller := HomeValueRoller.new()
	roller.name = "ValueRoller"
	roller.target = label
	roller._formatter = formatter
	var cfg := UiMotion.section(section_key)
	roller._duration = UiMotion.duration_s(cfg, "duration_ms", 400.0)
	label.add_child(roller)
	return roller


## 数字千分位（1260 → 1,260）；负数保留符号。首页 / 我的页共用同一格式器。
static func format_count(value: int) -> String:
	var n := absi(value)
	var digits := str(n)
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	out = digits + out
	return ("-" + out) if value < 0 else out


## 写入真实值：稳态立刻显示 final_text；若还没开播，首帧 _process 起从 0 滚到 value。
## 滚动中/结束后再刷新 → 直接落到新终值（不重播）。
func set_value(value: int, final_text: String) -> void:
	_to = value
	_final_text = final_text
	if target == null or not is_instance_valid(target):
		return
	target.text = final_text
	if _started and not _done:
		_finish()


func is_done() -> bool:
	return _done


func _process(delta: float) -> void:
	if _done:
		return
	if target == null or not is_instance_valid(target):
		_finish()
		return
	if not UiMotion.enabled or _to == 0:
		_finish()
		return
	_started = true
	_t = minf(_t + delta / maxf(_duration, 0.001), 1.0)
	_apply(_t)
	if _t >= 1.0:
		_finish()


func _apply(t: float) -> void:
	## 起点值 = 0（缺省）；最终帧由 _finish 写回 _final_text 保证逐字一致。
	target.text = _text_for(UiMotion.count_value(t, _from, _to))


func _text_for(value: int) -> String:
	if _formatter.is_valid():
		var out: Variant = _formatter.call(value)
		if typeof(out) == TYPE_STRING:
			return str(out)
	return str(value)


func _finish() -> void:
	_done = true
	_t = 1.0
	if target != null and is_instance_valid(target):
		target.text = _final_text
	set_process(false)
