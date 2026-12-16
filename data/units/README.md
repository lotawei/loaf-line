# 棋子数据

棋子属性、站位偏好、稀有度、技能引用放于此目录（JSON），不写死在模拟逻辑里。

字段：`id` / `name` / `rarity` / `habits` / `preferred_row`（`front`|`mid`|`back`）/ `atk` / `hp` / `skill_id`。

- `rarity`：`common`（常见）/ `uncommon`（少见）/ `rare`（稀有），与策划售价 1 / 2 / 3 对应；本目录只存稀有度，不含商店。
- `preferred_row` 的 `mid` 对应策划表「中」：中排偏衔接与控场。棋盘仍是前 2 后 3，没有第三排；`mid` 只是布阵偏好，测试关把中位棋子放在后排中或相邻衔接格。
- 攻血是策划 1 星起点草案。三星改模不在本批数据范围。

> **当前商店池开 24 只**（`data/roster/pool_24.json`，`RunLoop.lean_unit_ids()` 为唯一白名单）：旧 6 + 处世哲学三批各 6，稀有度 12/8/4。旧 6：`snore_cotton` `possum_flop` `hamster_cheek` `corgi_wiggle` `otter_towel` `sparrow_chorus`；首批：`capybara_drift` `whale_float` `shiba_sigh` `owl_tilt` `fox_envy` `snakehead_guard`；第二批：`beaver_grind` `raccoon_balance` `weasel_karma` `pig_fortune` `dolphin_grace` `mole_blur`；第三批：`squirrel_hoard` `pony_misstep` `ostrich_cover` `badger_grit` `snake_extra` `snail_wait`。下表其余 18 只旧数据没有立绘、不进池，列在 `data/roster/reserve.json`（连同第三批未入池 6 只名单）。

历史 MVP 24 只数据（常见 8、少见 8、稀有 8），名称与数值对齐玩法策划「MVP 棋子表」：

| id | 名字 | 稀有度 | 习性 | 站位 | 1星攻/血 | 技能 |
| --- | --- | --- | --- | --- | --- | --- |
| snore_cotton | 呼噜棉棉 | 常见 | 午睡、毛茸茸 | 前 | 2 / 5 | yawn |
| possum_flop | 负鼠翻车 | 常见 | 装死 | 前 | 2 / 4 | play_dead |
| hamster_cheek | 仓鼠腮帮 | 常见 | 贪吃 | 后 | 2 / 3 | share_treat |
| sheep_cloud | 绵羊云朵 | 常见 | 毛茸茸 | 前 | 1 / 6 | cloud_fleece |
| otter_towel | 水獭毛巾 | 常见 | 湿漉漉 | 前 | 2 / 5 | wet_towel |
| sparrow_chorus | 麻雀合唱 | 常见 | 爱凑热闹 | 后 | 3 / 3 | chorus_distract |
| corgi_wiggle | 柯基摇摇 | 常见 | 毛茸茸、爱凑热闹 | 后 | 2 / 4 | tail_guard |
| frog_raincoat | 青蛙雨衣 | 常见 | 湿漉漉 | 后 | 2 / 4 | raincoat |
| sloth_mochi | 树懒年糕 | 少见 | 午睡 | 前 | 4 / 7 | heavy_yawn |
| redpanda_bamboo | 小熊猫竹筒 | 少见 | 贪吃、午睡 | 中 | 3 / 6 | gnaw_bamboo |
| hedgehog_yarn | 刺猬线团 | 少见 | 毛茸茸 | 中 | 3 / 5 | yarn_tangle |
| duck_boots | 鸭鸭雨靴 | 少见 | 湿漉漉、爱凑热闹 | 中 | 3 / 5 | puddle_stomp |
| meerkat_sentry | 狐獴哨兵 | 少见 | 爱凑热闹 | 后 | 3 / 4 | lookout |
| bunny_slipper | 兔兔拖鞋 | 少见 | 装死、毛茸茸 | 中 | 3 / 5 | slipper_flop |
| pigeon_bread | 鸽子面包 | 少见 | 贪吃、爱凑热闹 | 后 | 2 / 5 | sprinkle_crumbs |
| lizard_sun | 蜥蜴日光 | 少见 | 午睡、湿漉漉 | 前 | 3 / 6 | sunbathe |
| koala_pillow | 考拉抱枕 | 稀有 | 午睡、毛茸茸 | 中 | 3 / 8 | pillow_hug |
| tanuki_teahouse | 狸猫茶屋 | 稀有 | 贪吃、装死 | 前 | 4 / 7 | belly_burp |
| alpaca_scarf | 羊驼围巾 | 稀有 | 毛茸茸、爱凑热闹 | 中 | 3 / 7 | lend_scarf |
| seal_bathtub | 海豹浴缸 | 稀有 | 湿漉漉、午睡 | 前 | 3 / 9 | bathtub_soak |
| penguin_slide | 企鹅滑梯 | 稀有 | 爱凑热闹、湿漉漉 | 中 | 4 / 6 | slide_bump |
| cat_box | 猫猫纸箱 | 稀有 | 装死、午睡 | 后 | 4 / 5 | box_hide |
| panda_dumpling | 熊猫团子 | 稀有 | 贪吃、毛茸茸 | 前 | 4 / 8 | roll_dumpling |
| sugar_glider_mail | 蜜袋鼯邮差 | 稀有 | 爱凑热闹、装死 | 后 | 3 / 5 | deliver_mail |

## 处世哲学首批 6 只（`docs/design/philosophy-skills.md` 第 4 节）

**已进 24 只商店池**（`data/roster/pool_24.json`；敌阵 R4 起混入）。每只 = 1 个新技能 + 1 条哲学羁绊 + 1 条旧习性（`habits` 里旧习性在前，哲学羁绊在后）。

| id | 名字 | 稀有度 | 习性 | 站位 | 1星攻/血 | 技能 |
| --- | --- | --- | --- | --- | --- | --- |
| capybara_drift | 水豚随波 | 少见 | 午睡、天命人 | 后 | 2 / 6 | blend_in |
| whale_float | 鲸鱼浮浮 | 稀有 | 湿漉漉、躺平学 | 前 | 2 / 9 | lay_flat |
| shiba_sigh | 柴犬叹气 | 常见 | 贪吃、躺平学 | 后 | 2 / 5 | learned_helplessness |
| owl_tilt | 猫头鹰歪头 | 稀有 | 午睡、老油条 | 后 | 3 / 5 | fool_immunity |
| fox_envy | 狐狸眼红 | 少见 | 爱凑热闹、老油条 | 后 | 3 / 4 | curse_envy |
| snakehead_guard | 乌鳢护崽 | 常见 | 湿漉漉、天命人 | 前 | 2 / 5 | sacrifice_shield |

## 处世哲学第二批 6 只（`docs/design/philosophy-skills.md` §5.1）

**已进 24 只商店池**（三个新系统按最小可行替代实现）：

| id | 名字 | 稀有度 | 习性 | 站位 | 1星攻/血 | 技能 |
| --- | --- | --- | --- | --- | --- | --- |
| beaver_grind | 河狸卷王 | 少见 | 湿漉漉、老油条 | 前 | 3 / 6 | over_work |
| raccoon_balance | 浣熊端水 | 稀有 | 贪吃、老油条 | 后 | 2 / 6 | link_water |
| weasel_karma | 黄鼠狼讨债 | 少见 | 爱凑热闹、天命人 | 中 | 3 / 5 | karma_debt |
| pig_fortune | 福气猪 | 常见 | 贪吃、天命人 | 前 | 2 / 6 | fortune |
| dolphin_grace | 海豚渡水 | 稀有 | 湿漉漉、躺平学 | 中 | 3 / 8 | enlighten |
| mole_blur | 鼹鼠迷糊 | 常见 | 午睡、躺平学 | 后 | 2 / 4 | blur_counter |

## 处世哲学第三批 6 只（`docs/design/m2-roster-stages-leaders.md` §A.3 #19-24）

**已进 24 只商店池**（24 池 = 12 common / 8 uncommon / 4 rare）；技能全部复用现有原语（第二次出手加伤 / 阵亡反馈加伤 / 埋头不可选 / 残血加伤 / 增伤转犹豫 / 跳拍攒层）：

| id | 名字 | 稀有度 | 习性 | 站位 | 1星攻/血 | 技能 |
| --- | --- | --- | --- | --- | --- | --- |
| squirrel_hoard | 松鼠攒攒 | 少见 | 毛茸茸、老油条 | 中 | 3 / 5 | hoard_charge |
| pony_misstep | 小马失蹄 | 少见 | 爱凑热闹、天命人 | 中 | 3 / 6 | misstep_swing |
| ostrich_cover | 鸵鸟埋头 | 少见 | 装死、躺平学 | 后 | 3 / 5 | head_in_sand |
| badger_grit | 獾獾硬撑 | 少见 | 毛茸茸、天命人 | 前 | 3 / 7 | last_man |
| snake_extra | 画蛇添足 | 常见 | 爱凑热闹、老油条 | 前 | 2 / 5 | extra_step |
| snail_wait | 蜗牛慢慢 | 常见 | 装死、躺平学 | 后 | 2 / 6 | still_counter |
