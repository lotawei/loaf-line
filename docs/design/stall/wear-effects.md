# 摊位「佩戴」效果设计（2026-12-28 龙伟反馈：佩戴后不知道可以干啥）

> 反馈原话：「你可以思考下摊位 那些 佩戴穿上后有什么作用，目前我测试看仅仅是穿上但不知道它可以干啥」
> 底线不变：摊位纯外观、不带数值、不改 `sim/`（见 `docs/design/stall/README.md`）。

## 1. 现状（为什么玩家无感）

- 摊位目前只有 3 件 `kind: "title"` 称号（午睡冠军 3 金 / 地板常客 5 金 / 货架传说 8 金），**没有衣服/配饰**。
- 「佩戴」只写 `meta.stall_equipped`；唯一可见位是「我的」页 Header 的 `ProfileTitleBadge` 小胶囊（`view/profile_screen_parts.gd`）。
- 首页 TopBar、战斗/结算、摊位页本身都不显示佩戴称号，也没有一句「佩戴后会出现在哪里」的提示 → 玩家按了「佩戴」，回到高频页面什么也看不到。

## 2. 结论：每个商品必须有明确展示位，商品卡写清「戴上后出现在哪」

| 商品类型 | 佩戴后的作用 | 展示位置 | 状态 |
| --- | --- | --- | --- |
| 称号 `title` | 玩家称号胶囊 | **首页 TopBar（昵称旁/下）** + 我的页 Header（已有）+ 摊位卡角标「佩戴中」 | 本单补首页 + 摊位提示 |
| 头像框（未来） | 头像外圈装饰 | 首页 TopBar 头像 + 我的页 | 待拍板/美术 |
| 看板娘配饰/服装（未来） | 首页看板娘真的换部件/配色（发饰、披风、琴色）— 最能回答「穿上能干啥」 | 首页看板娘（需先接入森系精灵新模具） | 待看板娘拍板后 |
| BGM 唱片（未来） | 切换主界面/局内 BGM 曲目 | 全局音频 + 设置 | 待拍板 |
| 明信片（未来） | 收藏展示 | 我的页 / 图鉴收藏册 | 待拍板 |

原则：
- **戴上在哪看得到，就要在商品卡/CTA 旁写清**（i18n `stall.wear_hint`：「佩戴后会显示在首页与我的页」）。
- 佩戴后回到首页/我的页应立即可见（同一会话内无需重启）。
- 不加入任何局内数值；不破坏每日挑战公平。

## 3. 本轮单 `stall-title-wear-visible`（order 189）

1. **首页 TopBar 称号胶囊**：`view/title_screen_bar.gd` 在昵称 `Lv.N 小老板` 行旁/下显示当前佩戴称号纸胶囊 `HomeTitleBadge`（文案 `GameSave.stall_equipped_title()`；空串（未佩戴）不显示、不占位；无描边；en_US 长称号不溢出 720×1560；`app_shell._home_data()` 带 `title` 字段并在刷新/从摊位返回首页时读真实 meta）。
2. **摊位页提示**：`view/stall_screen*.gd` 加一行 `stall.wear_hint` 提示（或选中已拥有卡时 CTA 下方），已佩戴卡角标「佩戴中」与 `stall.equip_success` toast 保留；佩戴成功后首页/我的页即时反映。
3. **我的页**：`ProfileTitleBadge` 保持不动。
4. 文案：双表 + `stall.wear_hint` 等 key（同步 i18n key 计数断言）；不改 `sim/`、不动 `run_loop`。
5. 测试：`tests/unit/test_title_badge.gd` ≥5 条（未佩戴不显示、佩戴后首页显示正确明文、en_US 不溢出/无中文残留、无描边、从摊位佩戴后回到首页可见）；`test_home_redesign`/`test_profile_screen` 既有断言保持。
6. golden：首页 TopBar 新增胶囊 → 按真实画面合法 `--update --only=title`（其余 5 屏零像素差异，提交里写明）；真渲染 `scripts/capture_title_badge.gd`（`CaptureWindow.configure(root, Vector2i(720,1560))`、MemorySaveStore + meta.stall_equipped）出 `badge_zh.png`/`badge_en.png` 到 `/Users/work/loaf-line-artifacts/stall-wear/`，OCR + 像素采样复核。
7. 门槛：全量 2157+新增全绿无加载失败脚本、lint ok、validate ok、python tools 15 过、提交无 `.import/.uid/.translation`；docs + AGENTS 同步。

## 4. 后续（待拍板，不擅自排）

- **看板娘配饰/服装**：等森系精灵新看板娘接入后，摊位加「发饰 / 披风 / 琴色」等外观件，佩戴后首页看板娘真实换装 —— 这才是「穿上」最直观的落点。
- 头像框 / BGM 唱片 / 明信片：分别需要程序化环美术 / 候选曲目入包 / 收藏位，按龙伟排序再排单。
