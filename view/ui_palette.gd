class_name UiPalette
extends RefCounted

## 扁平矢量 UI 色板真值（24 色暖垫主色板 + 9 个兼容旧名）：暖纸 / 焦糖 / 深棕 / 叶绿 / 水青 / 玫瑰；
## 文字与棋子共用同一套色。纯 const 数据：不引用任何脚本、不碰节点树、没有静态状态。
## UiArt 保留 33 个同名 const 别名、UiArtTextures 保留 COL_PAPER/COL_SHADOW/COL_YELLOW/COL_PAPER_HI 别名。

# —— 24 色主色板 ——
const COL_OUTLINE := Color("3B2A28")  ## 最深墨：正文 / 重点文字
const COL_SHADOW := Color("241811")  ## 投影色（柔和投影的底色，靠 alpha 衰减）
const COL_WOOD_DK := Color("6A4338")  ## 深木 / 弱文字
const COL_WOOD := Color("B5784E")  ## 木主色 / 栅栏
const COL_WOOD_LT := Color("E8B889")  ## 浅木 / 亮面
const COL_KRAFT := Color("C4A06A")  ## 牛皮纸中调
const COL_PAPER_HI := Color("FFF6E6")  ## 卡面最高光（卡面主色）
const COL_PAPER := Color("F7E8CE")  ## 主纸底
const COL_PAPER_MID := Color("EAD3AE")  ## 纸暗一档（分区底 / 空槽）
const COL_PAPER_DEEP := Color("D1B184")  ## 纸深两档
const COL_PAPER_LINE := Color("E0C79E")  ## 格线 / 纸纹
const COL_BELLY := Color("F6C7B0")  ## 肚皮 / 选中暖底
const COL_PINK_LT := Color("F29AA8")  ## 腮红 / 受击底
const COL_PINK := Color("C85A6A")  ## 深粉：敌方 / 伤害 / 代价
const COL_ROSE_DK := Color("9C3446")  ## 玫瑰暗
const COL_YELLOW := Color("F5D15A")  ## 金币 / 星
const COL_ACCENT := Color("EE8640")  ## 焦糖橙：主 CTA / 选中
const COL_ACCENT_DK := Color("B4561F")  ## 橙暗：CTA 按下底
const COL_ACCENT_LT := Color("F7B065")  ## 橙亮：CTA 悬停
const COL_LEAF := Color("7DAF5A")  ## 竹叶：我方 / 血条
const COL_LEAF_DK := Color("3F6F3A")  ## 深绿：治疗
const COL_TEAL_LT := Color("7EC8C4")  ## 水洼青
const COL_TEAL_DK := Color("3A7A8C")  ## 水深：状态 / 我方标识
const COL_GREY := Color("9A8378")  ## 暖灰：禁用 / 次要

## —— 兼容旧名（调用点与测试沿用的公开常量；值全部落回上面的 24 色）——
const COL_INK := Color("3B2A28")
const COL_WOOD_DARK := Color("6A4338")
const COL_CREAM := Color("E8B889")
const COL_CARD := Color("FFF6E6")
const COL_PAPER_DEEP_OLD := Color("EAD3AE")
const COL_LINE := Color("E0C79E")
const COL_SURFACE := Color("EAD3AE")
const COL_TEAL := Color("3A7A8C")
const COL_BASE_RIM := Color("B5784E")
