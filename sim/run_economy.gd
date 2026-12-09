class_name RunEconomy
extends RefCounted

## 跑刀经济常量与公式。数值对齐玩法策划「数值框架 / 一回合怎么走」，禁止自行改数。

const STARTING_GOLD := 10
## 每回合发金：6 金 = 每回合 5~6 个动作（买 4 只 / 买 3 刷新 1 / 存钱吃息）。
## 旧版曾发 12 金，结果「一回合买光货架」变成无脑最优解，没有取舍，已弃用。
const GOLD_PER_ROUND := 6
## 每场胜利额外奖励 2 金：滚一点雪球，但不足以让人躺着赢
const GOLD_PER_WIN := 2
const INTEREST_PER_STACK := 5
const INTEREST_CAP := 5
const REROLL_COST := 1
const SELL_REFUND := 1
const STARTING_HEARTS := 6
const WINS_TO_CLEAR := 8
const SHOP_SLOT_COUNT := 5
## 备战席 8 格：攒 3★ 要同时持有 2 个 2★ + 第三只，6 格必爆
const BENCH_SLOT_COUNT := 8

const _RARITY_PRICE := {"common": 1, "uncommon": 2, "rare": 3}


static func price_for_rarity(rarity: String) -> int:
	return int(_RARITY_PRICE.get(rarity, 1))


## 出售退款：卖价必须低于「重新攒一张」的成本，否则就是零成本试错。
## 1★ 原价回收、2★ 只回 2 个本体价、3★ 回 4 个本体价（合出用 3/9 个）。
static func sell_refund(base_price: int, star: int) -> int:
	var copies := 1
	match clampi(star, 1, 3):
		2:
			copies = 2
		3:
			copies = 4
	return maxi(1, base_price * copies)


static func interest_for_gold(amount: int) -> int:
	if amount < INTEREST_PER_STACK:
		return 0
	return mini(int(amount / INTEREST_PER_STACK), INTEREST_CAP)
