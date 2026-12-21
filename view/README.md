# 表现层（view）

只播放模拟层状态。通过 tick / hit / cancel 钩子挂动画表，不为单个角色在规则层打补丁。

本目录放场景、精灵、动画绑定；不写战斗规则。

## 启动外壳与界面契约

`project.godot` 主场景是 `app_shell.tscn`：标题（开始冒险 / 今日挑战 / 图鉴 / 设置）→ 带队人 → 选关 → 一趟 `run_demo.tscn`。今日挑战（标题 `BtnDailyChallenge`）选完带队人直接按日期 seed 开局（`DailyChallenge` + `data/daily/daily.json`），不走选关页，不覆盖主线断点，只更新 `meta.daily_best`。图鉴页走路由 `collection`（`CollectionScreen`：棋子 24 / 饰品 12 / 羁绊 9 / 手记 5（局外解锁彩蛋）四标签，全数据驱动，`-- --route=collection` 可开）。
对齐美化稿四屏：**商店 → 上阵 → 战场 → 结算**。正式对战场设计视口 **720×1560**。备战席一排水平滚动，软溢出仍在同一排。

全局 UI 字体：`res://view/ui_theme.tres`（Noto Sans SC + Symbols2，SIL OFL；见 `fonts/README.md`）。

## 扁平矢量 UI 皮肤

整套界面与 pen.dev 扁平棋子同一设计语言：24 色暖色板、纯平色块 + 圆角、**无描边**、柔和投影（`shadow_size/offset/alpha`），
不再贴像素 9-slice 贴图；样式由 `view/ui_art.gd` 代码生成 `StyleBoxFlat`（圆角 / 投影读 `data/ui/theme.json`），
图标是 `view/ui_icons.gd` 的 64×64 SDF 平滑矢量图标，草墩 / 草窝走 `view/flat_blob.gd` 解析抗锯齿 + `UiArt.soft_shadow()` 柔影；
规范见 `docs/design/flat-ui-spec.md`，契约测试 `tests/unit/test_flat_ui_skin.gd` 与 `tests/unit/test_ui_theme_config.gd`。

```bash
godot --path .
```

- 商店：回合事件（接受 / 跳过，处理后才可去上阵；当前启用 `box_delivery`、`nap_bell`、`catnip_tea`、`shower`、`treat_sale` 五条）、顶部「我方羁绊」条（已激活/差1）、货架、主 CTA「去上阵」
- 上阵：敌方按本回合实际阵容展示（正式名与星级，空位为「空」）、备战 8、回商店 / 开战；敌/我方侧标签完整可读中文（无中点）；提示仅一条手势说明，不叠事件/流水
- 上阵手势统一「先点再点」：备战→空位上阵、场上→空位移动、场上→场上换位、场上→空备战撤回、备战→占用站位顶替（席满则互换）
- 商店事件须先接受/跳过才能「去上阵」；事件只留在商店顶栏；操作流水仅战场可见
- 开战：场上至少 1 只；空场按钮灰掉并提示「至少上一只才能开战」
- 战场：底栏仅「暂停」+「速度」；打开暂停时藏底栏，面板提供「继续」与「放弃本场（掉 1 心）」（走既有落败结算）
- 上阵：敌方半场按实际阵容展示，空位为「空」；敌格可点开只读技能说明，不改布阵
- 结算：中途「本场胜利 / 本场落败」主按钮「回商店」；终局「本趟通关 / 冒险失败」主按钮「再来一局」+「回标题」，并留本趟收获空位（不编奖励）；创可贴官方句有则显示、无则不空行
- 棋子美术：扁平矢量立绘 + 部件拆件（`art/units_flat/`，见 `art/units_flat/README.md`）；旧 64×64 像素横条表 `art/units/<id>/` 只在无扁平图时兜底
- 反馈消费对齐调度器：`kind`（bubble / float_number / status_icon / pose / squash / decal / haptic）
- AnimHooks 仅用 tick / hit / cancel；不调用不存在的 `on_event`
- 创可贴等一局记忆已落 sim；结算文案仅在规则真正生效时出现

## 技能特效层（程序化占位）

`view/vfx_player.gd` + `view/vfx_library.gd` + `view/vfx_effects.gd`：数据只给 id（`data/skills/*.json` 的 `vfx`），表现层用 `Node2D` + `_draw()` 现场画，不引任何贴图/粒子资源。

| vfx_id | 画面 | 现用技能举例 |
| --- | --- | --- |
| `slash_arc` | 沿攻击方向弯出的弧线斩击，扫过后淡出 | 滑梯撞击、踩水坑 |
| `impact_burst` | 命中点星型冲击 + 扩散环 | 毛线球、合唱干扰 |
| `heal_rise` | 向上飘的柔光粒子 + 底部柔光圈 | 抱枕午睡、分小鱼干 |
| `shield_ping` | 朝出手方向的护盾半环，半径轻微内收 | 借围巾、雨衣 |

- 技能没写 `vfx`、或写了表里没有的 id：按事件类型回退（普攻→斩击、技能/命中→星爆），不报错、不影响技能出手。
- `run_demo.gd` 只在 `_present_event()` 的 basic_attack / skill / hit 三处各加一行调用，其余逻辑都在上面三个文件里。

### 配方特效（`data/vfx/<id>.json`）

`vfx_recipe.gd`（读数据与校验）+ `vfx_layer.gd`（一层一个 CanvasItem）+ `vfx_impact.gd`（顿帧 / 屏震曲线）。
`slash_arc` 已改成三层配方，改观感只改 JSON，不动代码：

| 层 | 作用 | 现取值（slash_arc） |
| --- | --- | --- |
| `blade` | 刀身扫过，宽度从粗到细，加色叠出光晕与亮芯 | 0→130ms，`#E8A23C` |
| `flash` | 命中光圈两层：暖光晕 + 细亮环（都挂 `anchor: hit`） | 70ms、85ms |
| `residue` | 扫过后的残留弧光（只画刀弧后半段，不从出手者身上起） | 100→440ms，`#F6E3C4` |

- 锚点只有两个：`start`（出手者卡片中心，给刀身/残留）与 `hit`（受击者卡片中心，给一切光圈/白闪）。`hit` 端由 `VfxPlayer` 传受击卡片中心进来，取不到受击卡（被打飞/卡片没了）退回 `to_global`，**绝不用出手者画光圈**——否则会出现「光束朝下、爆炸在上方角色腹部」。
- 命中光圈的定位只看 `impact.offset_y`：圆心 = 受击卡中心 + (0, offset_y)，光束终点也挪同一个量——光圈下移避开脸部又保持同心。层的 `offset` 一律保持 0，否则光圈与刀光分家。
- 每层字段：`kind` / `anchor` / `start_ms` / `life_ms` / `blend`（`add` 用 `BLEND_MODE_ADD`）/ `color` / `alpha_from..to` / `width_from..to` / `ease`。
- 加色层叠在浅色纸底上极易糊成纯白：单层峰值 alpha 受 `VfxRecipe.MAX_PEAK_ALPHA` 约束，`width_from` 别回到两位数，峰值糊白像素控制在卡片面积 1% 以内（实测 0.55%）。
- `impact`：`at_ms`（咬合命中帧）`hitstop_ms` / `squash` / `squash_back_ms` / `shake_px` / `shake_ms`。顿帧上限 80ms，收尾用不吃 `time_scale` 的计时器 + 看门狗，绝不留在 0.05 倍速。
- 没有对应 JSON → 回退本文件里老的硬编码画法（其它三套特效仍走旧路径）。
- 现仍是**程序化占位特效**：无美术图、无粒子贴图、无音效联动；商业级还需美术出序列帧或着色器、按技能区分形态与配色。

### 星级光环（`data/vfx/star_aura.json`）

`view/star_aura.gd`：按棋子星级在立绘层后面叠光，**不加描边/边框**，只做光与粒子。

| 星级 | 画面 | 参数来源 |
| --- | --- | --- |
| 1★ | 素身，什么都不画（节点隐藏、不跑 `_process`，省性能） | `tiers.1` 为空 |
| 2★ | 立绘后一层柔光（`add`、alpha ≤ 0.26、呼吸 2.4s） + 2 颗错拍漂浮光点 | `tiers.2` |
| 3★ | 立绘后 6 层同心、alpha 逐层递减的柔和衰减（`soft_layers`，最外层 ≤ 0.04、呼吸 1.8s） + 脚下椭圆光环 + 5 颗错拍上浮粒子 | `tiers.3` |

- 3★ 不是一圈高 alpha 的环：单圈会在身体轮廓那一圈形成亮度峰，远看就是描边。`soft_layers` 由内到外 4~6 层、半径非线性错开、alpha 逐层递减，叠出来是一团化开的光；`rim_alpha` 必须为 0（沿半径的细弧=描边）。层叠后的整体峰值由 `StarAura.soft_peak_alpha()` 守着（原档位 ±10%，既不许变暗也不许糊白），外缘必须一路变淡、没有第二圈亮带。

- 整层 `show_behind_parent = true`：光只在角色轮廓外看得见，**脸永远在立绘自己那一层**，不可能被盖住。
- 立绘的 `modulate` / `self_modulate` 一律不动（必须完全不透明）；要「更亮」只加光层，不去调亮立绘。
- 挂点在既有刷新路径：`IdleCardPainter.paint()` 与战场 `refresh_cards()` 各一行 `StarAura.sync(panel, star, unit_id)`。升星/降星/换卡只改同一个节点的参数，**不重建卡片**；空格与幽灵格调 `StarAura.clear()` 收干净，同卡只允许一个光环节点。
- 半径受 `max_radius` 约束（卡片内框以内），粒子横向落在 `side_px` 之外（角色两侧空白），单卡粒子 ≤ 6。缺表 / 坏字段 → 全档素身，不崩。

### 技能强度档（`data/vfx/tiers.json`）

`view/vfx_tier.gd`：同一套配方按出手者星级套一层乘区，**配方本体一个数都不改**。
`1★ → tier1`、`2★ → tier2`、`3★ → tier3`；星级未知、表缺失或字段坏掉一律回退 `tier2`（= 配方原样）。

| 档 | 射线/颗粒 `count_mult` | 尺寸 `size_mult` | 时长 `duration_mult` | 额外层 `extra_layers` |
| --- | --- | --- | --- | --- |
| `tier1`（1★） | 0.5（12 → 6 道） | 0.75 | 0.85 | 0 |
| `tier2`（2★） | 1.0 | 1.0 | 1.0 | 0 |
| `tier3`（3★） | 1.5（12 → 18 道） | 1.30 | 1.15 | 1（晚 70ms 的第二层冲击） |

- 播放时由 `VfxEffect.setup()` 调 `VfxTier.scaled_recipe()`；星级由战场回放按出手者棋子给（`RunDemoBattlePlayback.star_of()`），sim 不往事件里塞星级。
- 乘区只乘「看得见的体量」（半径、宽度、上浮高度），不乘 0~1 的比例量（弧长、内径比）；峰值 alpha 一律夹在 `VfxRecipe.MAX_PEAK_ALPHA` 以下。
- 不知道星级（0，老调用点）时按 `tier2` 演，既有观感不被顺手改掉。
