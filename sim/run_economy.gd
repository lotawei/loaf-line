class_name RunEconomy
extends RefCounted

## 跑刀经济常量与公式。数值对齐玩法策划「数值框架 / 一回合怎么走」，禁止自行改数。
##
## 实际取值优先读 data/balance/economy.json（系数层，见 sim/balance.gd）；下面的常量
## 是缺表/缺字段时的兜底，仍保留同名以便现有测试与调用点引用。探针命令与验收带见
## data/balance/README.md。

const STARTING_GOLD := 10
## 每回合发金：6 金 = 每回合 5~6 个动作（买 4 只 / 买 3 刷新 1 / 存钱吃息）。
## 旧版曾发 12 金，结果「一回合买光货架」变成无脑最优解，没有取舍，已弃用。
const GOLD_PER_ROUND := 6
## 每场胜利额外奖励 2 金：滚一点雪球，但不足以让人躺着赢
const GOLD_PER_WIN := 2
const INTEREST_PER_STACK := 5
const INTEREST_CAP := 5
const REROLL_COST := 1
## 出售 refund 的下限：一件东西至少能卖 1 金，不然卖棋子等于纯亏动作
const SELL_REFUND := 1
## 合出 N 星要几张 1★：merge_copies^(N-1)。2 合 1 = 1★×2→2★、2★×2→3★（3★ 共 4 张）。
const MERGE_COPIES := 2
## 卖出回几份本体价（按星级）：必须严格低于合成成本，否则卖 3★ 等于零成本试错。
## 2 合 1 成本：1★=1 张、2★=2 张、3★=4 张 → 回收 1 / 1 / 2 份。
const SELL_REFUND_MULTIPLIER := {1: 1, 2: 1, 3: 2}
const STARTING_HEARTS := 6
const SHOP_SLOT_COUNT := 5
## 备战席 8 格：攒 3★ 要同时持有 2 个 2★（2 合 1），少于 4 格会卡住合成
const BENCH_SLOT_COUNT := 8

const _RARITY_PRICE := {"common": 1, "uncommon": 2, "rare": 3}


static func starting_gold() -> int:
	return Balance.economy_int("starting_gold", STARTING_GOLD)


static func gold_per_round() -> int:
	return Balance.economy_int("gold_per_round", GOLD_PER_ROUND)


static func gold_per_win() -> int:
	return Balance.economy_int("gold_per_win", GOLD_PER_WIN)


static func interest_per_stack() -> int:
	return Balance.economy_int("interest_per_stack", INTEREST_PER_STACK)


static func interest_cap() -> int:
	return Balance.economy_int("interest_cap", INTEREST_CAP)


static func reroll_cost() -> int:
	return Balance.economy_int("reroll_cost", REROLL_COST)


static func sell_refund_floor() -> int:
	return Balance.economy_int("sell_refund_floor", SELL_REFUND)


static func merge_copies() -> int:
	## 合一只需要几张同名同星：data/balance/economy.json → merge_copies（至少 2）。
	return maxi(2, Balance.economy_int("merge_copies", MERGE_COPIES))


static func merge_cost_copies(star: int) -> int:
	## 合出一张 star 星共要几张 1★ 本体：merge_copies^(star-1)（2 合 1 → 1 / 2 / 4）。
	var copies_per := merge_copies()
	var total := 1
	for _i in clampi(star, 1, 3) - 1:
		total *= copies_per
	return total


static func sell_refund_multiplier(star: int) -> int:
	## 卖出回收几份本体价：economy.json → sell_refund_multiplier（缺表回退常量）。
	var clamped := clampi(star, 1, 3)
	var fallback := int(SELL_REFUND_MULTIPLIER.get(clamped, 1))
	return maxi(0, Balance.sell_refund_multiplier(clamped, fallback))


static func starting_hearts() -> int:
	return Balance.economy_int("starting_hearts", STARTING_HEARTS)


static func shop_slot_count() -> int:
	return Balance.economy_int("shop_slot_count", SHOP_SLOT_COUNT)


static func bench_slot_count() -> int:
	return Balance.economy_int("bench_slot_count", BENCH_SLOT_COUNT)


static func price_for_rarity(rarity: String) -> int:
	return Balance.rarity_price(rarity, int(_RARITY_PRICE.get(rarity, 1)))


## 出售退款：卖价必须低于「重新攒一张」的成本，否则就是零成本试错。
## 2 合 1 成本 1/2/4 张，回收 1/1/2 份本体价（倍率在 economy.json，可用 override 校验卖 < 成本）。
static func sell_refund(base_price: int, star: int, floor_override: int = -1) -> int:
	var copies := sell_refund_multiplier(star)
	var floor_value := sell_refund_floor() if floor_override < 0 else floor_override
	return maxi(floor_value, base_price * copies)


static func interest_for_gold(amount: int) -> int:
	var per_stack := interest_per_stack()
	if per_stack <= 0:
		return 0
	if amount < per_stack:
		return 0
	return mini(int(amount / per_stack), interest_cap())
