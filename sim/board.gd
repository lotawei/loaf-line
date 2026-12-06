class_name Board
extends RefCounted

## 模拟层：五格棋盘站位与出手顺序。确定性、无渲染依赖。
## 前排 2 格抗伤，后排 3 格输出 / 辅助；拍子制出手顺序固定。

enum Slot {
	FRONT_LEFT,
	FRONT_RIGHT,
	BACK_LEFT,
	BACK_MIDDLE,
	BACK_RIGHT,
}

const SLOT_COUNT := 5
const FRONT_COUNT := 2
const BACK_COUNT := 3


func slot_count() -> int:
	return SLOT_COUNT


func front_slot_count() -> int:
	return FRONT_COUNT


func back_slot_count() -> int:
	return BACK_COUNT


func front_slots() -> Array[int]:
	var slots: Array[int] = [Slot.FRONT_LEFT, Slot.FRONT_RIGHT]
	return slots


func back_slots() -> Array[int]:
	var slots: Array[int] = [Slot.BACK_LEFT, Slot.BACK_MIDDLE, Slot.BACK_RIGHT]
	return slots


func turn_order() -> Array[int]:
	## 前左 → 前右 → 后左 → 后中 → 后右
	var order: Array[int] = [
		Slot.FRONT_LEFT,
		Slot.FRONT_RIGHT,
		Slot.BACK_LEFT,
		Slot.BACK_MIDDLE,
		Slot.BACK_RIGHT,
	]
	return order


static func preferred_slots_for_row(row: String) -> Array:
	## 「中」是职能定位不是第三排：默认后中，被占则后左/后右。不锁格。
	match row:
		"front":
			return [Slot.FRONT_LEFT, Slot.FRONT_RIGHT]
		"mid":
			return [Slot.BACK_MIDDLE, Slot.BACK_LEFT, Slot.BACK_RIGHT]
		"back":
			return [Slot.BACK_LEFT, Slot.BACK_MIDDLE, Slot.BACK_RIGHT]
		_:
			return [
				Slot.FRONT_LEFT, Slot.FRONT_RIGHT, Slot.BACK_LEFT, Slot.BACK_MIDDLE, Slot.BACK_RIGHT
			]
