# 架构底座（第一阶段）：资源 / 调度 / 随机流 / 事件 / 关卡服务

> 状态：已落地（分支 `feat/core-foundations`）。目标：按中型游戏架构抽出可复用的底层组件，
> 新玩法（老虎机指定棋子 / 概率必出 / 第二关 / 选关 / 每日挑战）靠新增策略与命名流接入，
> **不改现有流程、不改现有 RNG 消耗顺序、不改数据平衡**。

## 1. 分层与依赖规则

```
data/ → core/ → sim/ → platform/ → view/
```

| 层 | 职责 | 允许依赖 | 禁止 |
| --- | --- | --- | --- |
| `data/` | 内容与数值 JSON（单位/技能/关卡/池/事件/vfx…） | 无 | 写死在代码里的内容表 |
| `core/` | 通用底座：资源缓存、调度、事件、命名随机流、关卡服务 | `data/`（经 `GameAssets` 读） | 不依赖 `view/`、不依赖 `sim/`（编译期）；不碰节点树与场景 |
| `sim/` | 规则、战斗、商店、冒险环、关卡读取与校验 | `data/`、`core/` | 不依赖 `view/`、不引用 `Node`/场景树/音效/输入/平台 UI |
| `platform/` | 存档、iOS 壳、触觉接口 | `data/`、`core/` | 不写玩法规则 |
| `view/` | 只读模拟状态并播放；页面、音频、特效、调试页 | 可依赖全部下层 | 不写规则；新页面走 `GameRouter` + `BaseScene` |

### StageService 的依赖倒置

`core/stage_service.gd` 需要「经 `StageCatalog` 校验后读关卡」，但 `core/` 不能反向依赖 `sim/`。
做法：`StageService.configure_loader(callable)` 由 `sim/stage_catalog.gd` 的 `_static_init()` 注册
（`func(stage_id) -> Dictionary` 委托 `StageCatalog.new().load_run_stage(stage_id)`）。
`core/stage_service.gd` 里不出现任何 `sim/` 符号；`sim/` 依赖 `core/` 的单向箭头保持成立。
测试可用 `StageService.configure_loader()` 注入桩；正式流程由 `StageCatalog` 加载时自动注册。

## 2. 组件清单与何时用哪个

| 组件 | 文件 | 何时用 | 核心 API |
| --- | --- | --- | --- |
| **GameAssets** | `core/game_assets.gd` | 读任何 JSON / 贴图 / 场景 / 音频；批量预热 | `json(path)->Dictionary`（缓存 + 深拷贝副本，坏/缺返回 `{}` 且只 `push_error` 一次）、`texture(path)`、`scene(path)->PackedScene`、`audio(path)`、`exists(path)`（ResourceLoader 优先，导出包安全）、`preload_manifest(paths, on_progress(done,total))`、`clear_cache()`、`normalize_path(path)`（`data/...` 与 `res://...` 等价） |
| **RngStreams** | `core/rng_streams.gd` | 新随机系统（老虎机 / 指定棋子 / 概率必出 / 每日挑战） | `stream(master_seed, name)->RandomNumberGenerator`、`derive_seed(master_seed, name)->int`（31 位稳定派生：FNV-1a 32 + 32 位混洗）、`next_int(rng, lo, hi)`（闭区间） |
| **GameScheduler** | `core/game_scheduler.gd` | 可暂停 / 倍速 / 手动步进的延迟与周期任务；view 用 `_process(delta)` 统一驱动；测试固定秒数 `advance()` | `schedule(delay, callable, tag="")->int`、`schedule_repeating(interval, callable, repeat_count=-1, tag="")->int`、`cancel(id)`、`cancel_tag(tag)`、`clear()`、`reset()`、`has_pending()`、`pending_count()`、`now()`、`advance(dt, speed=1.0, paused=false)->int` |
| **GameEvents** | `core/game_events.gd` | 解耦跨模块通知（路由切换、后续存档/解锁/页面刷新） | `subscribe(event: StringName, callable, tag="")->int`、`unsubscribe(handle)`、`emit(event, payload={})->int`、`clear()`、`subscriber_count(event)`；回调内退订安全 |
| **I18n** | `core/i18n.gd` + `data/i18n/` | 界面文案 key 外置（中文默认）；新页面/新文案不再写死中文 | `t(key, args={})->String`（`{name}` 占位符；缺 key 回退 `zh_CN` → 原样返回 key 并记 `missing_keys()`）、`has(key)`、`locale()`、`set_locale(id)->bool`、`default_locale()`、`available_locales()`、`install_table(locale, strings)`（运行时语言包/测试）、`missing_keys()`、`reset()`；设计/风险见 `docs/design/i18n.md` |
| **StageService** | `core/stage_service.gd` | 选关 / 默认关 / 关卡列表 / 解锁 / 下一关 / 加载缓存 | `stage_ids()`、`has_stage(id)`、`all_stage_meta(meta={})`、`load_stage(id)`（缓存 + 深拷贝，委托 StageCatalog）、`default_stage_id()`（`stage_1`）、`current_stage_id()` / `select(id)`、`next_stage_id(after_id, ids=[])`、`is_unlocked(id, meta)`、`unlock_stage(meta, id)->Dictionary`（纯函数）、`route_args(id)`、`clear_cache()`、`reset_for_tests()` |
| **GameRouter + BaseScene** | `view/game_router.gd`、`view/base_scene.gd` | 新页面 / 调试页 / 页面间跳转与参数 | 见 `docs/design/routing-and-debug-pages.md`；成功导航会 `emit(&"route_changed", {route, previous, args, via})` |
| **Sfx / Bgm** | `view/sfx.gd`、`view/bgm.gd` | 音效与跨场景 BGM | 现有接口不变；后续读音频资源可改用 `GameAssets.audio` |

### GameScheduler 语义要点

- 时间轴只在本对象内部推进，不依赖 `Node` / `SceneTree.create_timer`；`paused=true` 或 `speed<=0` 不推进、不触发。
- 同一口 `advance` 内到期任务按 **到期时间升序 → 入队顺序（seq）** 触发；固定网格周期（`due += interval`）不累计漂移。
- 回调里 `schedule` / `cancel` / `cancel_tag` 安全：触发前先取出 / 更新任务表；0 延迟新任务若未超过本次 `target` 会在同一口按时间顺序触发。
- 回调抛脚本错误不会中断同一口其余回调（Godot 调用方继续执行，错误仍进引擎日志）；无效 `Callable` 不排程（返回 0）。
- `clear()` 只清任务不清时间；`reset()` 任务、时间、编号全部归零。
- `schedule_repeating` 的 `repeat_count`：`-1` 无限、`>0` 总执行次数、`0` 不排程；`interval` 下限 1ms 防止同帧死循环。

### 示例

```gdscript
# 新 JSON 一律走 GameAssets（自动缓存；拿到的是副本，可随意改）
var stage := GameAssets.json("data/stages/runs/stage_1.json")
GameAssets.clear_cache()  # 改盘后的测试 / 热重载

# 新随机系统用命名流，不碰 RunLoop 的 shop / battle 主流
var rng := RngStreams.stream(master_seed, "slot:stage_1:round_3")
var pick := RngStreams.next_int(rng, 0, offers.size() - 1)

# 可暂停 / 倍速 / 手动步进的定时任务
var sched := GameScheduler.new()
var id := sched.schedule(0.5, func() -> void: print("late"), "ui")
sched.schedule_repeating(0.25, func() -> void: print("tick"), 4, "loop")
sched.advance(0.25, 1.0, false)  # 固定步长，测试直接断言
sched.cancel_tag("ui")

# 事件订阅 / 退订
var handle := GameEvents.subscribe(&"route_changed", func(p: Dictionary) -> void:
	print(p["route"])
)
GameEvents.emit(&"route_changed", {"route": "main"})
GameEvents.unsubscribe(handle)

# 关卡服务（默认 stage_1，解锁由调用方传 meta，不直接读存档）
StageService.select("stage_1")
var meta := StageService.unlock_stage({}, "stage_2")
print(StageService.is_unlocked("stage_2", meta))  # true
var run := RunLoop.new(catalog)  # 默认读 StageService.current_stage_id()
```

## 3. 复用规范

1. **新 JSON 一律走 `GameAssets.json(path)`**，不要直接 `FileAccess` / `JSON.parse_string`；贴图/场景/音频走 `texture/scene/audio`，存在性走 `exists`（导出包安全）。
2. **新定时 / 延迟不要直接 `await get_tree().create_timer(...)`**（旧代码里已有的 `view/vfx_impact.gd` 暂保留）；需要暂停/倍速/测试步进的新逻辑用 `GameScheduler`，view 在 `_process(delta)` 里 `advance(delta, speed, paused)`。已有生产客户：`RunDemoBattlePlayback` 施法前摇（`tag="cast"`），改类似延迟优先照它接，别另写 `elapsed_ms` 手写累加。
3. **新随机系统必须用 `RngStreams` 命名流**，例如 `stream(master_seed, "slot:<stage>:round_<n>")`、
   `stream(master_seed, "daily:<yyyy-mm-dd>")`。**不得消费现有 shop / battle 主流**（`RunLoop._rng` / `Battle` 的 RNG 顺序敏感，
   现有 seed 基线不能变）。命名流派生算法（FNV-1a + 混洗）是项目契约，改算法等于改全部随机序列。
4. **新页面走 `GameRouter` + `BaseScene`**（见 `docs/design/routing-and-debug-pages.md`）；成功导航发 `route_changed` 事件。
5. **新关卡 / 选关 / 下一关走 `StageService`**：加关只需 `data/stages/runs/<id>.json` + `runs/index.json` 顺序；
   `StageService.select(id)` 后 `RunLoop.new(catalog)` / `load_stage_tables()` 自动用当前关；显式传参优先。
   解锁状态由调用方把 GameSave meta（`unlocked_stages`）传给 `is_unlocked/all_stage_meta/unlock_stage`，服务本身不读存档。
6. **界面文案走 `I18n.t("key")`**（表在 `data/i18n/<locale>.json`，中文默认；插值用 `{name}` 占位符，不要把中文写死在 `view/*.gd`）。新增 key 必须同步 `data/i18n/zh_CN.json` 与测试；数据内容文本（棋子/技能/事件/故事）暂不在表内，见 `docs/design/i18n.md`。
7. **不要为了用而用**：零行为变化优先；高风险或 RNG 顺序敏感处保持原样，只列迁移清单后续再做。

## 4. 已迁移 / 后续可迁清单

### 已迁移（均保持公开 API 与输出不变）

| 调用点 | 迁移内容 | 零差异说明 |
| --- | --- | --- |
| `sim/unit_catalog.gd` / `sim/combo_catalog.gd` | `_read_json` → 先 `GameAssets.exists` 再 `GameAssets.json`（棋子 / 技能 / 习性 / 组合定义走统一缓存） | 缺失/坏 JSON 仍返回 `{}`；缺失文件不报错（exists 先挡住），坏 JSON 由 GameAssets 记一次 `push_error`；`_normalize_def`（atk/hp 转 int）不变 |
| `sim/item_catalog.gd` / `sim/shop_event_catalog.gd` / `sim/leader_catalog.gd` | 目录扫描读文件 → 先 `GameAssets.exists` 再 `GameAssets.json` | `all_ids` / `enabled_ids` / 排序与产出数据零差异；缺失文件跳过不报错 |
| `sim/roster_catalog.gd` | 去掉自有静态 `_cache`，`_ids_from` → 先 `GameAssets.exists` 再 `GameAssets.json` | 缺失文件返回 `[]` 不报错；缓存统一在 GameAssets，改盘后 `GameAssets.clear_cache()` 即重读 |
| `sim/stage_catalog.gd` | `_read_json` → `GameAssets.json`（`load_all` / `load_stage_index` / `load_run_stage` 全部受益）；`_static_init` 向 `StageService` 注册读取后端 | 解析结果同为 `Dictionary`；缺失/坏 JSON 仍返回 `{}`（新增一次性 `push_error` 日志）；`load_run_stage` 的 `StageSchema` 校验与错误输出不变 |
| `view/vfx_recipe.gd` | `has_recipe` → `GameAssets.exists`；`load_recipe` → `GameAssets.json`（仍先 `exists` 再读，缺文件不报错）；`clear_cache` 同步清 `GameAssets` | 配方归一化、校验、`MISSING_RECIPE` 哨兵与缓存语义完全一致；所有 `VfxRecipe` 测试通过 |
| `view/unit_art_flat.gd` | `has_art` / `has_part` → `GameAssets.exists`；`load_composite` / `load_part` → `GameAssets.texture`；`parts_doc` → `GameAssets.json` | 仍保留本类 mipmap 生成与 `(unit_id, part)` 缓存；`ResourceLoader` 语义未变 |
| `view/game_router.gd` | 成功 `to_scene` / `back` 发 `GameEvents.emit(&"route_changed", ...)` | 无订阅者时零副作用；失败导航不发事件；路由状态机/历史/参数不变 |
| `sim/run_loop.gd` | `_init` 默认 `stage_id=""` 并透传；`load_stage_tables("")` 取 `StageService.current_stage_id()`（默认仍 `stage_1`，显式参数优先） | 默认加载仍 `stage_1`；`RunLoop.new(catalog, stage_id)` 显式参数仍优先；文件行数未增 |
| `view/ui_formal_copy.gd` / `view/star_aura_table.gd` / `view/float_number_style.gd` / `view/ui_theme_config.gd` / `view/skill_cast_timing.gd` / `view/hp_bar_fx.gd` / `view/unit_rig_anim.gd` / `view/vfx_tier.gd` / `view/story_copy.gd` / `view/habit_badge.gd` / `view/arena_layout.gd` / `view/unit_sprites.gd` / `view/unit_motion.gd` / `view/tutorial_overlay.gd` / `view/star_badge.gd` / `view/debug/debug_motion_lab.gd` / `view/debug/debug_vfx_lab.gd` | 只读 JSON 读取 → 先 `GameAssets.exists` 再 `GameAssets.json`（保留各自静态校验/兜底与 `clear_cache`/`reset`，StarAura.clear_cache 同步清 GameAssets） | 缺失文件不报错、按原规则回落默认/空表/`{}`；坏 JSON 由 GameAssets `push_error` 一次并回落；产出与直读原表一致；新增 `test_view_gameassets_reads.gd` 6 条护住缓存命中与 clear_cache 重读 |
| `sim/balance.gd` / `sim/roll_modifier_factory.gd` | `Balance._read_json` / `RollModifierFactory.load_dir` → 先 `GameAssets.exists` 再 `GameAssets.json` | Balance 缺失仍静默回落（load_tables 的 warn-once 语义不变）；load_dir 坏/空 JSON 仍记「不是 JSON 对象」进 `errors`、校验与排序零差异 |
| `view/run_demo_battle_playback.gd` | 施法前摇（windup → strike）从手写 `elapsed_ms += dt * 1000` 切到 `GameScheduler`：`_begin_cast` 按 `windup_ms / 1000.0` 排一条 `tag="cast"` 任务，`advance(delta, speed)` 委托 `_scheduler.advance`，`pending_elapsed_ms()` 读调度器时间轴；`cancel_cast` / `flush_cast` / 新施法先 `cancel_tag("cast")` 防旧任务误打新前摇 | 时序契约不变（330ms 整到 strike / 暂停冻结 / ×2 倍速 / flush 立即落实 / cancel 不留任务），`test_skill_cast_timing.gd` 全绿；新增 `test_scheduler_adopt.gd` 5 条验排程任务数 0↔1；golden 6/6 零像素差异 |

### 后续可迁（本轮刻意不动，理由见右列）

| 候选 | 位置 | 暂不迁理由 |
| --- | --- | --- |
| `StageSchema` 校验读 | `sim/stage_schema.gd` | 校验需要带回 JSON 语法错误信息原文给 `validate_stage_data` 输出，不能退化成 `{}`；不迁 |
| 存档读写 | `platform/save_store.gd` | 含写入/原子替换与槽位路由，不是资源缓存；不迁 |
| `GameRouter._schedule_scene_change` / `validate_route` 的 `load` | `view/game_router.gd` | 现有错误码/错误文案被 `test_game_router.gd` 断言；迁 `GameAssets.scene` 需同步改测试，收益低 |
| 音频 `load` | `view/sfx.gd`、`view/bgm.gd` | 音频播放路径涉及常驻节点与断点；保持零变化，后续可换 `GameAssets.audio` |
| 现有 RNG（商店抽卡 / 战斗 / 事件等） | `sim/run_loop.gd`、`sim/battle.gd` 等 | **不迁**：RNG 消耗顺序敏感，现有 seed 基线（`tests/fixtures/balance/`）不能变；新随机机制必须用命名流 |
| 顿帧 `await create_timer` | `view/vfx_impact.gd` | 顿帧计时器必须 `ignore_time_scale=true`（不受自己压出来的 0.05 影响）且带真实毫秒看门狗兜底，机制特殊，保留原样 |
| 调试页手写循环计时 | `view/debug/debug_vfx_lab.gd`、`view/debug/debug_motion_lab.gd` | 已是「页面 `_process` 手动步进 + `step_ms()` 单测」的可暂停/倍速/步进时间轴，且同帧推进 24 格 effect / rig 子时间轴；迁 `GameScheduler` 收益低，保留原样 |
| `scripts/validate_stage_data.gd` | `scripts/` | 已是 `StageSchema.validate_all()` 薄壳，无需改 |

## 5. 扩展点边界（随机策略 / 老虎机 / 第二关）

- **随机策略（老虎机「指定棋子 / 概率必出」）**：作为**新增策略对象**挂在货架生成之外，读取独立命名流
  （如 `RngStreams.stream(master_seed, "slot:%s:round_%d" % [stage_id, round_index])`），
  输出「候选/指定结果」交给商店层；不得调用 `RunLoop._rng` / 战斗 RNG，不改变默认抽卡路径的消耗次数。
  具体策略接口与数据表在下一篇设计文档定义，本篇只锁定边界：**现有流程默认行为不变，策略不命中时完全走旧逻辑**。
- **第二关 / 选关（已落地 2026-12-21）**：`data/stages/runs/stage_2.json` + `index.json` 追加 `stage_2`；`StageService.stage_ids()/all_stage_meta()/next_stage_id()`
  自动生效，解锁用 `GameSave` meta 的 `unlocked_stages`（`unlock_stage` 纯函数生成新 meta）；入口 `StageSelectScreen`（主流程 标题→带队人→选关）与路由 `stage_select`（`StageService.route_args(id)`）。
- **跨模块通知**：新页面/新服务用 `GameEvents` 的 StringName 事件解耦；订阅方记得在退出时 `unsubscribe`。
- **计时/演出编排**：需要暂停、倍速、可手动步进的新逻辑统一走 `GameScheduler`，不要新增 `Engine.time_scale` 依赖。
