# 《趴趴战线》扁平矢量 UI 规范（v2，与 pen.dev 扁平棋子同一设计语言）

> 棋子换成 pen.dev 扁平矢量风之后，UI 也从「像素 9-slice」整套换成**扁平矢量**：
> 纯平色块、圆角、**无描边**、柔和投影；不再贴任何像素 UI 贴图。
> 机器可读参数：`data/ui/theme.json`（字号 / 间距 / 圆角 / 投影）。
> 代码入口：`view/ui_art.gd`（样式表）、`view/ui_palette.gd`（24 色板 + 兼容旧名真值）、`view/ui_icons.gd`（矢量图标）、`view/ui_art_textures.gd`（纸底/柔影/星花贴图）、`view/flat_blob.gd`（草墩/草窝光栅化公共件）。
> 皮肤契约测试：`tests/unit/test_flat_ui_skin.gd`；主题与图标测试：`tests/unit/test_ui_theme_config.gd`。

---

## 0. 硬规则（违反即返工）

1. **完全不描边**：所有面板 / 卡片 / 按钮 / 小签 / 草墩 / 草窝 `border_width_* == 0`，也不靠 `StyleBoxTexture` 的贴图边框假装描边。
   层级只靠三件事：**底色明度差、透明度、柔和投影**。
2. **圆角、无硬像素**：样式全部是代码生成 `StyleBoxFlat`（`anti_aliasing = true`，圆角读 `theme.json` 的 `radius.*`）。
   不再出现数值 `0` 圆角的平面块（除进度条这类 4px 小圆角）。
3. **柔和投影而不是硬投影**：`shadow_size = theme.shadow.blur (8)`、`shadow_offset = (0, theme.shadow.offset_y=2)`、
   `shadow_color = #241811 @ theme.shadow.alpha_pct (18%)`；小签用 `small_blur (4) / small_alpha_pct (12%)`。
   禁止 1~2px 实心偏移硬影、禁止点阵 / 棋盘抖动。
4. **一屏只留一个主 CTA**：实心焦糖橙只给「开始冒险 / 出发 / 开始本回合 / 回商店 / 继续」这类当屏唯一主操作；
   其余按钮是纸面淡底（paper）或文字按钮（ghost，仅悬停垫一层极淡墨底）。
5. **字号 / 间距 / 圆角 / 投影全部从 `data/ui/theme.json` 读**，不得在 `view/*.gd` 写死数字。
6. **图标是平滑矢量**：`UiIcons` 用解析式 SDF 光栅化 64×64（1px 解析抗锯齿），统一线宽（`STROKE = 0.115`）与圆头；
   不再用 16×16 硬 alpha 像素蒙版。

---

## 1. 色板（`UiArt.COL_*`，24 色暖色体系，与棋子 / 森林背景同族）

| 用途 | 常量 | 色值 |
| --- | --- | --- |
| 墨色正文 | `COL_OUTLINE` / `COL_INK` | `#3B2A28` |
| 投影 | `COL_SHADOW` | `#241811` |
| 卡面 / 主面板 | `COL_PAPER_HI` | `#FFF6E6` |
| 纸底（次按钮 / 浮条） | `COL_PAPER` | `#F7E8CE` |
| 空槽 / 禁用底 | `COL_PAPER_MID` | `#EAD3AE` |
| 选中 / 2 金卡 | `COL_BELLY` | `#F6C7B0` |
| 主 CTA / 强调 | `COL_ACCENT`（悬停 `COL_ACCENT_LT`、按下 `COL_ACCENT_DK`） | `#EE8640` / `#F7B065` / `#B4561F` |
| 我方 / 血条 | `COL_LEAF` | `#7DAF5A` |
| 水青 / 状态 | `COL_TEAL_DK` / `COL_TEAL` | `#3A7A8C` |
| 代价 / 敌方 / 受击 | `COL_PINK`（受击底 `COL_PINK_LT`） | `#C85A6A` / `#F29AA8` |
| 金币 / 星 / 3 金卡 | `COL_YELLOW` | `#F5D15A` |
| 木栅栏（商店 / 竞技场） | `COL_WOOD` / `COL_WOOD_LT` / `COL_WOOD_DK` | `#B5784E` / `#E8B889` / `#6A4338` |

透明度按用途分档（`UiArt.FLAT_ALPHA`）：主面板 0.97 / 浮条 0.88 / 已售卡 0.86 / 空槽 0.62 / 幽灵格 0.34 / 弹层卡 0.5~1.0（调用方给）。

## 2. 样式表（`UiArt.FLAT_FILLS` / `FLAT_RADIUS` / `FLAT_SHADOW`）

| 样式名 | 底色 | 圆角 token | 投影 | 用在哪 |
| --- | --- | --- | --- | --- |
| `panel_wood` | `#FFF6E6` @0.97 | `lg` 16 | card | 主面板：HUD 小牌、标题卡、带队人卡、棋盘底板 |
| `panel_modal` | `#FFF6E6` | `xl` 22 | card | 弹层大卡：结算 / 暂停 / 退出确认 / 技能面板 |
| `panel_paper` | `#FFF6E6` @0.97 | `lg` 16 | card | 提示浮层：上阵提示条、装备 toast |
| `panel_flat` | `#F7E8CE` @0.88 | `md` 12 | chip | 贴底小条：侧标签、日志卡、棋盘分区底 |
| `card_shop_*` | 1 金 `#FFF6E6` / 2 金 `#F6C7B0` / 3 金 `#F5D15A`；悬停提亮 7% | `md` 12 | card | 商店货架卡（`*_hover` 自动派生；`*_pressed` 投影收小） |
| `card_selected` | `#F6C7B0` | `md` 12 | card | 带队人选中卡 |
| `wood_pad_*` | empty `#EAD3AE`@0.62 / occupied `#FFF6E6`@0.92 / selected `#F6C7B0`@0.96 / ghost `#FFF6E6`@0.34 / hit `#F29AA8`@0.96 | `md` 12 | 占用/选中 chip | 布阵屏名单格状态 |
| `btn_primary_*` | `#EE8640` / hover `#F7B065` / pressed `#B4561F` / disabled `#EAD3AE`@0.85 | `lg` 16 | card（pressed 收小） | 主 CTA |
| `btn_paper_*` | `#F7E8CE` / hover `#FFF6E6` / pressed `#EAD3AE` / disabled `#EAD3AE`@0.80 | `lg` 16 | card（pressed 收小） | 次按钮 |
| `btn_text`（ghost） | 透明，hover `ink@8%`、pressed `ink@14%` | `lg` 16 | 无 | 文字按钮（关闭等） |
| `chip_*` | 调用方给色（`#FFF6E6` / `#EE8640` / …） | `pill` 999 | chip | 胶囊小签、状态药丸 |
| `mini_chip` | 调用方给色 | `sm` 8 | chip | 方形小签（「?」/「待装」角标） |
| `nameplate` | `#FFF6E6` @0.94 | `sm` 8 | chip | 棋子脚下名字牌 |
| `bar_bg` / `bar_fill` / `bar_fill_heal` | `#6A4338`@0.32 / `#7DAF5A` / `#7EC8C4` | `xs` 4 | 无 | 血条 |

按钮文字：主 CTA 用 `#FFF6E6`，其余用 `#3B2A28`；禁用文字 `#6A4338`@78%。
按下反馈：投影收小贴地 + 文字下沉 `sink = max(spacing.xs/2, 1)` px（由内容边距上下互换实现）。

## 3. 投影与贴图（非 9-slice）

- `UiArt.soft_shadow()`：64×20 径向衰减椭圆（`#241811`，峰值 alpha 0.42）——棋子脚下 `Pedestal`、草墩投影、草窝投影共用；
  平滑线性采样，**无点阵 / 无硬边**。
- `UiArt.hit_spark()`：96×96 平滑四角星（暖黄 + 亮纸芯），解析抗锯齿，替代像素星花。
- `ArenaPadsDraw`（草地墩）：`FlatBlob` 逐像素解析抗锯齿生成平涂贴图（不规则轮廓 + 土壁 / 外沿 / 顶面 / 亮斑四层 + 圆头草叶），
  叠「宽环境影 + 紧贴接触影」两层 `soft_shadow`；**无硬声噪点、无硬投影多边形**。贴图按 side/slot/尺寸静态缓存。
- `BenchNestArt`（备战席草窝）：同一 `FlatBlob` 体系生成空窝 / 占位 / 选中三态贴图 + 圆头草芽 + `soft_shadow` 落影。
- `art/ui/arena_bg.png`（`scripts/build_arena_field.py` 生成）：平滑渐变草皮 + 模糊明度块 + 圆头草叶 / 小花 / 亮点 +
  圆头胶囊木栅栏（主栏 + 立柱 + 角柱，无描边），2× 超采样降采样；`band (0,559,1080,1240)` 不变。

## 4. 图标（`view/ui_icons.gd` → `class_name UiIcons`）

- 64×64 白色蒙版（`Image.FORMAT_RGBA8` + mipmaps），SDF 解析抗锯齿；由 Button 的 `icon_*_color` 着色，
  HUD 用 `UiIcons.texture(name, color)`。
- 线宽统一：`STROKE = 0.115`（约 7.4px @64），细笔画 `THIN = 0.092`，全部圆头 / 圆角。
- 名称：`refresh` `deploy` `sell` `go` `exit` `freeze` `pause` `speed` `log` `back` `fight` `accept` `skip` `home` `coin` `interest`。
- 按钮图标显示 `icon_max_width = 20`，`texture_filter = LINEAR_WITH_MIPMAPS`。

## 5. 验收

```bash
./scripts/run_tests.sh         # 全量 GUT（含 test_flat_ui_skin / test_ui_theme_config）
./scripts/lint.sh              # gdformat --check + gdlint
python3 scripts/visual_check.py --update   # 重拍六屏 golden
python3 scripts/visual_check.py --check    # 6/6 0 差异
```

六屏（标题 / 带队人 / 商店 / 布阵 / 战斗 / 结算）须同时满足：无像素硬边、无点阵投影、无黑方格、UI 与扁平棋子同一语言、无描边。
