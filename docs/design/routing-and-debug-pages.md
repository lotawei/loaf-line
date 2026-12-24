# 页面路由与调试页约定（GameRouter + BaseScene）

> 起因：龙伟要求「专门写个测试页面先集成我看效果，24 个棋子就放在那个新页面播，仅用于 debug 各种页面；需要有路由管理器，后续新写页面也按路由方式做，好维护：`GameRouter.toScene`，然后页面基本都继承这个 `BaseScene`，以后方便做一些统一的行为」。
> GDScript 函数命名规范用 snake_case（`gdlint function-name` 会查），所以代码里叫 **`GameRouter.to_scene(route, args)`**，即设计稿里说的 `GameRouter.toScene`。

## 1. 路由架构

```
                 ┌──────────────────────────────┐
  --route=<id>   │  view/app_shell.tscn         │   (main_scene, 默认)
  ──────────────▶│  AppShell extends BaseScene  │
                 │  title / settings / leader /  │
                 │  run_demo 仍为壳内相位        │
                 └──────────────┬───────────────┘
                                │ GameRouter.to_scene("debug_vfx")
                                ▼
                 ┌──────────────────────────────┐
                 │  view/debug/debug_vfx_lab.tscn│
                 │  DebugVfxLab extends BaseScene│
                 │  24 只技能元素特效循环播放     │
                 │  「返回」→ GameRouter.back()  │
                 └──────────────────────────────┘
                                │ GameRouter.to_scene("debug_motion")
                                ▼
                 ┌──────────────────────────────────┐
                 │  view/debug/debug_motion_lab.tscn│
                 │  DebugMotionLab extends BaseScene│
                 │  24 只分件签名动作五态循环播放    │
                 │  「返回」→ GameRouter.back()      │
                 └──────────────────────────────────┘
        GameRouter（static，无节点，view/game_router.gd）
        - ROUTES：路由 id → { scene, title, debug }
        - current_route / pending_args / history
        - to_scene(route, args) / back(args) / routes() / has_route()
          scene_path() / route_for_scene_path() / route_args_for()
          take_route_args() / consume_args() / cli_route()
        - 实际切换：SceneTree.change_scene_to_packed.call_deferred(packed)
```

### 路由表（`GameRouter.ROUTES`）

| 路由 id | 场景 | title | debug | 说明 |
| --- | --- | --- | --- | --- |
| `main` | `res://view/app_shell.tscn` | 主流程外壳 | false | 官方启动外壳（`project.godot` 的 `main_scene` 未改） |
| `stage_select` | `res://view/stage_select.tscn` | 选关页 | false | 选关页（复用 `StageSelectScreen` 组件，与主流程 标题→带队人→选关 同一实现；`-- --route=stage_select` 可开） |
| `collection` | `res://view/collection.tscn` | 图鉴 | false | 图鉴页（复用 `CollectionScreen` 组件：棋子 24 / 饰品 12 / 羁绊 9 / 手记 5 四标签，全数据驱动；`-- --route=collection` 可开；标题页「图鉴」入口进入） |
| `debug_vfx` | `res://view/debug/debug_vfx_lab.tscn` | 技能特效调试台 · 24 只 | true | 调试页：24 只池内棋子的技能元素特效同页循环播放 |
| `debug_motion` | `res://view/debug/debug_motion_lab.tscn` | 分件动作调试台 · 24 只 | true | 调试页：24 只池内棋子的分件签名动作（UnitRig）同页五态 / 单态循环播放 |

### API 语义

- `GameRouter.to_scene(route, args = {}) -> Error`：校验路由存在、场景资源存在且是 `PackedScene`；未知路由 / 场景缺失 `push_error` 并返回错误（`ERR_DOES_NOT_EXIST` / `ERR_FILE_NOT_FOUND`），**不改** `current_route` / `pending_args` / `history`。成功时把旧路由压入 `history`（同路由重进不重复压）、记 `current_route` 与 `pending_args`，并把 `change_scene_to_packed` 用 `call_deferred` 排到本帧末（在 `_ready` 里调也安全；main loop 不是 `SceneTree` 时只记状态不崩）。
- `GameRouter.back(args = {}) -> Error`：弹 `history` 回上一路由；历史为空（或只剩当前路由）回 `main`；**不把当前路由再压回历史**，所以反复 `back()` 不会在 main ↔ debug 之间弹跳。
- 参数传递：`route_args_for(scene_path或route)` 读而不消费；`take_route_args(route)`（别名 `consume_args`）页面进入时取一次即清空，第二次取只会得到 `{}`。
- `GameRouter.cli_route(argv = null)`：解析 `--route=<id>` / `--route <id>`；不传 argv 读 `OS.get_cmdline_user_args()`。
- 成功导航（`to_scene` / `back`）会通过 `GameEvents.emit(&"route_changed", {route, previous, args, via})` 发布事件（`via` 为 `"to_scene"` / `"back"`）；失败导航不发。无订阅者时零副作用，见 `docs/design/architecture-foundations.md`。
- `scene_switch_enabled`：默认 `true`；单测置 `false` 只验证状态机不真的切场景（避免把 GUT runner 换掉）；另外在 GUT runner 环境下（`SceneTree.current_scene` 为空且 root 下挂着 `res://addons/gut/` 节点）即使开关为 `true` 也只记状态、不换场景。`reset_for_tests()` 清空状态并恢复开关为 `true`。
- 命名对照：`to_scene` = 设计稿 `toScene`；`BaseScene.route_id()` / `goto()` / `back()` / `is_debug_page()`。

## 2. BaseScene 统一行为（`view/base_scene.gd`）

子类 `extends BaseScene`，并在自己的 `_ready()` 顶部调用 `super._ready()`。

基类 `_ready()` 统一做：

1. `set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)`（满铺锚点，与 app_shell 一致）
2. `UiArt.use_flat_filter(self)`（扁平 UI 统一线性采样）
3. `UiArt.apply_theme_config(self)`（应用 `data/ui/theme.json` 主题；子类重复调无妨）
4. 解析本页路由 id（`scene_file_path` 反查路由表，查不到退回 `GameRouter.current_route`；直接 F6 跑场景时补记 `current_route`）
5. `route_args = GameRouter.take_route_args(rid)`（取一次即清空）→ 调用虚钩子 `_on_route_enter(args)`

离开场景树时 `_exit_tree()` 调用虚钩子 `_on_route_exit()`（释放特效 / 停计时器）。

统一 helper：

| 方法 | 作用 |
| --- | --- |
| `route_id() -> String` | 当前页面路由 id（按 `scene_file_path` 反查或 `GameRouter.current_route`） |
| `goto(route, args = {}) -> Error` | 等价 `GameRouter.to_scene` |
| `back(args = {}) -> Error` | 等价 `GameRouter.back` |
| `is_debug_page() -> bool` | 路由表 `debug` 标记（调试页专用样式/入口可据此隐藏） |
| `on_pause()` / `on_resume()` | 预留暂停/恢复钩子，默认空实现（后续全局面包屑 / 弹层暂停时由路由层统一调用） |

现有继承关系：

- `view/app_shell.gd`：`extends BaseScene`，`_ready` 顶部 `super._ready()`，去掉与基类重复的 anchors/filter/theme 三行；标题 / 设置 / 带队人 / run_demo 行为与视觉不变。
  - 启动时读 `GameRouter.cli_route()`：`--route=<id>`（且不是 `main`）→ 跳过重资产预热，`call_deferred` 调 `GameRouter.to_scene(id)`；未知路由只 `push_warning` 并保持主流程；无参数时流程保持原样。
- `view/stage_select.gd`：`extends BaseScene`（选关页，复用 `StageSelectScreen` 组件）。
- `view/collection.gd`：`extends BaseScene`（图鉴页，复用 `CollectionScreen` 组件；`BtnCollectionBack` 返回上一路由 / 主流程）。
- `view/debug/debug_vfx_lab.gd`：`extends BaseScene`（调试页）。
- `view/debug/debug_motion_lab.gd`：`extends BaseScene`（调试页）。

## 3. 新增一个页面（步骤）

1. **新建场景 + 脚本**：放在 `view/<name>.tscn` / `view/<name>.gd`（调试页放 `view/debug/`）；脚本 `extends BaseScene`，`_ready()` 顶部 `super._ready()`，需要路由参数就实现 `_on_route_enter(args)`，离开要清理就实现 `_on_route_exit()`。
2. **注册路由**：在 `view/game_router.gd` 的 `ROUTES` 加一条：
   ```gdscript
   "my_page": {
       "scene": "res://view/my_page.tscn",
       "title": "页面标题",
       "debug": false,
   },
   ```
   （场景根节点脚本是 `BaseScene` 子类，`route_id()` 才能按 `scene_file_path` 反查；表格外的代码不需要改。）
3. **跳转**：任意 BaseScene 子类里 `goto("my_page", {"foo": 1})`，或非页面代码 `GameRouter.to_scene("my_page", {"foo": 1})`；返回 `back()`。
4. **命令行进入**：`godot --path . -- --route=my_page`（`OS.get_cmdline_user_args()`）；也可直接 F6 / `godot --path . res://view/my_page.tscn` 跑场景，BaseScene 会补记 `current_route`，`back()` 回 `main`。
5. **测试**：`tests/unit/test_game_router.gd` 覆盖路由表与状态机；新页面在 `tests/unit/test_<name>.gd` 用 `add_child_autofree` 实例化并验证 `extends BaseScene`、`_on_route_enter(args)`、`_on_route_exit()`、`back()` 意图。路由状态用 `GameRouter.reset_for_tests()` 隔离、`scene_switch_enabled = false` 避免真换场景拆掉 GUT runner。

## 4. 调试页约定

- 统一放 `view/debug/`，路由表 `debug: true`，**不进正式主流程**、不改变主流程视觉（golden 6 屏不覆盖调试页）。
- 不引新美术：特效只用 `VfxEffect` + `data/vfx/*.json` 配方，棋子用 `UnitArtFlat.load_composite`，草地垫/底色按 `UiArt` 色板与扁平圆角无描边风格代码绘制。
- 页面自管时间轴（`effect.set_process(false)` + 页面 `step_ms` / `_process` 手动 `_age` / `_tick_recipe`），不碰 `Engine.time_scale`，暂停 / 倍速 / 星级只在本页生效、不影响单测与主流程。
- 暴露可同步驱动的调试接口（不依赖真实时间）：`cell_count()`、`cell_unit_ids()`、`visible_cells()`、`effect_count()`、`cell_info(unit)`、`effect_for(unit)`、`set_star()`、`star()`、`set_family()`、`family()`、`replay_all()`、`set_paused()`、`is_paused()`、`set_speed()`、`speed()`、`step_ms(ms)`。
- 返回按钮统一 `back()`（从 app_shell 进来回 app_shell；直接 F6 启动时回 `main`）。

### 现有调试页：技能特效调试台 · 24 只（`debug_vfx`）

- 布局（720×1560 逻辑画布，窗口缩放由项目 `canvas_items` stretch 处理）：
  - 顶栏：`返回` 按钮、标题「技能特效调试台 · 24 只」、状态 `★ · 家族 · 倍速`。
  - 控制行：`重播全部`、`暂停/继续`、`速度 1×/2×`、`星级 1★/2★/3★`。
  - 家族筛选行：`全部 / 水 / 火 / 冰 / 烟 / 雾 / 毒 / 眩晕 / 混合`（按 `data/vfx/<vfx>.json` 的 `family`：水 5 / 火 3 / 冰 2 / 烟 3 / 雾 2 / 毒 3 / 眩晕 2 / 混合 4）。
  - 4 列 × 6 行共 24 格（168×220）：圆形草地垫 + 104px 棋子合成图 + 家族色条 + 棋子名 / 技能名 / 家族标签。
- 数据链路：`data/roster/pool_24.json` → `data/units/<unit>.json` 的 `skill_id` → `data/skills/<skill>.json` 的 `vfx` → `data/vfx/<vfx>.json`（与战斗同一份数据 / `VfxRecipe` / `VfxTier`）。
- 循环：每格独立计时，播完（配方 `total_ms`）停 450ms 再重播；定向技能（`wet_towel` / `yawn` / `chorus_distract`）出手点放棋子左侧 96px，其余从棋子中心起播；overlay 在页面坐标画，24 格同时最多 24 个 `VfxEffect`。
- 星级：切星立刻按新 `star` 重设 `VfxEffect`（`VfxTier.scaled_recipe`：3★ 多一层余韵 + 时长 ×1.15/配方级 1.16，1★ 更短更小）。
- 路由参数可选：`GameRouter.to_scene("debug_vfx", {"family": "water", "star": 3, "speed": 2})` 可指定初始家族 / 星级 / 倍速。
- 控制按钮：`返回`(BtnBack) / `重播全部`(BtnReplayAll) / `暂停`(BtnPause) / `速度 1×`(BtnSpeed) / `BtnStar1..3` / `BtnFamily_<family>`。

### 现有调试页：分件动作调试台 · 24 只（`debug_motion`）

- 布局（720×1560 逻辑画布，同 `debug_vfx` 风格：UiArt 色板 / 圆角卡无描边 / 草地圆形底座）：
  - 顶栏：`返回` 按钮、标题「分件动作调试台 · 24 只」、状态摘要 `2★ 无关 · 家族 · 倍速 · 模式`。
  - 控制行：`重播全部`(BtnReplayAll)、`暂停/继续`(BtnPause)、`速度 1×/2×`(BtnSpeed)。
  - 状态模式行：`五态循环`(BtnMode_cycle，默认) / `idle` / `attack` / `skill` / `hit` / `faint`（单态循环，BtnMode_<state>）。
  - 家族筛选行：`全部 / 水 / 火 / 冰 / 烟 / 雾 / 毒 / 眩晕 / 混合`（BtnFamily_<family>，按 `data/vfx/<vfx>.json` 的 `family`：水 5 / 火 3 / 冰 2 / 烟 3 / 雾 2 / 毒 3 / 眩晕 2 / 混合 4）。
  - 4 列 × 6 行共 24 格（168×220，首格 (12,158)，同 debug_vfx）：圆形草地垫 + 104×104 立绘框 + 棋子名 / 技能名 / 家族标签 / 当前状态行（`state 动作名 已过/总 ms`）。
- 每格一份 `UnitRig`：`UnitRig.attach(sprite, unit_id)` 挂在 104×104 TextureRect `Sprite` 上；底图纹理保留但 `sprite.self_modulate.a = 0` 隐藏合成图，画面由 rig 自绘分件（rest 帧画合成图）。不改 `UnitCard` / 战斗路径。
- 五态循环（默认）：`idle`（展示 900ms）→ `attack`（anim attack `duration_ms`）→ `skill`（duration_ms）→ `hit`（duration_ms）→ `faint`（duration_ms 后 rig hold 末帧，再停 500ms）→ reset 回 `idle` 重新循环。单态模式在所选 state 内循环（idle 每 900ms、faint 每 duration+500ms、其余每 duration 重播）。
- 驱动：页面 `_process` 统一步进全部可见格 `rig.advance(dt_ms * speed)`；`set_paused(true)` 时 `_process` 与 `step_ms` 都不推进；`step_ms(ms)` 直接推进时间轴（不乘倍速，便于测试）。不碰 `Engine.time_scale`。
- 路由参数可选：`GameRouter.to_scene("debug_motion", {"family": "fire", "mode": "skill", "speed": 2})`。
- 调试接口（供测试）：`cell_count()`、`cell_unit_ids()`、`visible_cells()`、`cell_info(unit)`、`rig_for(unit)`、`state_of(unit)`、`elapsed_of(unit)`、`mode()`、`family()`、`speed()`、`is_paused()`、`set_mode(m)`、`set_family(f)`、`replay_all()`、`set_paused(b)`、`set_speed(s)`、`step_ms(ms)`。

## 5. 怎么打开

```bash
# 1) 窗口化真渲染直接跑调试页场景（不经过主壳；返回会回 main）
godot --path /Users/work/game/loaf-line-wt-router res://view/debug/debug_vfx_lab.tscn

# 2) 从主壳进（走路由 + 命令行参数；app_shell 会 call_deferred 切到 debug_vfx）
godot --path /Users/work/game/loaf-line-wt-router -- --route=debug_vfx
#    注意：命令行目前只解析 --route=<id>；初始 family / star / speed 请在代码里用
#    GameRouter.to_scene("debug_vfx", {"family": "water", "star": 3}) 传入

# 2b) 分件动作调试台（同样可 --route=debug_motion，或直接跑场景）
godot --path /Users/work/game/loaf-line-wt-motionlab -- --route=debug_motion
godot --path /Users/work/game/loaf-line-wt-motionlab res://view/debug/debug_motion_lab.tscn

# 3) 编辑器：打开 view/debug/debug_vfx_lab.tscn 按 F6；或跑 project 后在控制台/路由里切

# 4) 真渲染抽图（720×1560，输出 lab_full / lab_peak_all / lab_peak_water / lab_peak_fire）
godot --path /Users/work/game/loaf-line-wt-router -s scripts/capture_debug_vfx_lab.gd
#    默认输出 /Users/work/loaf-line-artifacts/debug-vfx-page/，可加 -- --out=DIR

# 5) 分件动作调试台真渲染抽图（输出 full_idle/full_attack/full_skill/full_hit/full_faint/mode_attack/mode_skill）
godot --path /Users/work/game/loaf-line-wt-motionlab -s scripts/capture_debug_motion_lab.gd
#    默认输出 /Users/work/loaf-line-artifacts/debug-motion-page/，可加 -- --out=DIR
```

> 注意：`--route=debug_vfx` 是 **app_shell 的 `_ready`** 在 `OS.get_cmdline_user_args()` 里解析的，只对走主场景启动生效；`-s scripts/...` 的独立脚本模式不跑 `app_shell`。

## 6. 测试与验收入口

- `tests/unit/test_game_router.gd`：路由表（main / debug_vfx 场景存在、debug 标记）、未知路由报错且不污染状态、`to_scene` 记录 `pending_args` / `current_route` / `history`、`route_args_for` / `take_route_args` / `consume_args` 取一次即清、`back` 不弹跳、空历史回 main、`reset_for_tests`、`cli_route`。
- `tests/unit/test_base_scene.gd`：BaseScene 子类 `_ready` 满铺锚点 / 线性过滤 / 主题、路由参数进 `_on_route_enter`、`_exit_tree` 调 `_on_route_exit`、`route_id` / `goto` / `back` / `is_debug_page`、app_shell 与调试页确实继承 BaseScene。
- `tests/unit/test_debug_vfx_lab.gd`：24 格且 unit 集合 == pool_24、每格 vfx_id / 名字 / 家族 / 定向标记与 data 一致且有配方、家族筛选可见数与特效数正确（水 5 / 火 3 / …）、切换星级重播后 recipe 套上 tier1 / tier3、`step_ms` 推进 / 超时回收 / 450ms 后自动重播、暂停冻结、按钮与状态刷新、路由参数初始家族与星级、返回按钮回 main、直接启动回退 main、离开场景树释放全部特效无孤儿。
- `tests/unit/test_debug_motion_lab.gd`：路由表含 `debug_motion` 且场景存在、24 格 == pool_24、每格 rig 已 attach 且 `unit_id` 对应（底图 alpha 隐藏、104×104）、五态循环按 anim 时长走 idle→attack→skill→hit→faint→idle（faint hold 500ms）、一次 step 可跨多态、单态模式只在该状态循环（idle/attack/skill/hit/faint）、暂停冻结 / 恢复续推、家族筛选可见数（水 5 / 火 3 / …）、按钮 / 状态摘要 / 重播重置、路由参数、返回回 main、直接启动回退 main、离开场景树无孤儿。
- 真渲染截图：`/Users/work/loaf-line-artifacts/debug-vfx-page/`（`lab_full.png`、`lab_peak_all.png`、`lab_peak_water.png`、`lab_peak_fire.png`）；分件动作页 `/Users/work/loaf-line-artifacts/debug-motion-page/`（`full_idle.png`、`full_attack.png`、`full_skill.png`、`full_hit.png`、`full_faint.png`、`mode_attack.png`、`mode_skill.png`）。

## 7. 已知局限 / 后续可做

- app_shell 内部的 `title / settings / leader / run_demo` 仍是壳内相位，没有拆成独立路由（这次只迁基类，行为与视觉保持不变）；后续若要拆，每个相位建独立场景继承 BaseScene 并在 ROUTES 注册即可。
- 调试页的家族 / 星级也能从命令行带？目前命令行只解析 `--route=<id>`；初始 `family` / `star` / `speed` 通过 `GameRouter.to_scene("debug_vfx", {...})` 传入（页面 `_apply_route_params` 支持）。
- 24 格共用一页坐标 overlay（不是每格独立 SubViewport/裁剪节点）：目前 2★/3★ 各配方峰值都落在各自卡内不串格（详见截图复核）；若未来新配方横向/纵向扩散更大，可考虑给 overlay 增加按格裁剪或缩放。
- 调试页是 `debug: true` 路由，不属于 golden 6 屏主流程；改主流程外观仍以 golden 为准。
- `GameRouter` 的 `ROUTES` 是编译期常量表，新增/删除路由需改 `view/game_router.gd` 一处（故意不做运行时注册，避免页面各自散落注册逻辑）。

## 同级 tab 导航与快速点击合并（2026-12-24）

- **语义区分**：`GameRouter.to_scene(route, args)` = 进入子页/层级页（压历史栈）；`GameRouter.back(args)` = 回上一层级（弹历史栈）；`GameRouter.switch_tab(route, args)` = 同级顶层 tab 切换（首页 `main` / 图鉴 `collection` / 摊位 `stall` / 我的 `profile`），切页但不压/不弹历史栈（`route_changed.via = "switch_tab"`）。
- **根因（已修）**：底部 `HomeTabBar` 的「首页」tab 曾走页面 `_on_back_hook → history.back()`；而 tab 互跳都走 `to_scene` 会持续压栈，于是从 图鉴→我的→摊位 来回点后，再点「首页」会退回上一个 tab 而不是 `main`，表现为「点了 tab 却回到别的 tab 页 / 对应关系紊乱」。修复：四个 tab 的 hooks 与 `HomeTabBar` 缺省全部改走 `switch_tab`（首页直达 `main`）；页面隐藏旧返回键的 `on_back` 只保留给层级返回。
- **同帧多次导航**：`_schedule_scene_change` 改为每帧最多排一次 `process_frame` 一次性回调，执行时重新读取当时最新的 `current_route` 再 `change_scene_to_packed`；快速连点多个 tab 只切最终目标，不会出现 `current_route` 与真实场景错位（旧实现的多次 deferred `change_scene_to_packed` 排队竞争）。
- 回归测试：`tests/unit/test_tab_navigation.gd`（switch_tab 不动历史 / tab 多跳后首页直达 main / collection·stall 首页 tab / 图鉴内部分段 tab 反复切换内容与高亮对应）。

