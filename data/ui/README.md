# UI 主题配置（`data/ui/theme.json`）

改这一个 JSON 就能全局改 UI 的字号、字体、间距和像素边参数。不要再去 `view/*.gd` 里改零散数字。

## 字段说明

| 字段 | 控制哪里 |
| --- | --- |
| `font_family` | 全局 UI 字体资源路径（默认 `res://fonts/cjk_ui_font.tres`）。启动时由 `UiThemeConfig.build_theme()` 挂到 Theme 上；路径缺失会回退内置字体并 `push_warning`。 |
| `font_size.title` | 主标题（标题页大标题、结算大标题等）。当前 40。 |
| `font_size.h1` | 一级标题（带队人/设置/暂停/退出确认/结算标题）。当前 30。 |
| `font_size.h2` | 二级标题（商店「货架」、技能面板标题、分栏小标题）。当前 24。 |
| `font_size.body` | 正文与按钮文字（按钮、说明、列表项）。当前 16。 |
| `font_size.caption` | 注释/辅助说明（提示条、代价行、HUD 副文、侧标签、卡名等）。当前 13。 |
| `font_size.small` | 极小号保留档（仅用于图标角标等，不建议正文使用）。当前 12。 |
| `font_size.number` | 大数字（HUD 金币数）。当前 26。 |
| `spacing.xs` | 最小间距 4：组内行距、图标与文字间隔、边距基准。 |
| `spacing.sm` | 小间距 8：棋盘格间距、事件按钮与文字间距、卡片内部。 |
| `spacing.md` | 中间距 12：商店 5 张卡之间、HUD 左右两组之间、底部按钮带、模态内块距。 |
| `spacing.lg` | 大间距 16：按钮左右内边距、页面区块间隔。 |
| `spacing.xl` | 超大间距 24：页面外边距、大卡片内边距。 |
| `edge.thickness` | 像素控件内侧亮边（左上高光）厚度，`scripts/build_pixel_ui.py` 生成 9-slice 时读取；当前统一 1px，不再叠厚底边。 |
| `edge.shadow` | 右下硬投影像素数（唯一一种阴影，当前 2px；脚本生成贴图与 `manifest.json` 同步，UI 运行时按 manifest 拉伸）。 |
| `corner_step` | 阶梯圆角每阶像素（生成脚本的切角步长，当前 2）。 |

## 改完怎么生效

1. 只改字号 / 间距 / 字体：直接重开游戏（或重跑测试）即可，`UiThemeConfig` 每次启动读 JSON。
2. 改了 `edge` / `corner_step`：还要重跑生成脚本，刷新 `art/ui/pixel/*.png` 与 `manifest.json`：

   ```bash
   python3 scripts/build_pixel_ui.py
   ```

## 回退规则

文件缺失、JSON 损坏或某字段缺值/类型不对时，`view/ui_theme_config.gd` 逐字段回退到内置默认值并 `push_warning`，界面不会崩。
`view/ui_theme.tres` 的 `default_font_size` 与 `Label/line_spacing` 是静态兜底（对应 `font_size.body` 与 `spacing.xs`）；
运行时 `UiThemeConfig.apply_to(root)` 会按 JSON 再覆盖一次。
