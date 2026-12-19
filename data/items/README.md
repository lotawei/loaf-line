# 饰品 / 零食

本目录放本局商店可用的零食与饰品。规则由 `sim/item_catalog.gd` 与 `sim/run_memory.gd` 解释。

- 每只棋最多带 1 件；2 合 1 继承 1 件，多余回备战席。
- 价格统一 2 金（沿用小鱼干 / 旧纸箱）。
- `old_box` 旧纸箱仅「纸箱到货」接受后出现；开场躲 1 拍（不可被选为目标 + 少动一拍），现身不扑击
  （`_enter_hide(1, false)`，对齐道具文案）；其余已实现饰品可在普通货架约 15% 槽位出现。
- 图标为程序化占位（暖垫 16 + `#3B2A28` 描边），不是美术定稿。

| id | 名 | kind |
| --- | --- | --- |
| dried_fish | 小鱼干 | snack |
| old_box | 旧纸箱 | trinket |
| yarn_ball | 毛线球 | trinket |
| warm_pad | 暖垫 | trinket |
| mini_boots | 迷你雨靴 | trinket |
| bandage | 创可贴 | trinket |
| bell_collar | 铃铛项圈 | trinket |
| small_quilt | 小被子 | trinket |
| lemon_slice | 柠檬片 | trinket |
| bow | 蝴蝶结 | trinket |
| park_bench | 公园长椅 | trinket |
| morning_fan | 晨练扇 | trinket |

- M2.5 共 12 件（1 零食 + 11 饰品）；每件都写 benefit + cost（暖垫与小零食只有收益，cost 为空串）。
- 午睡公园 × 处世哲学新增两件：`park_bench` 公园长椅（给相邻友军各回 1 血 / 自己开场少 1 血）、
  `morning_fan` 晨练扇（下次攻击 +1 伤 / 开场先犯困 1 拍）。两件都进普通货架池。
