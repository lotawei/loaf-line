# 扁平矢量棋子（pen.dev · 平滑缩放）

龙伟拍板：棋子美术换成 pen.dev 扁平矢量风。本目录是 **运行期唯一棋子图源**（`view/unit_art_flat.gd` 读这里），
`art/units/` 的 64×64 像素逐帧表只作为旧路径 / 单测兜底，不再上棋盘。

来源：`../loaf-line-artifacts/flat-vector-full/`（`build_pen.py → export_all.py → build_meta.py → validate.py`）。

| 文件 | 说明 |
| --- | --- |
| `units/<id>.png` | 整只合成图，透明底 512×512（256 单位空间 @2x，脚底基线 y=248） |
| `parts/<id>/<part>.png` | 57 张拆件 @2x 紧裁（body/head/face/ear/arm/foot/tail/prop/mouth/fx_zz…） |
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

## 哲学系首批 6 只（`feat/philosophy-art`，来源 `../loaf-line-artifacts/philosophy-art/`）

| id | 名字 | 物种 / 姿态 | 主色 | 部件数 |
| --- | --- | --- | --- | --- |
| capybara_drift | 水豚随波 | 水豚，半眯眼泡浅水盆 + 头顶小荷叶 + 盆边小毛巾 + 睡泡 | #C68E58 | 11 |
| whale_float | 鲸鱼浮浮 | 鲸鱼，肚皮朝天趴软垫 + 水柱呼噜泡 + 短鳍抱小枕头 + 尾鳍搭毛巾 | #8FA8C8 | 11 |
| shiba_sigh | 柴犬叹气 | 柴犬，豆柴黄白坐姿 + 垂耳 + 叹气白雾 + 问号尾巴 + 空饭盆 | #EBAF5F | 11 |
| owl_tilt | 猫头鹰歪头 | 猫头鹰，奶油色 + 大圆眼 + 头歪 15° + 翅尖小毛笔 + 翻开的书 + 问号 | #DABC93 | 12 |
| fox_envy | 狐狸眼红 | 赤狐，蓬松大尾巴 + 斜眼 + 爪攥小徽章 + 眯眼坏笑 + 红眼高光 | #E07A43 | 11 |
| snakehead_guard | 乌鳢护崽 | 乌鳢，墨绿斑纹侧身 + 长背鳍/扇尾 + 两粒鱼苗 + 短鳍护崽 + 腰间小盾牌 | #4F8261 | 11 |

- 规格同现有 6 只：单位空间 256×256、脚底基线 y=248、合成 512×512 透明底；纯平色、无描边、无渐变。
- 这 6 只新增的部件名（除固定名 `body head belly ear_l ear_r arm_l arm_r foot_l foot_r tail prop face mouth fx_zz` 外）：
  - `capybara_drift`：`basin`（水盆）`water`（水面）`towel`（盆边毛巾）`leaf`（头顶荷叶）`fx_zz`（睡泡气泡，`#FFF6E2` 深底用色）
  - `whale_float`：`cushion`（软垫）`towel`（尾鳍毛巾）`spout`（水柱 + 呼噜泡，调色板色）`fx_zz`（Zz，`#FFF6E2`）
  - `shiba_sigh`：`bowl`（空饭盆）`sigh`（叹气白雾，调色板冷灰蓝）
  - `owl_tilt`：`wing_l` `wing_r`（翅）`eye_l` `eye_r`（大圆眼，独立成件便于眨眼）`book`（翻开的书）`prop`（小毛笔）`fx_q`（问号，**fx=false**，用调色板 `#8A6642`，浅底可见）
  - `fox_envy`：`prop`（小徽章）
  - `snakehead_guard`：`water`（水洼）`fin_top`（背鳍）`fry_l` `fry_r`（两粒鱼苗）`shield`（腰间小盾牌）
- `owl_tilt` 的头/眼/喙已按 **+15°**（绕 (128,142) 逆时针）预旋转写进几何，`pivot` 见 `parts.json`。
- 这 6 只的 `fx` 语义：只有 `capybara_drift/fx_zz`、`whale_float/fx_zz` 沿用「`#FFF6E2` 深底用色」标记；`owl_tilt/fx_q` 是可见的问号，`fx=false`。
