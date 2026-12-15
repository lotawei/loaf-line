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
