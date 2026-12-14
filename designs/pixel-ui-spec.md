# 《趴趴战线》像素风 UI 规范 v1.0

> 目标：把整套 UI 从平滑矢量风（圆角 / 渐变 / 柔影 / 半透明玻璃）重做成**像素硬边**，
> 与 64×64 像素精灵（暖垫 16 + 1px `#3B2A28` 描边）和森林背景统一。
> 机器可读产物：`art/ui/pixel/*.png` + `art/ui/pixel/manifest.json`（由
> `scripts/build_pixel_ui.py` 生成，可重跑）。代码入口：`view/ui_art.gd`。
> 皮肤契约测试：`tests/unit/test_pixel_ui_skin.gd`。

---

## 0. 硬规则（违反即返工）

1. **禁止闭合描边（outline / border）**：面板、按钮、胶囊、弹层、棋子卡片一律不加 1px 描边环。
   只有棋子精灵保留美术契约的 1px `#3B2A28` 描边（`art/palette.json`），UI 不描边。
   自动检查：生成脚本 `assert_no_closed_outline()` 对每张 9-slice 贴图断言
   「边界像素不构成单色闭合环」，`test_pixel_ui_skin.gd` 同样复检贴图与运行期样式。
2. **边界只靠五件事**：
   - 色块分层：面板比所在背景亮 1~3 档（纸面 `#F7E8CE` / 亮纸 `#FFF6E6` 压在森林绿上）；
   - 硬投影：右下 2~6px 单色块 `#241811`，**无模糊**，投影在控件矩形外侧（透明不吃点击）；
   - 半闭合内高光：只画**左上**（受光侧）1~3px 亮边，不绕满一圈；
   - 右下厚度边：3~5px 深一档色块（木色 / 纸深 / 焦糖暗），只在**右下**，替代描边；
   - 阶梯圆角：2px 一阶的切角（r=2 一阶 / r=4 两阶），不用圆弧。
3. **禁止**：平滑渐变（GradientTexture）、高斯柔影（`shadow_size > 0`）、抗锯齿圆角
   （StyleBoxFlat `corner_radius > 0`）、半透明玻璃卡（纸面全不透明）。
   需要过渡只用 2×2 棋盘格**抖动**（棋子落地影、上下压暗条）。
4. **硬像素**：所有贴图像素 alpha 只有 0 或 255（无抗锯齿、无半透明边）。
5. **整像素**：贴图 1:1 绘制、NEAREST 采样（根节点 `UiArt.use_pixel_filter()`，森林底图单独 LINEAR）；
   控件不缩放做状态反馈（选中/按下改底色 + 下沉 2px + 投影收窄，不改 scale）。
6. **棋子卡片仍不加描边**（既有硬要求）：用底毡换挡（空槽暗毡 / 占用亮毡 / 选中肚皮底 / 幽灵牛皮边 / 受击粉底）+ 硬投影。
7. **不动玩法与布局结构**：只换皮。`view/main.tscn`、森林背景、`sim/`、`data/` 不碰。

---

## 1. 24 色主色板

暖垫 16（`art/palette.json`，锁定）为底 + 暖纸 / 焦糖 / 深棕补色。`view/ui_art.gd` 的常量为唯一代码来源，
`scripts/build_pixel_ui.py` 的 `PALETTE` 与之逐项对应；UI 不再散落其它十六进制色。

| Token | Hex | 用途 |
| --- | --- | --- |
| `COL_OUTLINE` | `#3B2A28` | 最深墨：正文文字 / 精灵 1px 描边（锁定色） |
| `COL_SHADOW` | `#241811` | 硬投影块 / 模态压暗幕 |
| `COL_WOOD_DK` | `#6A4338` | 深木：厚度边最外 1px / 次要文字 |
| `COL_WOOD` | `#B5784E` | 木主色：面板右下厚度边 |
| `COL_WOOD_LT` | `#E8B889` | 浅木 / 奶油胶囊底 |
| `COL_KRAFT` | `#C4A06A` | 牛皮纸：纸厚边 / 内阴影 |
| `COL_PAPER_HI` | `#FFF6E6` | 卡面最高光 / 内高光 |
| `COL_PAPER` | `#F7E8CE` | 主纸底（面板 / 卡） |
| `COL_PAPER_MID` | `#EAD3AE` | 纸暗一档：平底条 / 空槽毡 / 禁用底 |
| `COL_PAPER_DEEP` | `#D1B184` | 纸深两档：纸厚边 / 格线 |
| `COL_PAPER_LINE` | `#E0C79E` | 兜底格纸线 |
| `COL_BELLY` | `#F6C7B0` | 肚皮：选中卡暖底 |
| `COL_PINK_LT` | `#F29AA8` | 腮红：受击底 |
| `COL_PINK` | `#C85A6A` | 深粉：敌方 / 伤害 / 代价行 |
| `COL_ROSE_DK` | `#9C3446` | 玫瑰暗：受击厚度边 |
| `COL_YELLOW` | `#F5D15A` | 金币 / 星 / 血条高光 / 星花 |
| `COL_ACCENT` | `#EE8640` | 焦糖橙：主 CTA / 选中厚度边 |
| `COL_ACCENT_DK` | `#B4561F` | 橙暗：CTA 厚度边 / 按下底 |
| `COL_ACCENT_LT` | `#F7B065` | 橙亮：CTA 内高光 / 悬停底 |
| `COL_LEAF` | `#7DAF5A` | 竹叶：我方 / 血条 |
| `COL_LEAF_DK` | `#3F6F3A` | 深绿：治疗 |
| `COL_TEAL_LT` | `#7EC8C4` | 水洼青 |
| `COL_TEAL_DK` | `#3A7A8C` | 水深：状态 / 我方标识 |
| `COL_GREY` | `#9A8378` | 暖灰：禁用文字 |

旧常量名全部保留并映射回色板（`COL_INK`→`COL_OUTLINE`、`COL_WOOD_DARK`→`COL_WOOD_DK`、
`COL_CREAM`→`COL_WOOD_LT`、`COL_CARD`→`COL_PAPER_HI`、`COL_LINE`→`COL_PAPER_LINE`、
`COL_SURFACE`→`COL_PAPER_MID`、`COL_TEAL`→`COL_TEAL_DK`、`COL_BASE_RIM`→`COL_WOOD`）。
色卡：`art/ui/pixel/palette_24.png`。

---

## 2. 字体

**结论：保持 Noto Sans SC（`fonts/NotoSansSC-Regular.otf`，SIL OFL 1.1，已随包）+ 符号回退**
，不换像素字体；把字号收敛到偶数整数、行距写成整数（Theme：`Label/line_spacing = 4`、
`RichTextLabel/line_separation = 4`）。原因：

- **Zpix（最像素）**：商业授权 USD $1000 / 单产品，授权不合适。
- **Fusion Pixel Font / 缝合像素字体**：SIL OFL 1.1 授权合适，但 10px / 12px 比例版 TTF 发布包
  ≈ 28.6 MB（多语言完整 CJK 字库，单个 zh_hans TTF 仍是 MB 级），超出 <3MB 体积预算；
  子集化会与 `tests/unit/test_ui_cjk_font.gd`（关系统回退后断言全部正式文案有字形）冲突。
- 像素字体设计字号为 10 / 12px 整数倍，现网字号 9~42px 跨 6 档；全套改成倍数等于重排布局，
  超出「只换皮、不动布局结构」范围。
- 字号统一取偶数（`9→10 / 11→12 / 13→14 / 15→16 / 17→18 / 19→20`），文字保持抗锯齿保证小字可读。

---

## 3. 像素网格与 9-slice 产物

- 设计坐标 720×1560；1 贴图像素 = 1 设计像素；所有切边、投影、内边距为整数。
- 每张贴图 = 本体（face）+ 右/下硬投影（shadow，0~6px）。`manifest.json` 记 `cap=[l,t,r,b]`（本体切边）
  与 `shadow`；`UiArt.pixel_style(name, pad_l, pad_t, pad_r, pad_b)` 组装 `StyleBoxTexture`：
  - `texture_margin_* = cap`（右/下 + shadow，保证拉伸区只在纯色中段）；
  - `expand_margin_right/bottom = shadow`（投影画在控件外侧，本体刚好铺满控件矩形）；
  - `content_margin_* = pad`（缺省用 cap）；
  - `set_meta("pixel", name)` / `set_meta("pixel_shadow", shadow)` 供测试与调试查询。
- 透明通道只有 0/255；投影色 `#241811`；轮廓切角用 `mask()` 的 2px 阶梯。

### 3.1 生成物清单（`art/ui/pixel/`，共 37 张）

| 组 | 贴图 | 本体尺寸 | cap | 投影 | 结构 |
| --- | --- | --- | --- | --- | --- |
| 面板 | `panel_wood` | 44×44 | 14 | 4 | 纸面 + 左上 2px 亮高光 + 右下 4px 木厚边 + 1px 深木外沿 |
| 面板 | `panel_paper` | 36×36 | 10 | 4 | 纸面 + 左上 2px 亮高光 + 右下 3px 纸厚边 |
| 面板 | `panel_modal` | 44×44 | 12 | 6 | 亮纸 + 左上 3px 高光 + 右下 4px 牛皮厚边 |
| 面板 | `panel_flat` | 16×16 | 4 | 0 | 暗一档纸面，平底条（事件带 / 日志 / 侧标签 / 提示） |
| 棋盘格 | `wood_pad_empty` | 44×44 | 12 | 3 | 暗毡 + 右下 3px 木厚度 |
| 棋盘格 | `wood_pad_occupied` | 44×44 | 12 | 3 | 亮毡 + 右下 3px 木厚度 |
| 棋盘格 | `wood_pad_selected` | 44×44 | 12 | 3 | 肚皮毡 + 焦糖厚度边 |
| 棋盘格 | `wood_pad_ghost` | 44×44 | 12 | 3 | 暗毡 + 牛皮薄边（创可贴回席幽灵格） |
| 棋盘格 | `wood_pad_hit` | 44×44 | 12 | 3 | 腮红毡 + 深粉厚度边（战斗受击闪） |
| 货架卡 | `card_shop_normal` | 32×32 | 8 | 4 | 纸面 + 2px 高光 + 2px 纸深边 |
| 货架卡 | `card_shop_hover` | 32×32 | 8 | 4 | 亮纸面 + 2px 牛皮边 |
| 货架卡 | `card_shop_pressed` | 32×32 | 8 | 1 | 暗纸面（按下），投影收窄 |
| 货架卡 | `card_shop_disabled` | 32×32 | 8 | 2 | 暗纸面 + 薄边（已售 / 买不起） |
| 卡片 | `card_selected` | 32×32 | 8 | 4 | 肚皮底 + 2px 高光 + 3px 焦糖厚度边（带队人 / 备战席选中） |
| 按钮 | `btn_primary_normal` | 32×32 | 8 | 4 | 焦糖填 + 2px 橙亮高光 + 3px 橙暗厚底 |
| 按钮 | `btn_primary_hover` | 32×32 | 8 | 4 | 橙亮填 + 纸白高光 + 橙厚底 |
| 按钮 | `btn_primary_pressed` | 32×32 | 8 | 1 | 橙暗填 + 橙厚底，文字下沉 2px |
| 按钮 | `btn_primary_disabled` | 32×32 | 8 | 2 | 暗纸面 + 牛皮沿（低对比，不刺眼） |
| 按钮 | `btn_paper_normal/hover/pressed/disabled` | 32×32 | 8 | 4/4/1/2 | 纸面 / 亮纸面 / 暗纸面 / 暗纸面 + 纸深边 |
| 胶囊 | `chip_cream/dark/accent/teal/pink/leaf/yellow/paper/muted` | 16×16 | 4 | 2 | r=2 一阶切角 + 1px 左上高光 + 1px 右下厚边 |
| 名牌 | `nameplate` | 16×16 | 4 | 1 | 亮纸小牌 |
| 血条 | `bar_bg` / `bar_fill` / `bar_fill_heal` | 8×8 | 2 | 0 | 深木底 / 竹叶 + 黄高光 + 深绿底 / 水青 + 白高光 + 深青底 |
| 精灵 | `pedestal` | 48×14 | — | — | 2×2 棋盘抖动硬椭圆（落地影） |
| 精灵 | `hit_spark` | 24×24 | — | — | 像素四角星（白芯 / 黄 / 橙） |

---

## 4. 组件规格（运行期）

### 4.1 面板

| 组件 | 贴图 | 内容边距 (l,t,r,b) | 使用处 |
| --- | --- | --- | --- |
| 厚木面板 `UiArt.wood_frame_style(pad)` | `panel_wood` | `pad, pad-2, pad, pad-2` | 商店整屏、HUD 左右小牌、棋盘底板、事件带、标题卡 / 标题牌、带队人标题与卡、设置面板、整趟结束整页 |
| 纸质浮层 `UiArt.paper_style(pad)` | `panel_modal` | `pad, pad-2, pad, pad-2` | 结算弹层、暂停卡、退出确认卡、技能说明面板 |
| 提示浮条 `UiArt.pixel_style("panel_paper"/"panel_flat", …)` | `panel_paper` / `panel_flat` | `10,6,10,6` / 自定义 | 上阵自动补位提示、饰品穿戴提示（paper）；上阵手势提示条、战斗日志、敌我侧标签（flat） |
| 敌我分区 `BoardBuilder._zone_style()` | `panel_flat` | `4,4,4,4` | 棋盘敌 / 我半区底板 |
| 软面板 `UiArt.soft_panel_style(fill, _, pad)` | 按 `fill` 最近色归到 `chip_*` | `pad, pad-2, pad, pad-2` | 兼容旧调用；`fill` alpha≤0.02 返回空样式（焦点框） |

### 4.2 按钮（`UiArt.style_button(btn, kind)`，`kind = primary | paper | ghost`）

| 状态 | 视觉 | 内容边距 (l,t,r,b) |
| --- | --- | --- |
| normal | 实心色块 + 左上 2~3px 高光 + 右下 3px 厚度边 + 4px 硬投影 | `18, 8, 18, 10` |
| hover | 提亮一档底（橙亮 / 亮纸） | 同上 |
| pressed | 底色压暗 + 投影收窄到 1px + 文字下沉 2px（内陷） | `18, 10, 18, 8` |
| disabled | 低对比暗纸面 + 薄投影（2px）+ `COL_GREY` 文字；不灰掉整个节点 | `18, 8, 18, 10` |
| focus | `StyleBoxEmpty`（不画圈） | — |

文字色：primary 用 `COL_PAPER_HI`，paper 用 `COL_OUTLINE`。

### 4.3 胶囊 / 标签（`UiArt.chip_style(fill)` / `mini_chip_style(fill)`）

| 变体 | 底色 | 高光 | 右下厚边 | 用途 |
| --- | --- | --- | --- | --- |
| `chip_cream` | 浅木 | 亮纸 | 牛皮 | 商店「冻」、气泡、状态 |
| `chip_dark` | 深木 | 木色 | 最深墨 | 深底标签 |
| `chip_accent` | 焦糖橙 | 橙亮 | 橙暗 | 待装角标、创可贴回席 |
| `chip_teal` | 水深 | 水青 | 硬投影 | 我方状态 |
| `chip_pink` | 深粉 | 腮红 | 玫瑰暗 | 代价 / 警示标签 |
| `chip_leaf` | 竹叶 | 亮纸 | 深绿 | 我方标签 |
| `chip_yellow` | 哈欠黄 | 亮纸 | 焦糖橙 | 金币 / 星 |
| `chip_paper` | 亮纸 | 亮纸 | 纸深 | 技能横幅、`?` 小签、出售标签 |
| `chip_muted` | 纸暗 | 纸 | 纸深 | 已售 / 次要 |

边距：`chip_style`: `8,2,8,3`；`mini_chip_style`（`?` / 角标 / 技能标签）: `4,2,4,2`。

### 4.4 棋子卡 / 棋盘格（`UiArt.wood_pad_state_style(state)`）

| 状态 | 贴图 | 触发 |
| --- | --- | --- |
| empty | `wood_pad_empty`（暗毡 + 木厚度） | 空槽 / 未占用 |
| occupied | `wood_pad_occupied`（亮毡 + 木厚度） | 场上 / 战斗常规、备战席占用 |
| selected | `wood_pad_selected`（肚皮毡 + 焦糖厚度，投影换 `ACCENT_DK`） | 选中 / 出手高亮 |
| ghost | `wood_pad_ghost`（暗毡 + 牛皮薄边） | 创可贴回备战席幽灵格 |
| hit | `wood_pad_hit`（腮红毡 + 深粉厚度） | 战斗受击闪 |

内容边距 `4,4,4,4`；**不加边框、不改 scale**（选中不放大，避免非整数缩放糊像素）。
棋子名牌 `nameplate`（`4,1,4,2`）；血条 `bar_bg` + `bar_fill`（治疗 `bar_fill_heal`）；
跳字用 `COL_PINK` 字 + `COL_SHADOW` 4px 描字；落地影 `pedestal`（2×2 抖动）。

### 4.5 弹层 / 其它

- 模态压暗：`ColorRect` 平涂 `COL_SHADOW` @ 0.58（无渐变、无模糊）；上下压暗条（`UiArt.scrim_top/bottom`，当前未挂载）
  改为 2×2 拜耳点阵抖动条。
- 命中星花 `hit_spark`：24×24 像素四角星；结算星芒 `SettleFx` 用同一贴图（NEAREST）。
- 技能横幅 `SkillBanner`：`chip_paper`（`10,4,10,5`），待机 `COL_WOOD_DK` 字 14px，施放 20px `COL_OUTLINE`。
- 敌方 / 我方侧标签：`COL_PINK` / `COL_TEAL_DK` 字 + `panel_flat`。
- 空槽站位字与可放置「+」：`EmptySlotMark` 保持极淡 + 2px 硬像素十字（关闭抗锯齿线段）。

---

## 5. 屏幕落地（四屏 + 辅助页，全部只换皮）

| 屏 | 覆盖内容 |
| --- | --- |
| 商店 | HUD 厚木小牌、商店整屏厚木面板、事件带、货架卡（normal/hover/pressed/disabled/已售）、`?` / `冻` 小签、刷新 / 一键上阵 / 出售 / 去上阵按钮、备战席格、手势提示条 |
| 布阵 | 棋盘底板厚木面板、敌我分区平底块、5 格木垫（空 / 占用 / 选中）、备战席（空 / 占用 / 选中 / 散件）、回商店 / 一键上阵 / 开战按钮、侧标签、提示条 |
| 战斗 | 技能横幅、受击 / 出手格换底、跳字与描字、血条、状态胶囊、指令条（暂停 / 速度 / 日志）、退出战斗按钮与确认弹层、暂停弹层 |
| 结算 | 中途结算模态卡、整趟结束整页厚木面板、收获空位、再来一局 / 回标题、星芒特效 |
| 带队人 / 标题 / 设置 | 标题卡、标题牌、木架、开始冒险 / 设置 / 返回 / 出发按钮、三张带队人卡（普通 / 选中）、设置面板 |
| 技能说明 | 纸质浮层、标题 / 关闭、标签胶囊、3★ 说明块、购买按钮、底部提示 |

---

## 6. 自动检查与重跑

```bash
# 重新生成全部 9-slice 贴图 + manifest（断言：无闭合单色描边环、alpha 只有 0/255）
python3 scripts/build_pixel_ui.py

# 皮肤契约测试（色板 / 贴图存在且硬像素 / 无闭合描边 / 运行期样式全是 9-slice / 按钮硬投影与按下内陷）
./scripts/run_tests.sh -gselect=test_pixel_ui_skin

# 截图（720×1560 真渲染）：商店 / 布阵 / 战斗 / 结算 / 带队人 / 退出确认
godot --path . -s scripts/capture_pixel_ui.gd -- --out=/Users/work/loaf-line-artifacts/pixel-ui
```

- 生成脚本内的 `assert_no_closed_outline()`：取本体不透明边界像素的集合，若边界只有 1 种颜色且与内部填充不同，
  判为「闭合描边环」直接报错退出；`assert_hard_alpha()` 断言不存在半透明像素。
- `tests/unit/test_pixel_ui_skin.gd` 复检：24 色板常量、manifest 全量贴图可加载且硬像素、
  贴图无闭合单色边界、`run_demo` / `app_shell` 里所有 `panel` 覆盖样式不是带描边/圆角/柔影的 `StyleBoxFlat`、
  按钮按下投影收窄 + 文字下沉、选中 / 幽灵格换整块贴图而非加边框。
