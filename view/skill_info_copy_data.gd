class_name SkillInfoCopyData
extends RefCounted

## 从 view/skill_info_copy.gd 拆出的静态表常量（纯数据，不反向引用 SkillInfoCopy）。
## SkillInfoCopy 保留同名常量别名（LEAN_SKILL / ITEM_SUMMARY_COPY / TRIGGER_KEY），外部读法不变。

## 六只商店棋子技能正文（对齐 prototype 04-six-units-copy-sheet，麻雀按代码写必定打空）
## 旧 6 与处世哲学 18 只的 3★ 改模均已落 data/skills/*.json 的 by_star；build() 仍按 by_star
## 有无自动补「（3★ 升级待实装）」前缀，作为新增角色漏写改模时的兜底。
const LEAN_SKILL := {
	"snore_cotton":
	{
		"trigger": "普攻之后",
		"body": "普攻之后打个哈欠，让对面同列前排的一只犯困 1 拍：它下一拍跳过行动。",
		"star3": "哈欠传给对面前排整排；自己获得 1 点护盾。",
	},
	"possum_flop":
	{
		"trigger": "第一次要倒下时",
		"body": "第一次生命归零时翻肚皮装死 1 拍，期间不能被选为目标；之后带 1 点生命爬起来。每场一次。",
		"star3": "装死期间对面打空，就立刻爬起来，打空的那只犹豫 1 拍。",
	},
	"hamster_cheek":
	{
		"trigger": "开场，或队友掉血时",
		"body": "开场，以及队友掉血时，给己方生命最低的一只治疗 1（可以是自己）。",
		"star3": "改给生命最低的两只队友各治疗 1，自己也回 1。",
	},
	"corgi_wiggle":
	{
		"trigger": "己方前排被打中时",
		"body": "己方前排被打中时摇尾巴，把这次伤害的一半吸到自己身上，前排只承受剩下的一半。",
		"star3": "同时照顾两只前排，并把吸来伤害的 25% 甩回攻击者。",
	},
	"otter_towel":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "轮到自己出手时甩湿毛巾，对对面前排一只造成等于自身攻击的伤害，并在那里留下水洼。当前伤害 {atk}。",
		"star3": "毛巾来回甩两次（两次都按自身攻击），再给自己减伤 1，持续 1 拍。",
	},
	"sparrow_chorus":
	{
		"trigger": "普攻之后",
		"body": "普攻之后唱歌，让刚打中的那只易空 1 拍：它下一次出手必定打空。",
		"star3": "变成三重唱，让对面前排整排易空 1 拍。",
	},
	## 处世哲学首批 6 只（docs/design/philosophy-skills.md 第 4 节）：规则正文一律拍子制。
	## 3★ 升星改模文案与 data/skills/*.json 的 by_star["3"] 同步。
	"capybara_drift":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "攻击改成全场存活平均值（向下取整，至少 1），进入 2 拍「和光同尘」：不可被单体选中，横排与全体仍能命中；只剩自己时 +1 护盾。",
		"star3": "「和光同尘」延长到 3 拍，平均后再给自己 +1 护盾。",
	},
	"whale_float":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "往软垫上一躺，进入 2 拍「无为而治」：每次轮到自己跳过行动，本拍受伤 −1，并给相邻存活友军各 +1 护盾。",
		"star3": "躺平时相邻友军每拍 +2 护盾，自己额外 +1 护盾。",
	},
	"shiba_sigh":
	{
		"trigger": "被动（对面连续打不赢时）",
		"body": "对面连续 3 次出手没打倒任何一只，就让发起第 3 次出手的那只犹豫 1 拍：下一拍跳过行动。",
		"star3": "对面连续 2 次没打倒人就叹气，让出手的那只犹豫 1 拍。",
	},
	"owl_tilt":
	{
		"trigger": "被动",
		"body": "看着什么都懂，打起来全凭缘分：不吃犯困、犹豫、被诱导、易空；普攻目标按固定散列在敌方存活里挑，不连着两拍打同一只。",
		"star3": "「随缘一打」照旧覆盖敌方全场，被控仍免疫，开场顺手获得 1 点护盾。",
	},
	"fox_envy":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "盯上对面带饰品的敌人（没有就挑攻击最高），挂 3 拍「德不配位」：每次行动先掉最大生命 6%（无饰品 4%）的血，第 2 次行动跳过 1 拍。",
		"star3": "「德不配位」延长到 4 个目标行动，第 2、4 次各跳过 1 拍。",
	},
	"snakehead_guard":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "抽最近友军当前生命的 30%（向下取整，至少 1 点，且友军至少留 1 血），换成等量护盾再 +1；没有友军或友军残血时改为自己 +1 护盾。",
		"star3": "抽血上调到 35%，护盾额外 +2。",
	},
	## 处世哲学第二批 6 只（docs/design/philosophy-skills.md §5.1）：三个新系统先按最小可行替代（拍子制）。
	"beaver_grind":
	{
		"trigger": "被动（全场记账）",
		"body":
		"全场累计输出与承伤：存活至少 2 只时，输出唯一最高的那只造成伤害 ×0.7，承伤唯一最高的那只受到的伤害 ×1.3（向上取整）；并列第一不罚，开局第 1 拍不判定。",
		"star3": "「过犹不及」的输出 / 承伤修正改为 ×0.6 / ×1.4。",
	},
	"raccoon_balance":
	{
		"trigger": "开场时",
		"body": "开场链接己方生命最高与最低的两只不同单位：受到伤害 50/50 平摊（主目标向上取整），接受治疗也 50/50 平分；任一方阵亡、装死或藏起后链接永久断开。",
		"star3": "链接双方开场各 +1 护盾，平摊的两半都向上取整。",
	},
	"weasel_karma":
	{
		"trigger": "被动（第 4 拍结账）",
		"body":
		"前 3 拍每次受伤都记下原始伤害为「债」；第 4 拍向敌方攻击最高的一只讨还债 ×1.2 的真伤（至少 1，最多不超过目标最大生命的一半，无视护盾减伤）。每场一次。",
		"star3": "讨债倍率提高到 1.5，上限放宽到目标最大生命的 70%。",
	},
	"pig_fortune":
	{
		"trigger": "被动（受到重击时）",
		"body":
		"单次原始伤害达到自身最大生命 40%（且至少 2 点）算重击，福祸交替：第 1 次重击先给自己 +2 倍伤害的护盾再挨打；第 2 次重击本次伤害 +50%（向上取整）。",
		"star3": "重击门槛降到最大生命 30%，福的护盾提高到 3 倍伤害。",
	},
	"dolphin_grace":
	{
		"trigger": "被动（队友倒下过半时）",
		"body":
		"己方存活不超过上阵数一半（上阵至少 2 只）时悟道一次：回满血并进入 2 拍「上善若水」，期间不可被单体选中；2 拍结束对敌方前排两格各造成 1 点真伤并自回 1 血。",
		"star3": "「上善若水」结束时改为前排各 2 点真伤，自回 2 血。",
	},
	"mole_blur":
	{
		"trigger": "被动",
		"body": "每 5 次被单体打中，第 2、第 4 次必定闪过（不掉血不掉盾）；每 5 次普攻，第 2、第 4 次必定打偏（消耗行动）。群攻、真伤与主动技能不在此列。",
		"star3": "闪避与打偏改为每 5 次取 3 次（第 1、3、5 次）。",
	},
	## 处世哲学第三批 6 只（docs/design/m2-roster-stages-leaders.md §A.3 #19-24）：拍子制规则正文。
	"squirrel_hoard":
	{
		"trigger": "被动（攒行动）",
		"body": "每完成 3 次行动攒 1 层，第 4 次出手的普攻多打 2 点伤害，然后重新攒起。",
		"star3": "每完成 2 次行动就攒满 1 层，第 3 次出手的普攻多打 3 点伤害。",
	},
	"pony_misstep":
	{
		"trigger": "被动（己方单位阵亡时）",
		"body": "己方每次有单位阵亡，自己下次普攻多打 1 点伤害（可叠加，一次攻击后清空）。",
		"star3": "每次己方阵亡，下次普攻多打 2 点伤害。",
	},
	"ostrich_cover":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "先把头埋进沙里 1 拍：期间不可被单体选中（横排与全体仍能命中）；下一拍解除埋头，攻击对面前排并多打 2 点伤害。",
		"star3": "埋头时额外获得 1 点护盾，下一拍攻击多打 3 点伤害。",
	},
	"badger_grit":
	{
		"trigger": "被动（残血时）",
		"body": "生命不超过最大生命的三分之一时，普攻多打 1 点伤害。",
		"star3": "生命不超过最大生命的一半时，普攻多打 2 点伤害。",
	},
	"snake_extra":
	{
		"trigger": "轮到自己出手时（代替普攻）",
		"body": "对对面前排造成自身攻击 +1 的伤害，但自己下一拍犹豫 1 拍：直接跳过行动。",
		"star3": "多打的伤害提高到 +2，仍只犹豫 1 拍。",
	},
	"snail_wait":
	{
		"trigger": "被动（跳过行动时）",
		"body": "每跳过 1 拍攒 1 层，下次普攻每层多打 1 点伤害，最多攒 2 层，攻击后清空。",
		"star3": "最多攒 3 层。",
	},
}

## 饰品数据 summary 里的代码词换成玩家能看懂的中文；数据文件本身不改。
const ITEM_SUMMARY_COPY := {
	"bow": "摇尾巴多吸一次（同一击再按一半吸一轮）。柯基摇摇。",
}

## 触发枚举 → 界面文案 key（zh_CN 值逐字不变；缺条目回退原 trigger id）。
const TRIGGER_KEY := {
	"after_basic_attack": "enum.trigger.after_basic_attack",
	"on_lethal": "enum.trigger.on_lethal",
	"on_battle_start_or_ally_hurt": "enum.trigger.on_battle_start_or_ally_hurt",
	"on_front_ally_hit": "enum.trigger.on_front_ally_hit",
	"as_action": "enum.trigger.as_action",
	"on_battle_start": "enum.trigger.on_battle_start",
	"before_basic_attack": "enum.trigger.before_basic_attack",
	"on_ally_faint": "enum.trigger.on_ally_faint",
	"on_hit": "enum.trigger.on_hit",
	"passive": "enum.trigger.passive",
	"on_hit_taken": "enum.trigger.on_hit_taken",
}
