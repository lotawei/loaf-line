# UI 主题配置（`data/ui/theme.json`）

改这一个 JSON 就能全局改 UI 的字号、字体、间距、圆角和柔和投影参数。不要再去 `view/*.gd` 里改零散数字。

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
| `radius.xs` / `radius.sm` | 小圆角 4（血条）/ 8（名字牌、方形小签「?」）。 |
| `radius.md` | 中圆角 12：卡面、棋盘格位、事件条、平面浮条。 |
| `radius.lg` | 大圆角 16：主面板（HUD / 标题卡 / 带队人卡）、按钮。 |
| `radius.xl` | 超大圆角 22：弹层大卡（结算 / 暂停 / 退出确认 / 技能面板）、商店整屏浮层。 |
| `radius.pill` | 全圆角 999：胶囊小签、栅栏圆头木条。 |
| `shadow.blur` | 柔和投影 `StyleBoxFlat.shadow_size`（当前 8px；`UiArt` 的 card 档）。 |
| `shadow.offset_y` | 柔和投影向下偏移（当前 2px）。 |
| `shadow.alpha_pct` | 柔和投影透明度百分比（当前 18 → alpha 0.18）。 |
| `shadow.small_blur` / `shadow.small_alpha_pct` | 小签 / 浮条 / 小按钮用的轻投影（当前 4px / 12%）。 |

## 改完怎么生效

只改这个 JSON 就行，改完重开游戏（或重跑测试）即生效：`UiThemeConfig` 每次启动读 JSON，`UiArt` 的样式缓存键带主题签名，
圆角 / 投影一变就重建 `StyleBoxFlat`。不再需要任何生成脚本（旧像素 9-slice 贴图已删除）。

## 回退规则

文件缺失、JSON 损坏或某字段缺值/类型不对时，`view/ui_theme_config.gd` 逐字段回退到内置默认值并 `push_warning`，界面不会崩。
`view/ui_theme.tres` 的 `default_font_size` 与 `Label/line_spacing` 是静态兜底（对应 `font_size.body` 与 `spacing.xs`）；
运行时 `UiThemeConfig.apply_to(root)` 会按 JSON 再覆盖一次。


## 竞技场布局（`data/ui/arena_layout.json`）

竞技场（战斗模块）也走数据表：换关卡/换草墩样式只改这一个 JSON，不在代码里写死坐标。

| 字段 | 作用 |
| --- | --- |
| `canvas` | 固定逻辑画布尺寸（720×1560）；画布整体按视口等比缩放并居中，内部全是逻辑像素。 |
| `stage` / `stage_compact` | 布阵/战斗/结算与商店紧凑态的两个固定逻辑舞台矩形（不存在由容器内容反推的尺寸）。 |
| `rows` | 4 行（`enemy_back` / `enemy_front` / `player_front` / `player_back`）的行参数：`center`、`rx`、`ry`、`piece_scale`、`anchor_y`、`info_offset_y`。当前选正交布局（无透视）：10 个草墩等大、`piece_scale` 敌我一致；`anchor_y = center.y + ry*0.55` 是棋子脚底锚点；`info_offset_y` 把该行棋子的血条/HP/状态整组下移，敌方后排用它避开顶部栅栏带。 |
| `pads` | 我方/敌方 5 个槽位的归一化中心与半轴（`u`、`v`、`hw`、`hh`，附带 `row`）。草墩绘制与点击热区共用这份坐标。 |
| `pad_art` | 草墩纯代码绘制参数：`seed`、边界噪声、土壁厚度、外沿厚度、投影偏移、草叶长度 / 数量，`sides.enemy` / `sides.player` 按阵营覆盖参数（棕土墩更厚更疏草），`colors` 给敌我各层配色。 |
| `background` | 平滑草皮 + 圆头木栅栏底图路径与裁切带（草墩不烘焙进底图；改底图可重跑 `scripts/build_arena_field.py`）。 |
| `labels` | 敌我侧标签的固定逻辑矩形。 |

草墩由 `view/arena_pads_draw.gd` 按 JSON 动态生成（不规则椭圆 + 土壁 + 外沿 + 顶面亮斑 + 圆头草叶，解析抗锯齿平涂贴图 + 柔和椭圆投影，线性采样）；
`view/arena_board.gd` 只负责固定逻辑舞台与热区对齐，棋子立绘/血条/选中圈按行 `piece_scale` 缩放并锚在草墩下沿。


## 新手引导（`data/ui/tutorial.json`）

第一局 4 步高亮引导的文案与气泡摆放，逻辑在 `view/tutorial_overlay.gd`（`run_demo.gd` 只负责挂载）。
目标控件矩形由运行时的真实控件位置算，JSON 只管「说什么、气泡放哪」。顺手改这里就能调引导。

| 字段 | 作用 |
| --- | --- |
| `dim_alpha` | 半透明遮罩透明度（0~0.9）；目标控件处挖洞不被压暗。 |
| `bubble_min_width` | 提示气泡最小宽度（逻辑像素）；文字按 `\n` 手动换行，不依赖自动换行测量。 |
| `steps[].id` | 步骤 id：`buy`（买一张）/ `deploy`（一键上阵）/ `battle`（开战主按钮）/ `explain`（战斗说明）。 |
| `steps[].kicker` | 气泡顶部小字（第 N 步 / 共 4 步）。 |
| `steps[].text` / `hint` | 气泡正文 / 底部小字（第 4 步的「点任意处继续」）。 |
| `steps[].placement` | 气泡相对目标的位置：`above` / `below`；也可用 `bubble_y` 指定固定逻辑 y。 |
| `steps[].stages` | 仅 `battle` 步：按当前相位切分支 `event_pending`（事件条）/ `shop_go`（去上阵）/ `lineup`（开战），各自可覆盖 `text` / `placement` / `bubble_y` / `target`。 |

完成第 4 步或点右上角「跳过」都会写 `GameSave` meta 的 `tutorial_done=true`，之后任何一趟不再出现；
仅在已选带队人 / 已恢复一趟（`leader_id` 非空）的第 1 回合触发，标题页预建的隐藏 run_demo 与截图流程不会触发。

## 动效参数（`data/ui/motion.json`）

首页 / 图鉴动效（队列 `ui-motion-pass`）的唯一参数来源，字段对应 `docs/design/ui-redesign/design_tokens.json → motion`：
`max_concurrent`（单屏同时动画上限）、`tab_select`、`page_transition`、`boss_idle`、`boss_blink`、`boss_tap`、`bubble_pop`、`carousel_25d`。
view 只通过 `view/ui_motion.gd`（`UiMotion`）读表与跑纯函数曲线（呼吸/眨眼/squash/气泡/tab 跳/切页上浮/轮播拖动 snap/侧卡 2.5D 变换）；缺字段逐项回退内置默认值。
`UiMotion.enabled = false` 让所有动效组件 `_process` 早退（golden 抽帧用 `SceneTree.paused=true` 冻结，初始稳态 = 终态）。

## 图鉴搜索拼音别名（`data/ui/codex_search_aliases.json`）

图鉴「棋子」分段搜索在原名 / unit_id 之外还匹配拼音：每只 `pool_24` 棋子一条
`aliases.<unit_id>` = `[全拼, 首字母]`（小写 ASCII，无空格，如 `otter_towel → ["shuitamaojin", "stmj"]`）。
`view/codex_search.gd` 经 `GameAssets.json` 只读该表做大小写不敏感子串匹配（缺表 / 坏条目 / 未知 id 安全回落空）；
新增棋子时同步补一条即可。只影响表现层搜索，不改规则、不进存档。
