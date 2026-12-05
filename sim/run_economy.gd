class_name RunEconomy
extends RefCounted

## 跑刀经济常量与公式。数值对齐玩法策划「数值框架 / 一回合怎么走」，禁止自行改数。

const STARTING_GOLD := 10
const GOLD_PER_ROUND := 10
const INTEREST_PER_STACK := 5
const INTEREST_CAP := 5
const REROLL_COST := 1
const SELL_REFUND := 1
const STARTING_HEARTS := 5
const WINS_TO_CLEAR := 8
const SHOP_SLOT_COUNT := 5
const BENCH_SLOT_COUNT := 6

const _RARITY_PRICE := {"common": 1, "uncommon": 2, "rare": 3}


static func price_for_rarity(rarity: String) -> int:
	return int(_RARITY_PRICE.get(rarity, 1))


static func interest_for_gold(amount: int) -> int:
	if amount < INTEREST_PER_STACK:
		return 0
	return mini(int(amount / INTEREST_PER_STACK), INTEREST_CAP)
