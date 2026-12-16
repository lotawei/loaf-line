# 扁平矢量棋子（pen.dev · 平滑缩放）

龙伟拍板：棋子美术换成 pen.dev 扁平矢量风。本目录是 **运行期唯一棋子图源**（`view/unit_art_flat.gd` 读这里），
`art/units/` 的 64×64 像素逐帧表只作为旧路径 / 单测兜底，不再上棋盘。

来源：`../loaf-line-artifacts/flat-vector-full/`（`build_pen.py → export_all.py → build_meta.py → validate.py`）。

| 文件 | 说明 |
| --- | --- |
| `units/<id>.png` | 整只合成图，透明底 512×512（256 单位空间 @2x，脚底基线 y=248） |
| `parts/<id>/<part>.png` | 拆件 @2x 紧裁（旧 6 只 57 + 哲学系首批 6 只 59 + 第二/三批 12 只 116 = 232 张） |
| `parts.json` | 部件在 256 单位空间里的 rect（x/y/w/h）、z 序、pivot、optional / fx 标记 |

## 约定

- 单位空间 256×256、脚底基线 y=248；合成图 = 256 空间 @2x = 512×512。
- 部件命名固定：`body head face belly ear_l ear_r arm_l arm_r foot_l foot_r tail prop mouth mouth_open fx_zz fx_notes`，`_l/_r` 为观众视角。
- `mouth_open` 替换 `mouth`（静帧不含舌）；`fx_zz` / `fx_notes` 导出为深底用色 `#FFF6E2`，浅底请染 `#8A6642`。
- 资源存在性判断一律走 `ResourceLoader.exists`（导出包只剩 `.ctex`），不要用 `FileAccess.file_exists` 测贴图。
- 棋盘上不再假设像素尺寸：贴图用 linear mipmap 平滑缩放，禁止 NEAREST。

## 与美术稿的差异（本单）

- 负鼠：奶油长吻改成 `taper_tail` 连续锥并探出头顶 14px，鼻 24×18 压在吻端；X 眼 24×6.5、舌 18×44（≤100px 不糊）。
- 水獭：主色 `#A9744C → #BA8357`（暗部 `#9C6E47`），对草皮 `#3B7B45` 对比 1.29 → 1.58:1（只提亮水獭，棋盘未动）。
- 哲学系首批 6 只（v3 减道具稿）：vision 复核后每只只留 ≤2 件道具 —— 柴犬去空饭盆、鲸鱼去怀里粉白矩形物、狐狸去金币徽章、猫头鹰去翅尖小毛笔；水豚去毛巾 / 蒸汽 / 睡泡且主色提亮到暖焦糖 `#DBA162`；乌鳢改成**正面圆胖**（去黑色管状嘴 / 水洼 / 长背鳍 / 大扇尾 / 盾牌），只留「身后 2 只小鱼苗」当护崽符号。

## 哲学系首批 6 只（`feat/philosophy-art`，来源 `../loaf-line-artifacts/philosophy-art/`）

| id | 名字 | 物种 / 姿态 | 主色 | 部件数 |
| --- | --- | --- | --- | --- |
| capybara_drift | 水豚随波 | 水豚，暖焦糖圆头半身泡浅水盆 + 头顶小荷叶（道具 2：盆 + 叶） | #DBA162 | 9 |
| whale_float | 鲸鱼浮浮 | 鲸鱼，肚皮朝天趴软垫 + 水柱呼噜泡 + 小枕头式短鳍 + 尾鳍搭毛巾 | #8FA8C8 | 10 |
| shiba_sigh | 柴犬叹气 | 柴犬，豆柴黄白坐姿 + 垂耳 + 叹气白雾 + 问号卷尾（无饭盆） | #EBAF5F | 10 |
| owl_tilt | 猫头鹰歪头 | 猫头鹰，奶油色 + 大圆眼 + 头歪 15° + 翻开的书 + 问号（无教鞭） | #DABC93 | 11 |
| fox_envy | 狐狸眼红 | 赤狐，蓬松大尾巴 + 半眯红眼 + 眯眼坏笑（无金币） | #E07A43 | 10 |
| snakehead_guard | 乌鳢护崽 | 乌鳢，正面圆胖墨绿圆身 + 3 个深色圆斑 + 浅黄绿腹 + 小笑嘴；背鳍 / 扇尾从身后左侧探出，右上 2 只小鱼苗 | #4F8261 | 9 |

- 规格同现有 6 只：单位空间 256×256、脚底基线 y=248、合成 512×512 透明底；纯平色、无描边、无渐变。
- 这 6 只的部件序列（z 序，同 `parts.json` 的 `z`）：
  - `capybara_drift`（9）：`basin, body, water, arm_l, arm_r, head, ear_l, ear_r, leaf` —— 新增 `basin`（浅水盆）`water`（水面 + 2 条涟漪）`leaf`（头顶荷叶）。
  - `whale_float`（10）：`cushion, tail, towel, body, belly, arm_l, arm_r, face, spout, fx_zz` —— 新增 `cushion`（软垫）`towel`（尾鳍毛巾）`spout`（水柱 + 呼噜泡，调色板色）`fx_zz`（Zz，`#FFF6E2` 深底用色）。
  - `shiba_sigh`（10）：`tail, foot_l, foot_r, body, arm_l, arm_r, head, ear_l, ear_r, sigh` —— 新增 `sigh`（叹气白雾，调色板冷灰蓝）。
  - `owl_tilt`（11）：`book, foot_l, foot_r, body, belly, wing_l, wing_r, head, eye_l, eye_r, fx_q` —— 新增 `wing_l/wing_r`（翅）`eye_l/eye_r`（大圆眼，独立成件便于眨眼）`book`（翻开的书）`fx_q`（问号，**fx=false**，用调色板 `#8A6642`，浅底可见）。
  - `fox_envy`（10）：`tail, foot_l, foot_r, body, arm_l, arm_r, head, ear_l, ear_r, mouth` —— 无额外部件名（`mouth` 含坏笑 + 小虎牙）。
  - `snakehead_guard`（9）：`fry_l, fry_r, fin_top, tail, body, belly, arm_r, face, mouth` —— 新增 `fry_l/fry_r`（2 只小鱼苗，带 V 尾 + 小背鳍 + 圆眼）`fin_top`（顶部三角背鳍）`tail`（左侧两瓣扇尾 + 尾柄）。
- `owl_tilt` 的头/眼/喙已按 **+15°**（绕 (128,142) 逆时针）预旋转写进几何，`pivot` 见 `parts.json`。
- 这 6 只的 `fx` 语义：只有 `whale_float/fx_zz` 沿用「`#FFF6E2` 深底用色」标记；`owl_tilt/fx_q` 是可见的问号，`fx=false`；其余 4 只没有 `fx` 部件（水豚的睡泡已删）。
- `snakehead_guard` 的 `fin_top` 是 pen 的圆角三角（`polygonCount=3`），pen 里三角内接于 bbox 圆心，实际三角 = `min(w,h)` 的 0.866 宽 / 0.75 高，所以 rect 比实心范围大（content margin 46px，仍在 ≤48px 规则内）。
- 这 6 只每个部件的 `rect`/`pivot`/`palette` 以 `parts.json` 为准；改色板只需改 `units_phil.py` → `build_phil.py` → `run_export.py` → `merge_meta.py`（`validate_phil.py` 应保持 `FAILURES: 0`）。


## 哲学系第二批 6 只 + 第三批 6 只（`art/philosophy-batch23`，来源 `../loaf-line-artifacts/philosophy-batch23/`）

| id | 名字 | 物种 / 姿态 | 主色 | 部件数 | 道具（每只 ≤2） |
| --- | --- | --- | --- | --- | --- |
| beaver_grind | 河狸卷王 | 河狸，扁桨尾 + 黑眼圈 + 大板牙 + 抱一段小木桩 + 头顶「卷」字汗滴 + 尾巴拍水 | #B4763F | 11 | 小木桩；「卷」字汗滴 |
| raccoon_balance | 浣熊端水 | 浣熊，眼罩花纹 + 亚麻围裙 + 双手端小水盆 + 尾巴翘成天平（立柱/横梁/两盘） | #A8A3AB | 11 | 小水盆；围裙 |
| weasel_karma | 黄鼠狼讨债 | 黄鼠狼，眯眼 + 背带小算盘（红绿算珠）+ 身后紫色轮回轮盘 + 尾巴扫起纸灰 | #DCA94B | 10 | 小算盘；轮回轮盘 |
| pig_fortune | 福气猪 | 粉圆小猪，双手抱金福袋（红「福」字）+ 头顶 S 曲线太极 + 身边福/祸双色小云 | #F4A9B8 | 10 | 福袋；太极+双云符号组 |
| dolphin_grace | 海豚渡水 | 蓝白海豚（前倾 13° 前跃）+ 闭眼悟道 + 水面环与水珠 + 跃过小莲花 | #5FA8D3 | 9 | 小莲花；荷叶 |
| mole_blur | 鼹鼠迷糊 | 鼹鼠，大圆眼镜 + 蚊香眼 + 大粉鼻/须 + 小铲子 + 脚下残影蹄与虚线地环 | #7E6A5F | 10 | 小铲子；（重影=地面标记） |
| squirrel_hoard | 松鼠攒攒 | 松鼠，蓬尾尖耳 + 抱青瓷小猪存钱罐（金币落入投币口）+ 脚边两枚橡果 | #C96A3F | 9 | 小存钱罐；橡果 |
| pony_misstep | 小马失蹄 | 小马，尖长耳 + 长脸 + 深棕鬃尾 + 额头创可贴 + 左前蹄屈膝踩滑带水花 | #D9A46A | 9 | 创可贴；水花 |
| ostrich_cover | 鸵鸟埋头 | 鸵鸟前倾，粉颈埋进小沙堆（洞沿）+ 奶油尾羽扇 + 双翼 + 长粉腿 | #8A7668 | 10 | 小沙堆 |
| badger_grit | 獾獾硬撑 | 獾，白脸斜黑纹 + 咬牙露齿 + 左手小圆盾（金十字）+ 右手举拳缠绷带 | #8F8A84 | 9 | 小圆盾；绷带 |
| snake_extra | 画蛇添足 | 小绿蛇，大圆眼 + 分叉信子 + 盘身 + 尾巴卷着画笔 + 右侧多一只黄色三趾小脚 | #7DBB63 | 10 | 画笔；多画的小脚 |
| snail_wait | 蜗牛慢慢 | 蜗牛，壳顶小闹钟（带底座）+ 两根触角眼 + 前肢托小茶杯 | #A9CFA0 | 8 | 小闹钟；小茶杯 |

- 规格同前 12 只：单位空间 256×256、脚底基线 y=248、合成 512×512 透明底；纯平色、无描边、无渐变；部件 @2x 紧裁（frame = bbox + 2px）、`optional=∅`、`fx=∅`。
- 这 12 只的部件序列（z 序，同 `parts.json` 的 `z`）：
  - `beaver_grind`（11）：`tail, foot_l, foot_r, body, arm_l, ear_l, ear_r, head, log, arm_r, sweat` —— 新增 `log`（小木桩：圆柱 + 年轮面 + 树皮纹）`sweat`（「卷」字汗滴，`txt`）。
  - `raccoon_balance`（11）：`tail, foot_l, foot_r, body, apron, basin, arm_l, arm_r, ear_l, ear_r, head` —— 新增 `apron`（围裙）`basin`（水盆 + 水面 + 涟漪）`tail`（尾巴天平：立柱 + 横梁 + 两盘）。
  - `weasel_karma`（10）：`wheel, abacus, tail, foot_l, foot_r, body, arm_l, arm_r, head, ash` —— 新增 `wheel`（轮盘）`abacus`（小算盘）`ash`（纸灰）。
  - `pig_fortune`（10）：`foot_l, foot_r, body, bag, arm_l, arm_r, ear_l, ear_r, head, fortune` —— 新增 `bag`（福袋 + 红「福」字）`fortune`（太极 + 福/祸双云，一组符号）。
  - `dolphin_grace`（9）：`ring, tail, fin_top, body, belly, flipper, face, pad, lotus` —— 新增 `ring`（水环 + 水珠）`flipper`（胸鳍）`pad`（荷叶）`lotus`（莲花）；`fin_top` 是两片圆椭圆（背鳍）。
  - `mole_blur`（10）：`ghost, foot_l, foot_r, body, arm_l, head, snout, glasses, shovel, arm_r` —— 新增 `ghost`（残影蹄 + 虚线地环）`snout`（粉鼻 + 须 + 嘴）`glasses`（圆眼镜 + 镜片 + 蚊香眼）`shovel`（小铲子）。
  - `squirrel_hoard`（9）：`tail, foot_l, foot_r, body, acorns, piggy, arm_l, arm_r, head` —— 新增 `acorns`（两枚橡果）`piggy`（小猪存钱罐 + 金币）。
  - `pony_misstep`（9）：`tail, splash, foot_l, body, foot_r, ear_l, ear_r, head, bandaid` —— 新增 `splash`（水洼 + 水珠）`bandaid`（创可贴）。
  - `ostrich_cover`（10）：`tail, body, wing_l, wing_r, neck, sand, leg_l, foot_l, leg_r, foot_r` —— 全部为本只专名（`neck` 粉颈、`sand` 沙堆、`leg_*` 大腿+小腿 + `foot_*` 脚掌 + 趾）。
  - `badger_grit`（9）：`foot_l, foot_r, body, shield, arm_l, arm_r, bandaid, head, mouth` —— 新增 `shield`（小圆盾）`bandaid`（上臂绷带）`mouth`（咬牙露齿，独立成件）。
  - `snake_extra`（10）：`coil, belly, tail_tip, extra_foot, neck, head, eye_l, eye_r, mouth, brush` —— 新增 `coil`（盘身）`belly`（奶白肚带）`tail_tip`（卷尾握笔）`extra_foot`（黄色三趾小脚）`neck`（颈，头—颈—盘身相连）`eye_l/eye_r` `brush`（画笔）。
  - `snail_wait`（8）：`base, shell, clock, body, eye_l, eye_r, arm, cup` —— 新增 `base`（足底）`shell`（螺壳 3 圈）`clock`（闹钟 + 底座）`arm`（前肢小臂）`cup`（小茶杯）。
- 这 12 只没有 `fx` 部件：`sweat / ash / ghost / fortune / splash` 都是可见的调色板色道具/标记，`fx=false`、`optional=false`。
- `dolphin_grace` 的身体/背鳍/胸鳍/脸按 **-13°**（绕 (128,147) 逆时针）预旋转、`ostrich_cover` 的身/双翼按 **+16°**（绕 (140,170)）预旋转写进几何，`pivot` 见 `parts.json`。
- 机检：`validate_phil.py` `FAILURES: 0`（`.pen` 1354 节点无 stroke/gradient/effect；合成 512 RGBA 透明底；脚底 494~498；重拼 RGB 平均差 ≤0.02；部件 232 张全部登记）。
- 已知最弱：`ostrich_cover`（埋头成立但无头/喙，缩图偏「无头圆身大鸟」）、次弱 `raccoon_balance`（尾巴天平偏「外挂 T 形秤」）；`dolphin_grace` 的「跃」偏「悬停过水环」。
- 改配色/几何：改 `../loaf-line-artifacts/philosophy-batch23/units_batch23.py` → `build_batch23.py` → `run_export.py` → `merge_meta.py`（`validate_phil.py` 应保持 `FAILURES: 0`）。
