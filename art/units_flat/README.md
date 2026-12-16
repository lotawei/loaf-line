# 扁平矢量棋子（pen.dev · 平滑缩放）

龙伟拍板：棋子美术换成 pen.dev 扁平矢量风。本目录是 **运行期唯一棋子图源**（`view/unit_art_flat.gd` 读这里），
`art/units/` 的 64×64 像素逐帧表只作为旧路径 / 单测兜底，不再上棋盘。

来源：`../loaf-line-artifacts/flat-vector-full/`（`build_pen.py → export_all.py → build_meta.py → validate.py`）。

| 文件 | 说明 |
| --- | --- |
| `units/<id>.png` | 整只合成图，透明底 512×512（256 单位空间 @2x，脚底基线 y=248） |
| `parts/<id>/<part>.png` | 拆件 @2x 紧裁（现有 6 只 57 张 + 哲学系 6 只 59 张 = 116 张） |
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
