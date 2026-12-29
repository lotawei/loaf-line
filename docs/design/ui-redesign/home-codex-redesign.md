# 首页 / 图鉴 重设计（pen.dev 稿 → Godot 落地规格）

> 设计稿来源：pen.dev 画布 `/Users/work/loaf-line-artifacts/ui-redesign/redesign.pen`（3 个 frame：Home / Codex / Spec）。
> 本目录只放**落地用**的导出物：`home.png`、`codex.png`、`motion-spec.png`（均 720×1560）与机读参数 `design_tokens.json`。
> 分工：色彩 / 字号 / 圆角 / 阴影 / 动效参数一律读 `design_tokens.json`（或 `data/ui/theme.json` 已有 token），**不要在 view 脚本里写死数字**。

## 0. 不可违反的既有规范（同 `flat-ui-spec.md`）

- 无描边；层级靠底色明度 / 透明度 / 柔和投影。
- 一屏只留一个主 CTA（实心焦糖橙 `#EE8640`）。
- 精灵不透明、不染色、不压暗；棋子名只出现在卡面/牌上，不贴棋盘。
- 只在 `view/` 层加表现；不改 `sim/` 规则；不往 `view/run_demo.gd` 堆代码。

## 1. 底部 Tab 栏（两屏共用组件）

| 项 | 规格 |
|---|---|
| 容器 | 悬浮胶囊：`x:32, y:1396, w:656, h:124, radius:44`，底 `#FFF6E6F7`，阴影 offset(0,10) blur 26 `#2418112E` |
| 4 个 tab | `house 首页` / `book-open 图鉴` / `store 摊位` / `user-round 我的`（lucide 图标语义等价即可，用 `UiIcons` 现有矢量或新增解析式图标，**不要位图**） |
| 选中态 | 图标 `#EE8640`、文字加粗 `#EE8640`、图标上方 34×6 圆角胶囊 `#EE8640` |
| 未选态 | `#6A4338`，常规字重 |
| 字/图标 | 20px / 36px，垂直居中，gap 6 |
| 点击 | 首页 → 标题页（本身）；图鉴 → `GameRouter.to_scene("collection")`；摊位 / 我的 → 可先占位（不崩、不新增规则，后续单接） |
| 安全区 | 底部留 ≥24 安全区；`TabBar` 不压其它可点元素 |

建议文件：`view/home_tab_bar.gd`（独立脚本 + `class_name HomeTabBar`），两屏复用；参数走 `design_tokens.json → tabs / motion.tab_select`。

## 2. 首页（对照 `home.png`）

自上而下：

1. **TopBar**（`x:28,y:44,h:72`）：左 = 头像（66 圆形 `#FFF6E6` + 猫图标）+ `Lv.12 小老板`；右 = 金币胶囊（coins 图标 `#D99A1E` + 等宽数字 `1,260`）+ 设置齿轮图标（沿用现有 `BtnSettings` 行为）。
2. **老板娘 · 阿橘**（`BossLady`，约 300×440，落在 `x:158,y:214`）：纯平色几何件拼装、无描边，部件：椭圆身体/头/手臂/尾巴、三角耳（polygon + cornerRadius）、围裙圆角矩形 + 口袋、发带、眼睛 + 高光、腮红、鼻、嘴。可拆成独立 `view/boss_lady.gd`（分层节点方便动效）。**仓库目前无此素材，需按稿用 `_draw` / Polygon2D / FlatBlob 体系自绘，不要新引位图**。
3. **气泡**（`x:404,y:212,w:280,h:128`）：`#FFF6E6F5`，`radius:32`，28px 粗体 2 行居中；文案「今天也要好好趴着哦～」（走 i18n key，见 `docs/design/i18n.md`，中文默认 + en_US 补一条）。
4. **名牌**：`老板娘 · 阿橘` 深色胶囊（`#3B2A28D9`，22px `#FFF6E6`）。
5. **主 CTA**（`x:48,y:1004,w:624,h:132,radius:40`）：渐变 `#F7B065 → #EE8640`（向下），左下阴影 offset(0,12) blur 28 `#B4561F55`；内容 `swords 图标 + 开始冒险(48 ZCOOL) + 第 3 关 小签`。**行为沿用现有「开始冒险」**（→ 带队人 → 选关 → run）。
6. **次按钮行**（`y:1158`）：`继续上一局`（`#FFF6E6E6` + rotate-ccw 图标）与 `今日挑战`（`#FFE3CC` + flame 图标 + `3 天` 橙色小签；天数读真实连签数据，没有就隐藏小签）。行为沿用现有继续存档 / 今日挑战。
7. **数据条**（`y:1282`，3×200×92）：`胜场 / 图鉴 / 最深`，数值用真实数据（无则 0/—，别写死）。
8. **Tab 栏**（第 1 节）。

## 3. 图鉴（对照 `codex.png`）

1. **Header**（`x:28,y:44,h:96`）：`图鉴` 56 ZCOOL + 副标 `24 位伙伴 · 已收集 N`（真实数量）；右 = 搜索 / 筛选两个 64 圆形按钮（可先只做视觉占位 + 筛选真接）。
2. **分段 Tab**（`y:158,h:76,radius:999`，底 `#EAD3AE99`，选中纸色胶囊 + 阴影）：`棋子 N/24`、`饰品 N/12`、`羁绊 N/9`、`手记 N/5`（沿用现有 `CollectionScreen` 四页 + 计数）。
3. **2.5D 轮播**（`y:250,h:610`）：
   - 中卡 `400×520 radius 48`，纸底 `#FFF6E6`，双阴影（外投影 + 内高光），内容 = 光环椭圆 + 真实精灵 308 + 底座椭圆 + 名字(42 ZCOOL) + 内容 chips（元素/站位/习性）；
   - 侧卡 `220×300 radius 36`，`opacity 0.86`（设计稿；运行时可在 0.55~0.86 取），精灵 180 + 名字 + 稀有度小字；
   - 左右箭头 64 圆形按钮 + 底部圆点（选中橙色 26×10，其余 10×10 `#D9C4A6`）；
   - 交互见 `motion-spec.png` §3：每 120px 一格的拖动手势、松手 snap、点侧卡旋到中心、点箭头步进；
   - 24 只棋子都要能轮播到（首尾循环或到边停都行，但**要写明并测试**）。
4. **详情卡**（`y:884,h:214`）：技能行（图标 + `湿毛巾` 34 ZCOOL + 右侧 `前排 · 攻 2 · 血 5` 等宽）→ 机制文案（从 `sim/skill_info_copy.gd` / 数据取真实文案）→ 底部习性/羁绊 chips + `技能详情 ›`（接已有技能面板）。
5. **图鉴墙**（`y:1112`）：标题 `图鉴墙` + 右侧 `全部 24 ›`；货架容器 `#EAD3AE66 radius 32` 内 4 个 `fill_container` 小卡（精灵 112 + 名字 19）——这只是首屏切片，**完整 24 只仍走「棋子」分段页的滚动/网格**，不要把图鉴墙变成唯一入口。触屏不要出现灰色滚动条。
6. **Tab 栏**（图鉴 active）。

## 4. 动效参数（对照 `motion-spec.png` 与 `design_tokens.json → motion`）

| 名称 | 参数 |
|---|---|
| tab 选中 | 图标上跳 -6px + 阴影扩散 + 胶囊滑入，spring 0.28s |
| 切页 | 旧页 0.18s 淡出；新页 0.24s 上浮 12px 淡入 |
| 老板娘待机 | 呼吸 scaleY 1→1.03，1.6s ease-in-out 循环；4–6s 随机眨眼 0.12s |
| 点老板娘 | squashY 0.94→1.06→1.0，0.32s ease-out-back + 尾巴摆 2.4s |
| 气泡 | scale 0.86→1 + fade，0.25s；3 句轮流 6s |
| 金币 | 弹起 18px + 旋转 360°，0.5s；数字滚动 0.4s |
| 2.5D 轮播 | 每 120px = 1 格；侧卡 rotate ±8°、scale 0.86 → 1.0、opacity 0.55 → 1；松手 snap 0.32s `cubic-bezier(0.22,1,0.36,1)` |
| 环形变体（备选，不阻塞） | 8 只/页沿 r=240 圆环、角度步进 45°，拖动按角度旋转、松手吸附 45° |
| 性能 | 只对 transform/opacity 做动画；单屏 ≤8 个同时动画；静帧 + 代码动效（不逐帧重画） |

**动效是加分项、不是第一单的阻塞项**：先落地静态布局（两单），动效单独排在 `ui-motion-pass`。

## 5. 验收（每单都过）

- `./scripts/run_tests.sh` 全绿且 `Tests` 总数 ≥ 基线 + 新增，`grep "Failed to load script\|Ignoring script"` 空。
- `./scripts/lint.sh` ok；`env -u PYTHONPATH PYTHON_BIN=/usr/bin/python3 ./scripts/visual_check.sh --check`（改了画面就 `--update` 并在日志写明变了哪几屏、为什么）。
- 新页面/新 `class_name` 走 `GameRouter` + `BaseScene`（如用到）。
- 新增/改动文案都要走 i18n key（`docs/design/i18n.md`，en_US 同步）。
- 不引入新位图字体/下载字体：ZCOOL 缺就用已有字体兜底（`UiArt` 现用字体表）。
- 抽帧复核：`scripts/capture_*.gd` 非 headless，`root.content_scale_mode = DISABLED`，720×1560 1:1。
- 设计稿里的数值是**目标**，实现时允许因字体/引擎差异 ±10%；但**层级关系（谁大谁小、谁主谁次、无描边）不能变**。

## 8. 2026-12-29 更新：看板娘换森系精灵

`BossLady` 已按龙伟拍板（A：先精修再接入）将本体从手写 `_draw` 几何件替换为 Blender 5.2 程序化建模渲染的三层贴图：`art/ui/elf_lady_base.png`（本体）、`elf_lady_eyes.png`（眼睛+睫毛+眉，眨眼层）、`elf_lady_hair.png`（后发，点击轻摆层），同画幅 600×880 透明底、无描边；仍 300×440 落位 x:158,y:214，`BossEyes` / `BossTail` 两 Control 子层与呼吸/眨眼/点击动效契约不变；生成脚本 `/Users/work/loaf-line-artifacts/elf-lady-blender/elf_lady.py`。

## 9. 2026-12-29 更新：莉拉变形动效（idle 动画）

精灵定名「莉拉」（森林乐师 · 莉拉 / Forest Bard · Lyra）。看板娘拆出 `elf_lady_{head,lyre,hand}.png` 三新层（+ base/hair/eyes 共六层），`view/boss_lady_anim.gd` 用 `AnimationPlayer` 跑 `idle`（4s 循环：点头 / 琴轻摆浮沉 / 拨弦手每拍拨弦 / 金色音符飘出）与 `tap`（0.55s 拨弦爆发后自动回 idle）；根呼吸、眨眼、后发摆动仍由 `UiMotion` 代码驱动；`UiMotion.enabled=false` 或暂停树（golden）停播复位静止姿态。
