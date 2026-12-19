class_name RngStreams
extends RefCounted

## 确定性命名随机流（core 层，不依赖 sim / view）。
## 用途：新增随机机制（老虎机 / 指定棋子 / 概率必出 / 每日挑战）必须用命名流，
## 不得消费现有 shop / battle 主流（现有 seed 基线对 RNG 消耗顺序敏感，不能变）。
## 同 master_seed + 同 stream_name → 永远同序列；不同名称 / 不同 master seed → 序列独立。
## 派生算法（FNV-1a 32 + 32 位混洗）是项目自有契约，不依赖 Godot 内部 RNG 实现，
## 跨 Godot 版本稳定；改算法等于改全部命名流序列，必须视为破坏性变更并同步基线。

const FNV_OFFSET_BASIS := 2166136261
const FNV_PRIME := 16777619
const MASK32 := 0xFFFFFFFF
const MIX_MULT := 0x45D9F3B
const SEED_MASK := 0x7FFFFFFF


## 由 (master_seed, stream_name) 稳定派生 31 位非负种子。纯函数、无内部状态。
static func derive_seed(master_seed: int, stream_name: String) -> int:
	var name_hash := _fnv1a32(stream_name)
	var low := master_seed & MASK32
	var high := (master_seed >> 32) & MASK32
	var mixed := name_hash ^ _mix32(low)
	mixed = _mix32(mixed ^ high)
	return mixed & SEED_MASK


## 取一条命名随机流：同输入同序列；各流独立，互不消耗。
static func stream(master_seed: int, stream_name: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = derive_seed(master_seed, stream_name)
	return rng


## 闭区间 [lo, hi] 取整数；参数反了自动交换；lo == hi 直接返回 lo（不消耗流）。
static func next_int(rng: RandomNumberGenerator, lo: int, hi: int) -> int:
	if rng == null:
		return lo
	if lo > hi:
		var tmp := lo
		lo = hi
		hi = tmp
	if lo == hi:
		return lo
	return rng.randi_range(lo, hi)


static func _fnv1a32(text: String) -> int:
	var hash_val := FNV_OFFSET_BASIS
	for i in text.length():
		hash_val = hash_val ^ (text.unicode_at(i) & MASK32)
		hash_val = (hash_val * FNV_PRIME) & MASK32
	return hash_val


static func _mix32(value: int) -> int:
	var x := value & MASK32
	x = (((x >> 16) ^ x) * MIX_MULT) & MASK32
	x = (((x >> 16) ^ x) * MIX_MULT) & MASK32
	x = (x >> 16) ^ x
	return x & MASK32
