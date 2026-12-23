# 摊位「阿橘的杂货摊」设计规格（已拍板 2026-12-22 龙伟）

> 结论：摊位 = **纯外观收集 + 局外金币**，不带任何局内数值。龙伟原话「按推荐的来，如果做不好还不如不做」——
> 质量门槛与首页/图鉴/我的页同级：真渲染抽帧 + OCR 复核、无描边、无溢出、中英双语、测试齐全。
> 定位不是局内数值养成（2 合 1 升星 + 一件就够饰品已经是本作的构筑/养成）。

## 1. 原则（不可违反）

- **纯外观**：摊位商品不带属性、不进商店/饰品池、不改 `sim/`、不动 `balance` 基线 / `star_rate` 探针。
- **不做**：棋子强化 / 锻造 / 升星外挂 / 卖饰品 / 局内数值道具 / 皮肤包（美术资产未定，后续另拍）/ IAP。
- **每日挑战首版不产金币**：`meta.daily_best` 只升不降、可重复挑战，给金币＝可刷；每日挑战的局外奖励另行拍板。
- 局外金币 `meta.coins` 与局内金币完全无关；只用于摊位。
- 无描边、扁平纯平色、纸卡高光；商品/称号一律程序化几何绘制，不新引位图。

## 2. 局外金币（`stall-coins`）

- 数据表 `data/stall/coins.json`（schema 校验写进测试）：`schema_version`、`per_win`（每胜，默认 1）、`clear_bonus`（通关额外，默认 3）。
- 主线结算产出：`per_win * 实际胜场 + (cleared ? clear_bonus : 0)`；失败也按已达胜场给（不会零产出卡死）。
- 规则纯函数放 `core/stall_coins.gd`（`StallCoins.run_reward(cleared, wins)`，读表经 `GameAssets.json`，不依赖 view/sim）。
- 存档（`platform/game_save.gd`）：
  - `DEFAULT_META` 增 `coins: 0`；`load_meta`/`save_meta` 规范化 `maxi(int, 0)`；老存档缺字段回落 0。
  - `add_coins(amount) -> int`（入账后余额）、`spend_coins(amount) -> bool`（余额不足不扣返回 false）。
  - `finish_run(cleared, round_index, stage_id = "", wins = 0)` 内入账本次金币（现有调用方不传 wins 时按 0 胜，只拿通关奖励；`RunSaveBridge` 传真实胜场，胜场取结算快照/统计字段，写清来源）。
- 首页 TopBar 金币胶囊已读 `app_shell._home_data()["coins"]`（`meta.coins`），无需改画面即可反映真实余额。
- 本期不改任何 golden 屏。

## 3. 商品与存档（`stall-store`）

- 商品表 `data/stall/offers.json`：

```json
{
  "schema_version": 1,
  "offers": [
    {"id": "title_nap_master", "kind": "title", "price": 3, "order": 1,
     "name": "午睡冠军", "desc": "把午睡当成正事的人才有资格拿这个称号。"},
    {"id": "title_floor_regular", "kind": "title", "price": 5, "order": 2,
     "name": "地板常客", "desc": "趴过最多次地板，也最懂哪块地板最暖。"},
    {"id": "title_shop_legend", "kind": "title", "price": 8, "order": 3,
     "name": "货架传说", "desc": "看过一万次货架刷新，总能一眼挑到想要的。"}
  ]
}
```

  （文案可微调，但三件都是 `kind: "title"` 纯外观、必须 i18n 双语的 `name`/`desc` 齐备。）
- 文案走数据内容覆写约定：`I18n.content_text("stall", id, "name"|"desc", 表内原文)`；`data/i18n/en_US/content.json` 补 `stall.<id>.name|desc`（3×2=6 字段），`core/i18n_coverage.gd` 期望字段 406 → 412，`scripts/i18n_content_scan.gd -- --locale=en_US --strict` 通过。
- 界面静态文案走双表 `stall.*`（标题、副标、气泡、余额、购买/还差/佩戴/佩戴中/已拥有、金币不足、购买成功、空态等），`data/i18n/zh_CN.json`/`en_US.json` 同增同改（405 → 新值，同步 `test_i18n_daily_title_source`/`test_i18n_residual_scan`/`test_i18n_residual_view_copy` 的计数断言）。
- 存档：`meta.stall_owned: []`（已拥有 id，去重排序）、`meta.stall_equipped: ""`（当前佩戴称号 id，空=未佩戴）；老存档缺字段回落默认。
- 逻辑（可放 `core/stall_offers.gd` 或 `GameSave` 扩展，保持分层）：`offers()`（按 order 排序）、`find(id)`、`can_afford(id)`、`buy(id) -> bool`（校验存在/未拥有/余额足 → 扣 coins 写 owned，**不自动佩戴**）、`equip(id)`（须已拥有）、`unequip()`、`equipped_title_text(locale)`。
- 商品表 schema/坏数据要测试（缺字段/重复 id/负价 → 报错或跳过并记录），坏表不崩、摊位可降级显示空态。

## 4. 摊位页（`stall-page`）

风格与首页/我的页完全一致（见 `references/home-style-page-recipe.md`）：森林底图 + 暖纸洗色 + `LogicalCanvas` 安全区 + 56 粗标题 + 高光纸卡无描边 + 底部复用 `HomeTabBar`（store active）。

720×1560 布局（自上而下）：

1. **Header**：`StallTitle`「杂货摊」56 粗；右侧余额胶囊 `StallBalance`（coin 图标 + 千分位数字，真实 `meta.coins`；`UiMotion` 下滚动可选，首版落真实值即可）。
2. **摊主**：复用 `BossLady`（缩放小尺寸，别画第二只）+ 气泡 `stall.bubble`（纸气泡，无描边）+ 名牌「老板娘 · 阿橘」。
3. **货架 `StallShelf`**：商品卡 `StallOffer_<id>`（2 列网格；纸卡高光、无描边；选中态橙色投影/纸底变化）：
   - 称号纸胶囊预览（程序化字卡：深色胶囊 + `name`，无位图）
   - `name`（粗体）+ 一行 `desc`（en_US 可两行，不溢出）
   - 角标：价格（coin 图标 + 数字）或「已拥有」/「佩戴中」小签
4. **唯一主 CTA `BtnStallAction`**（底部渐变圆角，同首页主 CTA 风格）：默认选中第一件；文案随选中商品状态：
   - 未拥有且余额足 →「购买 · N 金」
   - 未拥有且余额不足 → 禁用态「还差 N 金」
   - 已拥有未佩戴 →「佩戴」
   - 已佩戴 → 禁用态「佩戴中」
5. 底部 `HomeTabBar`（store active）。

交互：点卡选中（不直接购买）；点主 CTA 执行购买/佩戴并即时刷新余额、卡片角标、CTA 状态；购买/佩戴成功给轻提示（复用现有 toast/短条组件，无则用 Label 淡出，不新建弹窗体系）。

路由与接线：
- `view/game_router.gd` 新增 `ROUTE_STALL = "stall"` → `view/stall.tscn`；`view/stall.gd`（`extends BaseScene`：`_on_route_enter` 构建 `StallScreen`，订阅 `GameEvents` `locale_changed` 重建，house tab 回 main）；CLI `-- --route=stall` 可开。
- `view/home_tab_bar.gd`：store tab 走 `hooks.on_stall`，缺省 `GameRouter.to_scene("stall")`（仿 collection/profile）；`app_shell` 传 `on_stall`；title/profile/collection 三个页面的 `HomeTabBar` hooks 同步补 `on_stall`（或都走缺省路由）。
- 新脚本不要堆进 `view/run_demo.gd`。

## 5. 我的页佩戴称号（`stall-title-wear`）

- `view/profile_screen.gd`：Header 标题行下/旁显示当前佩戴称号小纸胶囊（`ProfileTitleBadge`，`I18n.content_text` 明文）；未佩戴（空）不显示、不占位。
- 布局守 720×1560 zh/en 不溢出（新增断言在 `test_profile_screen.gd`）；`scripts/capture_profile.gd` 示例 meta 带 `stall_equipped`，重拍 `profile_zh/en.png` 并用 OCR 复核（profile 不在 golden 6 屏，不影响 golden）。

**已落地（`67ee84c`）**：`ProfileTitleBadge`（`ProfileTitleBadgeLabel`）在标题文本右侧、圆角 20 纸胶囊无描边，`clip_text` + 省略号（超长称号不越 Header）；未佩戴/无效 → 不建节点不占位；`capture_profile.gd` 示例 meta 带 `coins/stall_owned/stall_equipped`，`test_profile_screen.gd` +5。

## 6. 拆单（连续 order，自主循环按序做）

| order | id | 内容 | 门槛 |
| --- | --- | --- | --- |
| 42 | `stall-coins` | `data/stall/coins.json` + `core/stall_coins.gd` + `GameSave` coins 字段/`add_coins`/`spend_coins`/`finish_run` 入账 + `RunSaveBridge` 传胜场 + 测试 | 全量 1223+新增、lint、golden 6/6 零差异、validate ok、python tools 15 |
| 43 | `stall-store` | `data/stall/offers.json` + 商品/存档逻辑（owned/equipped/buy/equip）+ content_text 接线 + en_US content.json + I18nCoverage 406→412 + 双表 `stall.*` + schema/坏数据测试 | 同上 + `i18n_content_scan --strict` 通过 + i18n 计数断言同步 |
| 44 | `stall-page` | `view/stall_screen.gd` + `view/stall.tscn` + `view/stall.gd` + 路由 `stall` + HomeTabBar store tab 接线 + `scripts/capture_stall.gd` 真渲染抽帧（zh/en）+ `tests/unit/test_stall_screen.gd` | 同上 + `-- --route=stall` 真渲染抽帧 720×1560 OCR 复核 + 像素采样（选中橙/纸卡无描边）+ golden 6/6 零差异 |
| 45 | `stall-title-wear` | 我的页 Header 佩戴称号胶囊 + `test_profile_screen.gd` 溢出断言 + `capture_profile.gd` 示例 meta 重拍 OCR | 同上 + profile 抽帧 720×1560 OCR |
| 46 | `run-demo-extract-log` | 原 42 顺延：`view/run_demo.gd` 战斗日志卡拆 `view/run_demo_log_card.gd`（860 → ≤800 行） | 原有验收不变 |

抽帧脚本规范：非 headless 真渲染、`CaptureWindow.configure(root, Vector2i(720, 1560))`（`scripts/capture_window.gd`）、`root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED`、`MemorySaveStore` 填示例 meta；产物放 `/Users/work/loaf-line-artifacts/stall/`（不进仓库）。视觉复核走 skill 的 OCR 兜底三步（`ocr_boxes.swift` + 节点 rect/溢出扫描 + 像素采样）。
