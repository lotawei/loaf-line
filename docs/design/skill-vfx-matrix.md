# 技能元素特效矩阵 · 24 只池内棋子的「元素家族 + 签名」配方

> 范围：`data/skills/*.json` 的 `vfx` 字段 → `data/vfx/skill_<skill_id>.json`（24 份独立配方）→ `VfxLibrary.IDS` 注册。
> 7 个元素家族（火 / 冰 / 水 / 烟 / 雾 / 毒 / 眩晕）每种 ≥2，其余 4 只走非元素 / 混合家族；每份配方 ≥2 种不同 `kind`（不是换色同一种光）。
> 配色取该只棋子 `art/units_flat/parts.json` → `palette` 的 main / 代表色（毛巾青、盆蓝、荷粉、鲸蓝、黏液绿、炉橙、福金、砖红、青白、玉青、暖灰、沙棕、褐雾、冷青、奶油、金橙、酸黄绿、洋红、紫、柠檬绿、珊瑚橙、鱼金、硬币金……）。
> 旧 `wet_slash / yawn_puff / heal_share / …` 配方文件保留（`test_vfx_hit_chain` / `test_vfx_elements` 仍读旧文件），但不再入 `VfxLibrary.IDS`（无人引用的 id 会被 `test_vfx_library` 判死代码）。

## 1. 家族分布

| 家族 | 数量 | 技能（unit_id） | 家族共同语言 | 家族内靠什么分开 |
| --- | --- | --- | --- | --- |
| 水 WATER | 5 | wet_towel / link_water / enlighten / lay_flat / still_counter | 压扁椭圆水波、水滴/水珠、蓝青配色 | 刀弧只扫到 56% + 水花 + 低涟漪 / 双宽波平摊 / 荷粉光点 / 鲸蓝下陷池+大泡 / 黏液亮绿大泡+紧密四环 |
| 火 FIRE | 3 | over_work / fortune / last_man | 向上升腾的叶形火舌（lobes≤2，分股不糊成火幕，0ms 起跑）+ 火星 | 两股左右分开炉火 / 金福火+朱红副舌+福符 / 楔形火刺爆裂（提橙）+矮砖红舌 |
| 冰 ICE | 2 | fool_immunity / sacrifice_shield | 硬切面冰晶 + 贴地霜环 + 冷光 | 飞散冰晶为主（深青蓝 #2E8FA8 轮廓 + 亮芯） / 玉青冰穹盾为主（#6FD8C0，更绿更沉） |
| 烟 SMOKE | 3 | learned_helplessness / misstep_swing / blur_counter | 多瓣软烟团（mix，上亮下暗），不遮脸 | 冷灰叹气烟柱（drift -16 上升） / 暖深棕贴地扬尘 + 云团 + 尘环 + 斜向绊倒弧 / 冷灰蓝烟团 + 下巴墨雾 + 绕头迷糊环 |
| 雾 MIST | 2 | blend_in / head_in_sand | 冷青白/暖沙宽扁薄雾横带（flatten ≤0.28，drift ±22 收进格子） | 冷青水汽双带 + 随波水纹 + 暖光尘 / 亮沙带 + 深沙底 + 沙堆云（压到脚下/身后） |
| 毒 POISON | 3 | curse_envy / karma_debt / extra_step | 亮黄绿毒雾 + 亮气泡 + 深绿/深紫暗底池 | 洋红+酸绿双雾+紫红折线 / 酸绿雾+紫色轮回菱形标 / 深紫底柠黄高光大泡 + 毒液滴 + 深紫/墨绿双池（无雾） |
| 眩晕 STUN | 2 | chorus_distract / yawn | 金黄五角星（深金边 + 琥珀芯，无白芯）绕头顶椭圆轨道 | 音符在出手者头顶 + 两圈快星 / 暖棉气云在出手者 + 奶油薄雾 + 单圈慢星 1.9 圈 |
| 混合 MIXED | 4 | play_dead / tail_guard / share_treat / hoard_charge | 非元素语义图元（池 / 穹顶+半环 / 加号 / 金币环） | 脚下粉橘池 + 躺平烟尘 + 小星星 / 珊瑚橙盾穹 + 两道摇尾半环 / 鱼金加号 + 水光滴 / 四圈金币环 + 金池 + 硬币光屑 |

## 2. 24 只技能矩阵

`层` = 配方里的 `kind` 顺序（第一项是主形态）；`配色` = 配方主色（取自该只 palette）；`锚点` = `start`（出手者）/ `hit`（受击者或自身中心），定向技能（湿毛巾 / 打哈欠 / 合唱干扰）另有 `start` 层标「谁在施法」。

| # | skill_id | 单位 / 技能名 | 家族 | 配色（主 / 芯） | 组成层（kind） | 锚点 | 时长 | 为什么和别只不像 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | wet_towel | 水獭毛巾 / 湿毛巾 | 水 | 毛巾青 `#5FBEB2`→水花 `#2FA6C2` / `#EAFBF6` | blade, splash, droplet, ripple | start+hit | 720 | 唯一有水弧刀身（毛巾甩出，只扫到 56% 不压脸）+ 低位水花/水滴 + 贴地小涟漪 |
| 2 | link_water | 浣熊端水 / 端水大师 | 水 | 盆蓝 `#2588C8` + 水青 `#4F9ED6` / `#E0F8FF` | ripple, ripple, droplet | hit | 780 | 两条宽幅平摊水波错拍外扩（无池、无泡），水珠向两侧平摊 = 端平一碗水 |
| 3 | enlighten | 海豚渡水 / 上善若水 | 水 | 水青 `#2A96CC` + 荷粉 `#F58AAE` / `#E8FAFF` | ripple, pool, mote, droplet | hit | 720 | 水家族唯一带荷粉光点上浮（光玲）与柔光池的「荷池」组合 |
| 4 | lay_flat | 鲸鱼浮浮 / 无为而治 | 水 | 鲸蓝 `#5F8CC8` / `#2F72B4` / `#EAF4FF` | pool, ripple, bubble | hit | 720 | 光池压底 + flatten 0.24 超扁低速波纹 + 大颗慢水泡（鲸喷气）；最「沉」的一只 |
| 5 | still_counter | 蜗牛慢慢 / 以静制动 | 水 | 黏液绿 `#B8EE5C` + 青 `#3FA894` / `#FBFFE0` | bubble, ripple, droplet | hit | 700 | 黏液亮绿大泡为主 + flatten 0.44 四圈紧密同心环；唯一偏黄绿的水 |
| 6 | over_work | 河狸卷王 / 过犹不及 | 火 | 砖橙 `#E2562A` + 炉橙 `#F28A2E` / `#FFD98A` | flame, flame, ember, flash | hit | 740 | 两股左右分开的炉火（左 [-30,28]、右 [30,30]，lobes 1，0ms 起，不压脸）+ 9 颗密集火星，最「旺」 |
| 7 | fortune | 福气猪 / 福祸相依 | 火 | 福金 `#FFA83C` + 朱红 `#E8623A` / `#FFF2B0` | flash, flame, flame, ember, mark | hit | 740 | 金 / 朱双色火（金火 [0,28] 居胸、朱红副舌 [22,32]，均 0ms 起）+ 头顶「福」字菱形 mark + 金色光环闪；唯一带 mark 的火 |
| 8 | last_man | 獾獾硬撑 / 破罐破摔 | 火 | 砖红 `#FF5A22` / `#FFB45E` | wedge, flash, flame, ember | hit | 700 | 楔形火刺爆裂（wedge 6 瓣，提橙加厚）打头 + 矮壮单舌火（rise 70，0ms 起）；最「炸」的一只 |
| 9 | fool_immunity | 猫头鹰歪头 / 大智若愚 | 冰 | 深青蓝 `#2E8FA8` / `#E8FBFF` | flash, shard, frost_ring, ember | hit | 720 | 飞散冰晶为主（10 块深青蓝硬切面 + 亮芯，spread 44）+ 深青蓝霜环 + 低白中心闪；冰家族最「冷硬」 |
| 10 | sacrifice_shield | 乌鳢护崽 / 知行合一 | 冰 | 玉青 `#6FD8C0` / `#EAFEF8` | dome, frost_ring, shard, flash | hit | 700 | 玉青冰穹盾为主（罩住）+ 宽霜环 + 少量大鳞片；比歪头更绿更沉，唯一有 dome 的冰 |
| 11 | learned_helplessness | 柴犬叹气 / 习得性无助 | 烟 | 暖灰 `#A2958A` + 深灰 `#8E8378` / `#E8DCCB` | smoke, smoke, ember | hit | 820 | 两层冷灰叹气烟柱（drift -18 上升，rise 88）+ 灰色灰烬；最「高」的烟 |
| 12 | misstep_swing | 小马失蹄 / 塞翁失马 | 烟 | 暖深棕 `#8A5E2E` + 金尘 `#DFAE66` / `#F0D296` | smoke, cloud, ripple, ring | hit | 660 | 暖深棕贴地扬尘 + 右后腾空金尘团 + 深棕尘环 + 斜向绊倒弧（ring）；烟家族唯一有三层尘 + 弧 |
| 13 | blur_counter | 鼹鼠迷糊 / 难得糊涂 | 烟 | 冷灰蓝 `#A8BAC8` + 浅墨雾 `#B4C9D8` / `#EAF3FA` | smoke, mist, ring, ember | hit | 720 | 冷灰蓝贴肩烟团（不盖眼镜）+ 下巴墨雾带 + 绕头冷色迷糊环 + 头顶星点；烟里唯一带环 |
| 14 | blend_in | 水豚随波 / 和光同尘 | 雾 | 冷青 `#7FD6D6` + `#6AC8CE` / `#E8FCFB` | mist, mist, ripple, mote | hit | 850 | 两层冷青白宽扁薄雾对向飘移（flatten 0.28，drift ±22、半径 34/32 收进格子）+ 低位随波水纹 + 暖光尘 |
| 15 | head_in_sand | 鸵鸟埋头 / 掩耳盗铃 | 雾 | 亮沙 `#D9AE5A` + 深沙 `#A67B3A` / `#FCE9BC` | mist, smoke, cloud | hit | 760 | 亮沙尘雾带 + 深沙底烟团 + 沙堆云团（整体 y ≥ 40 压到脚下/身后，留出头/颈轮廓）；雾家族里唯一暖沙色 |
| 16 | chorus_distract | 麻雀合唱 / 合唱干扰 | 眩晕 | 麻雀橙 `#F0913F` + 金 `#FFC42E` / `#FFE066` | note, dizzy, dizzy, ember | start+hit | 840 | 出手者头顶音符 + 两圈快转金星（1.6/1.3 圈）+ 金屑；星圈更密、更小 |
| 17 | yawn | 呼噜棉棉 / 打哈欠 | 眩晕 | 奶油 `#F7D9A8` + 金 `#FFC93E` / `#FFE58A` | cloud, mist, dizzy, ember | start+hit | 820 | 出手者暖棉气云 + 目标头顶奶油薄雾 + 单圈慢转大金星（1.9 圈）+ 困倦金屑 |
| 18 | curse_envy | 狐狸眼红 / 德不配位 | 毒 | 洋红 `#B93F8E` + 酸绿 `#CFF52A` / `#EAFF3A` | miasma, miasma, bolt, bubble, pool | hit | 780 | 洋红 + 酸绿双毒雾 + 紫红折线诅咒 + 亮气泡 + 深紫暗底池；毒家族唯一有 bolt |
| 19 | karma_debt | 黄鼠狼讨债 / 天道好轮回 | 毒 | 酸绿 `#D8F52A` + 紫标 `#9A6CC8` / `#F8FF9A` | miasma, mark, bubble, pool | hit | 720 | 酸黄绿毒雾 + 头顶紫色轮回菱形 mark + 气泡 + 墨绿暗池；唯一带 mark 的毒 |
| 20 | extra_step | 画蛇添足 / 画蛇添足 | 毒 | 深紫 `#6A2F8E` + 柠黄 `#ECFF5A` / `#3A1F52` | bubble, droplet, pool, pool | hit | 680 | 深紫底 + 柠黄高光大泡（从头顶升起不盖眼）+ 毒液滴 + 深紫/墨绿双池（**不带 miasma**），和蛇身绿拉开 |
| 21 | play_dead | 负鼠翻车 / 翻肚皮装死 | 混合 | 粉橘 `#EE8C6E` + 深暖褐 `#9A866C` / `#FFD8BE` | pool, smoke, ember | hit | 680 | 脚下粉橘光池（中心芯 alpha 0.10 不发白）+ 贴地躺平烟尘 + 上方桃橘小星星；唯一以 pool 打头 |
| 22 | tail_guard | 柯基摇摇 / 摇尾巴吸伤 | 混合 | 珊瑚橙 `#FF9A4A` + 摇尾环 `#FFB050` / `#FFE0B0` | dome, ring, ring, ember, flash | hit | 640 | 珊瑚橙盾穹 + 两道错拍半环（260°/220° = 尾扫两次）+ 星屑 |
| 23 | share_treat | 仓鼠腮帮 / 分小鱼干 | 混合 | 鱼金 `#FFC24E` + 奶油 `#FFD88A` / `#FFF6D0` | plus, plus, flash, droplet | hit | 720 | 两层暖黄加号上浮（半径 12→8.5，比旧加号大一倍）+ 暖光晕 + 鱼干金屑水光滴 |
| 24 | hoard_charge | 松鼠攒攒 / 厚积薄发 | 混合 | 硬币金 `#F2C44A` / `#FFF6C8` | ripple, pool, ember | hit | 700 | 四圈金币环（flatten 0.38）+ 金币金池 + 12 颗硬币光屑；和水的区别是没有一滴水、纯金 |

## 3. 同家族内最相近的三对（vision 复核后按差异点收敛）

| 对 | 像在哪 | 差异点（已落到配方） |
| --- | --- | --- |
| 乌鳢护崽 `sacrifice_shield` ↔ 猫头鹰歪头 `fool_immunity` | 都是青白冷色 + 霜环 + 碎冰 | 护崽是**玉青穹盾**（dome 打头、色 #6FD8C0、shard 只有 7 块）；歪头是**飞散硬切面冰晶**（10 块、spread 62、色 #45CFEA 偏高亮青白）且没有 dome |
| 呼噜棉棉 `yawn` ↔ 麻雀合唱 `chorus_distract` | 都是一圈金星绕头顶 | 合唱在**出手者头顶加音符**、两圈小快星（1.6/1.3 圈 + 4 星）；哈欠是**单圈大慢星 1.9 圈** + 出手者暖棉气云 + 目标奶油薄雾（星心更偏琥珀） |
| 鲸鱼浮浮 `lay_flat` ↔ 海豚渡水 `enlighten` | 都是蓝色海兽 + 水波 + 泡/光点 | 浮浮是**鲸蓝光池 + flatten 0.24 超扁波 + 大颗慢气泡**（无水珠、无粉）；渡水是**荷粉光点上浮 + 水珠 + 柔光池**，唯一带粉色 |

其次接近：柴犬叹气 ↔ 鼹鼠迷糊（烟，冷灰高升 vs 冷灰蓝贴肩烟 + 下巴墨雾 + 迷糊环）、黄鼠狼讨债 ↔ 画蛇添足（毒，酸绿雾+紫标 vs 深紫柠黄大泡 + 双池不带雾）、河狸卷王 ↔ 福气猪（火，左右两股砖橙炉火 vs 金朱双色火 + 福符 + 金环闪）。

## 4. 调色微调（`elem_*.json` + `vfx_shapes.gd`）

vision 首轮指出的问题 → 改动（全部保持无描边、不改 kind 骨架）：

| 元素 | 问题 | 改动 |
| --- | --- | --- |
| 烟 | 偏白、遮脸 | 三层改暖灰/中灰（`#B2A79B / #9C9187 / #C2B8AC`，芯 `#DDD3C6`），alpha 0.72/0.52/0.46 → 0.54/0.44/0.36，三层错开到侧上方（offset x +16/-18/+18，rise 96/84/88）；`_puff` 底团 `darkened(0.16)→0.26`、底团 alpha 0.34→0.46、高光 0.55→0.68（上亮下暗拉大） |
| 雾 | 像脏白雾、对比不足 | 三层改冷青白（`#B4E2E2 / #9ED6D8 / #C2EAE8`，芯 `#E8FAF9…`），alpha 0.68/0.56/0.50 → 0.72/0.62/0.54，core_alpha 0.55/0.50/0.45 → 0.62/0.56/0.50 |
| 毒 | 绿底偏弱 | 毒雾亮黄绿 `#C6D92E→#D7F52A`、芯 `#F4FF8E`、alpha .66→.72；暗雾 `#7A3F9E→#4E2470`；气泡 `#E6F56A→#EAFF4E`；池 `#6F8A24→#2C4A1A` 并**新增深紫池层** `#3A1F52`；`draw_bubble` 内胆 `darkened(0.32)→0.42`、alpha 0.34→0.44，并加上缘高光边（左上 90° 弧亮线） |
| 眩晕 | 星心过曝白 | 星面 `#FFD34D→#FFB82E`、芯 `#FFF7CC→#FFDC5E`、alpha .78→.72、glow .22→.16、core_alpha .9→.68；第二圈/金屑/闪光同步降白；`draw_dizzy` 在星体后加一层**深金边**（`darkened(0.34)`，半径 ×1.18），内芯缩到 0.56×、十字微光降为 0.3 |
| 冰 | 与水太像 | 冰晶 `#2FBDE6→#5FE0F2`、霜环 `#4FD0EC→#8FE8F6`、闪光 `#7FD6E8→#9FEAF5`、冰尘 `#EAFEFF`（更青白更亮）；`draw_shard` 暗切面 `darkened(0.08)→0.20`、亮切面 lerp 0.55→0.62（硬切面明暗） |
| 水 | 与冰太像 | 水波 `#1E96CC→#1E7FC8`、副波 `#5BC8E8→#3FA6DC`、水花 `#1E9AD6→#1B84C8`、水滴 `#4FC0E8→#35A8DC`、芯去掉纯白改浅蓝（`#BFEFFF / #D6F2FF / #E8FBFF`）→ 更深更蓝青、更圆润 |

对比证据：旧图 `/Users/work/loaf-line-artifacts/vfx-elements/sheet_small.png`，调色后 `/Users/work/loaf-line-artifacts/vfx-elements-tuned/sheet_small.png`（同脚本同参数重拍；逐元素对比条 `strip_elem_*.png`）。vision 复核调色后：雾/毒/冰水分离/眩晕达标，烟「暖灰、上亮下暗、眼鼻嘴不再被遮」（仅 320ms 擦到胡须外缘）。

## 5. 3★ 机制告诉叠加

- `SkillVfxTells.TELLS` 保留 8 条；**只有 `wet_towel` 的 `dual_arc` 改了语义**：以前是 `override_vfx()` 把主特效整体换成 `dual_slash`（会顶掉新水弧），现在主特效仍是 `skill_wet_towel`，3★ 由 `append_cmds` 额外叠一道 `dual_slash`（第二刀）+ 目标格高亮，`override_vfx()` 一律返回空串。
- 其它 3★ tell 与新主特效叠加：`yawn` / `chorus_distract` 追加 `tell_row_pool`（一排软光池，与新晕星/薄雾不撞）；`lay_flat` / `share_treat` 追加 `tell_adj_link`（邻格连线）；`sacrifice_shield` / `tail_guard` 追加 `shield_stack`（再叠一层盾，与冰穹/珊瑚盾同语义）；`link_water` 追加 `link_beam`（邻格水线）。
- 强度档：每份新配方都带 `tier_scale.tier3`（count 1.5 / size 1.32 / duration 1.16 / alpha 1.06），叠加全局 `tiers.json`（3★ 多一层余韵、时长 ×1.15 → 实际 1.16×）；1★<2★<3★ 时长与层数在 `test_skill_vfx_matrix` 里逐只断言。

## 6. 契约与测试

- `tests/unit/test_skill_vfx_matrix.gd`：池内 24 只都有 `skill_<skill_id>` 且文件存在、24 个 id 互不重复；7 元素家族各 ≥2；每份 ≥2 种 kind（且 ≥3 层）；每层有 hex 色盘 + 合法 anchor（定向技能必须同时有 start & hit 层，自身技能全 hit）；总时长 550~1100ms、单层 life 20~800ms、`alpha_from ≤ MAX_PEAK_ALPHA`；impact 全零（不顿帧/不压扁/不震屏、不接管受击反馈）；暂停冻结 + 同 progress 重画一致；1★<2★<3★ 时长/层数/半径，3★ 峰值 alpha 仍不超上限。
- 同步的旧测试：`test_vfx_library`（`EXTRA_VFX` 去掉 `yawn_puff`、`TELL_OR_OVERRIDE_VFX` 去掉 `yawn_wave`；yawn/play_dead 断言改新 id）、`test_vfx_recipe` / `test_vfx_recipe_pack` / `test_skill_star_tiers`（yawn_puff → skill_yawn、tier3 count_mult 1.55 → 1.5）、`test_skill_vfx_layered`（wet_towel 3★ 改为「叠第二刀不换主特效」；家族语义映射改新 id）、`test_vfx_targeting`（湿毛巾落点偏移改读自己的配方）。

## 7. 抽帧证据（复现）

```bash
# 24 只技能：峰值 180ms + 余韵 450ms（+ 每只基线 0ms 给 metrics 做像素差）
godot --path . -s scripts/capture_skill_vfx_grid.gd -- --out=/Users/work/loaf-line-artifacts/skill-vfx-elements
python3 scripts/skill_vfx_grid_sheet.py --dir=/Users/work/loaf-line-artifacts/skill-vfx-elements
# 元素演示调色后对比（同 capture_vfx_elements.gd / vfx_elements_sheet.py）
godot --path . -s scripts/capture_vfx_elements.gd -- --out=/Users/work/loaf-line-artifacts/vfx-elements-tuned
python3 scripts/vfx_elements_sheet.py --dir=/Users/work/loaf-line-artifacts/vfx-elements-tuned
```

产物：`grid_24_peak.png`、`grid_24_two_frames.png`、`family_{water,fire,ice,smoke,mist,poison,stun,mixed}.png`、`skill_vfx_preview.gif`、`metrics.json`（每只 180/450ms 相对基线的 changed_px / white_frac）。

24 格 180ms 改动像素 1634~5571 px（占 280² 的 2.1%~7.1%），450ms 1190~6095 px，没有空白格；white_frac 最高 0.31（柯基 0.31 / 獾獾 0.24，白毛棋子本身接近白、加色后会过阈值；其余 ≤0.13）。
（v2 弱项精修后重测；旧值 1972~5753 / 1190~8796 见 git 历史。）

## 8. 弱项精修（v2：8 项反馈 + 调试页越界 + 火家族早显）

首轮 24 格峰值图（`skill-vfx-elements/grid_24_peak.png`）vision + 反馈确认的弱项，全部只改配方 JSON（`data/vfx/skill_*.json`），kind 骨架不变（新增 `ring` 复用 = 绊倒弧 / 迷糊环；`wet_towel` 补回 `ripple`；`extra_step` 补第二层 `pool`）：

| # | 技能 | 弱项 | 改法（数据） |
| --- | --- | --- | --- |
| 1 | play_dead | 角色小 + 灰粉白亮团融在一起，翻肚姿态读不出 | pool `[0,46]`（r 18→40，alpha .46，core_alpha .10，色 `#EE8C6E`）；smoke 降成贴地躺平烟尘 `[0,48]`（深暖褐 `#9A866C`，rise 10，spread 20）；ember 改成上方 5 枚小星星 `[-6,-14]`（`#FF9E78`，rise 22）。中心不再发白 |
| 2 | head_in_sand | 沙雾把整只埋没像土堆 | 三层整体下压到脚下/身后：mist `[4,46]`（r 18→30，drift 16，亮沙 `#D9AE5A`）、smoke `[8,40]`（深沙底 `#A67B3A`，r 12→24）、cloud `[18,46]`（沙堆 `#C99C50`，r 12→24）；头/颈区（y +6~+30）留空 |
| 3 | blur_counter | 灰褐鼹鼠 + 灰烟低对比、脸糊 | smoke/mist/ring 全改冷灰蓝（`#A8BAC8 / #B4C9D8 / #9FC8E8`，蓝 > 红）；smoke 挪到肩 `[0,12]`、mist 压到下巴 `[4,14]`（drift 22）；新增 `ring` 绕头迷糊环（span 300，offset `[0,-18]`，r 24→30）；ember 冷星点 `[0,-14]` |
| 4 | misstep_swing | 米色小马 + 浅烟整体淡软 | 尘土改暖深棕（smoke `#8A5E2E` / core 金尘 `#DFAE66`，r 12→28，drift 14），cloud 变右后腾空金尘团 `[24,6]`（`#B5823E`），ripple 深棕尘环 `[0,44]`（`#6F4A22`），新增 `ring` 斜向绊倒弧 `[4,14]`（span 150，r 26→38，`#7A4A1E` + 亮芯 `#FFD98E`） |
| 5 | fool_immunity | 浅蓝白角色 + 冰效同色糊白 | shard 轮廓色改深青蓝 `#2E8FA8`（core `#E8FBFF`，r 15→6，spread 44，core_alpha .95）；frost_ring `#2F8FA8`（r 46，core_alpha .38）；flash alpha .28→.18、glow .3→.2、core_alpha .25→.10；ember `#9FD8E8` alpha .42 |
| 6 | extra_step | 绿蛇 + 绿泡 + 绿草融合 | bubble 改深紫底 `#6A2F8E` + 柠黄高光 `#ECFF5A`，且整体抬到头顶上方升起（offset `[0,-22]`、rise 30、motes 5、r 7→14）不盖眼；pool 深紫 `#3A1F52`/`#8E4AB8` + 第二层墨绿池 `#1E3A22`/`#4E8A3A`，两层改 `mix` 才在浅绿垫上读得出；droplet 略收（spread 24） |
| 7 | wet_towel | 峰值帧水弧压脸胸 | blade `len_to .78→.56`、`trail .44`、width 7.5（只扫到目标左缘前，不压脸）；splash 下移 `[0,30]`、rise 50→32、spread 46；droplet `[0,28]`、spread 26；补 `ripple` 贴地涟漪 `[0,42]`（r 14→40） |
| 8 | 调试页宽雾贴边 | blend_in / head_in_sand / link_water 等横向层顶到 168 宽格边 | blend_in 双雾带 R 70/58→34/32、drift 64/-54→±22、spread 8/6→4；head_in_sand mist R 58→30、drift 60→16；blur_counter mist R 56→32、drift 46→22；karma_debt miasma S 56→38、R 32→26；misstep_swing 同 #4；fool_immunity shard spread 62→44；另把 24 份里超预算的（yawn/learned_helplessness/enlighten/link_water/lay_flat/hoard_charge/curse_envy/sacrifice_shield）统一收窄一档 |
| 9 | 火家族 180ms 偏淡 | over_work / fortune / last_man 在调试页峰值帧不明显 | 三只的全部 `flame`/`ember` 层 `start_ms = 0`、`alpha_from` 顶到 0.78、寿命拉到 680~740ms（明显可见 ≥ 350ms）；over_work 改两股 `lobes 1` 左右炉火（`[-30,28]` / `[30,30]`，r 18→28 / 16→22）不再压脸；fortune 金火 r 28→34、rise 98，朱红副舌 0ms 起；last_man wedge core 改 `#FFB45E` / glow .64 / core .60 / r 50 / life 700，flame r 18→24、rise 70、offset `[4,32]`（不顶到嘴） |

### 8.1 调试页格子边界规则（`test_skill_vfx_matrix.test_every_recipe_layer_fits_debug_lab_cell`）

- 格子：`view/debug/debug_vfx_lab.gd` `CELL_SIZE = 168×220`，棋子中心在格内 `(84,56)` → 中心到左右边 84px，要留 ≥12px 边 → **横向包络上限 75px**（比 84-12=72 留 3px 余量）。
- 每层横向包络 = `|offset.x| + |drift_x| + spread_px + radius_to × 系数`（各 kind 按 `vfx_shapes.gd` 几何取：mist 1.2 / smoke 1.0 / miasma 1.4 / cloud 1.1 / flash 有环 ×1.5 / ripple·pool·dome·wedge·frost_ring·ring ×1.0 / bubble 1.2 / ember 1.35·spread+2.2R / droplet .87·spread+.7R / splash .9·spread+1.6R / shard .8·spread+1.5R / flame 单瓣 0.5R、双瓣 1.18R + 0.16·rise / dizzy 1.18R / mark .72R / bolt 1.18R）。
- 上下放宽：格顶在中心上方 56px、格底 164px，测试用 130 / 150 只挡「飞出页面」。
- 定向技能（wet_towel / yawn / chorus_distract）锚在**出手者**（棋子左侧 96px，调试页与抽图同源）的层不按受击格中心算；这些层是设计的「谁在施法」，在调试页里仍会贴到上一格/页边（合 12px，属既有设计，不改调试页代码）。
- 实测（`debug-vfx-page-v2/lab_peak_all.png` 减去 `lab_full.png` 的改动像素，按最近格心归属）：24 只的受击锚层横向最大 **±63px**（改装前 blend_in 128 / head_in_sand 110 / blur_counter 87 / karma_debt 80 / misstep 73）；28 格图 metrics 里 180/450ms 最大 `|x|` 由 128 降到 58（不含定向出手层）。

### 8.2 测试与抽帧

- 新增：`test_every_recipe_layer_fits_debug_lab_cell`（24 份逐层包络）、`test_fire_family_flame_and_ember_show_early_and_hold`（火家族 flame/ember：0ms 起、200ms α≥0.45、α≥0.30 持续 ≥350ms）、`test_weak_point_polish_locks`（8 项数值锁）。
- 抽帧：`godot --path . -s scripts/capture_skill_vfx_grid.gd -- --out=/Users/work/loaf-line-artifacts/skill-vfx-elements-v2` + `python3 scripts/skill_vfx_grid_sheet.py --dir=...`；调试页 `godot --path . -s scripts/capture_debug_vfx_lab.gd -- --out=/Users/work/loaf-line-artifacts/debug-vfx-page-v2`。
- 火家族实测（调试页 180ms，改前 → 改后）：over_work 饱和色像素 1053 → 1258（均色 210,175,124 → 200,152,93）、fortune 561 → 1276、last_man 暖色 311 → 2616（r-b>100 的 0 → 107）；24 格 metrics over_work 180ms 改动像素 1972 → 2675、last_man 3525 → 3792。
- 仍最弱（vision 复核）：① 画蛇添足仍是「绿蛇 + 绿垫 + 墨绿池」的轻微同色（已用深紫泡/柠黄高光/深紫池拉开，但同族绿无法完全消除）；② blur_counter 的冷灰蓝与灰褐鼹鼠仍属低饱和，靠冷暖和环绕头读；③ blend_in 的雾带收进格子后偏柔（比改前轻）。head_in_sand 的「看不到脸」是埋头动作语义，不是特效错误。
