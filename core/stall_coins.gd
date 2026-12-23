class_name StallCoins
extends RefCounted

## 局外金币规则（core 层纯函数，不依赖 sim / view）：
## 数据表 data/stall/coins.json 定义 per_win（每胜）与 clear_bonus（通关额外）；
## 主线结算产出 = per_win * 实际胜场 + (cleared ? clear_bonus : 0)。
## 只用于摊位「阿橘的杂货摊」纯外观收集（meta.coins），与局内金币无关；
## 每日挑战首版不产出（不走本层）。表坏 / 缺字段 / 负值一律回落默认，不崩。

const TABLE_PATH := "res://data/stall/coins.json"
const SCHEMA_VERSION := 1
const DEFAULT_PER_WIN := 1
const DEFAULT_CLEAR_BONUS := 3


## 归一化后的表：{per_win, clear_bonus}；schema 版本不对或坏表 → 默认值。
static func table() -> Dictionary:
	var raw := GameAssets.json(TABLE_PATH)
	var schema := _amount(raw.get("schema_version", 0), 0)
	if schema != SCHEMA_VERSION:
		return {"per_win": DEFAULT_PER_WIN, "clear_bonus": DEFAULT_CLEAR_BONUS}
	return {
		"per_win": _amount(raw.get("per_win", DEFAULT_PER_WIN), DEFAULT_PER_WIN),
		"clear_bonus": _amount(raw.get("clear_bonus", DEFAULT_CLEAR_BONUS), DEFAULT_CLEAR_BONUS),
	}


static func per_win() -> int:
	return int(table().get("per_win", DEFAULT_PER_WIN))


static func clear_bonus() -> int:
	return int(table().get("clear_bonus", DEFAULT_CLEAR_BONUS))


## 一趟主线的局外金币产出：per_win * max(wins, 0) + (cleared ? clear_bonus : 0)。
static func run_reward(cleared: bool, wins: int) -> int:
	var w := maxi(wins, 0)
	return per_win() * w + (clear_bonus() if cleared else 0)


static func _amount(value: Variant, fallback: int) -> int:
	## 非负整数（接受 int/float/整数字符串）；负值 / 非数值 → fallback。
	match typeof(value):
		TYPE_INT:
			var n := int(value)
			return n if n >= 0 else fallback
		TYPE_FLOAT:
			var f := int(value)
			return f if f >= 0 else fallback
		TYPE_STRING:
			var s := str(value)
			if s.is_valid_int():
				var parsed := int(s)
				return parsed if parsed >= 0 else fallback
		_:
			pass
	return fallback
