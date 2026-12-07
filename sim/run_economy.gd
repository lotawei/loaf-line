class_name RunEconomy
extends RefCounted

## 跑刀经济常量与公式。数值对齐玩法策划「数值框架 / 一回合怎么走」，禁止自行改数。

const STARTING_GOLD := 10
const GOLD_PER_ROUND := 12
## 每场胜利额外奖励：滚一点雪球，但不足以让人躺着赢
const GOLD_PER_WIN := 1
const INTEREST_PER_STACK := 5
const INTEREST_CAP := 5
const REROLL_COST := 1
const SELL_REFUND := 1
const STARTING_HEARTS := 6
const WINS_TO_CLEAR := 8
const SHOP_SLOT_COUNT := 5
const BENCH_SLOT_COUNT := 6

const _RARITY_PRICE := {"common": 1, "uncommon": 2, "rare": 3}


static func price_for_rarity(rarity: String) -> int:
	return int(_RARITY_PRICE.get(rarity, 1))


## 出售退款：按「合出它用了几个 1 星本体」算，1★=原价、2★=3×、3★=9×
static func sell_refund(base_price: int, star: int) -> int:
	var copies := 1
	match clampi(star, 1, 3):
		2:
			copies = 3
		3:
			copies = 9
	return maxi(1, base_price * copies)


static func interest_for_gold(amount: int) -> int:
	if amount < INTEREST_PER_STACK:
		return 0
	return mini(int(amount / INTEREST_PER_STACK), INTEREST_CAP)
