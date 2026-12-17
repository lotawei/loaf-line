# 分件签名动作 Phase 1（P0）· 设计 + 数据契约

> 范围：把 24 只共用的「整图呼吸 / 挤压 / 前倾 / 旋转淡出」（`view/unit_motion.gd` + `data/vfx/flat_motion.json`）升级为**每只一套分件关键帧**（`data/anim/<unit_id>.json`），本单先交 4 只样板：**水獭毛巾（甩）/ 柯基摇摇（扭）/ 呼噜棉棉（睡）/ 鲸鱼浮浮（压）**，并把 schema、24 只动作家族铺开方案、第二阶段（前摇 / 命中 / 余韵）接口一次定清。
> 状态：**只交设计 + 数据**。不改 `view/`、`sim/`、`tests/`、`data/vfx/flat_motion.json`；解释器是下一单（契约见 §7、§10）。
> 素材依据：`art/units_flat/parts.json`（232 个拆件，8~11 件/只，256 单位空间 @2x，脚底基线 y=248）、`view/unit_card.gd`（棋盘立绘框 `ARENA_SPRITE = 104.0`，`SPRITE_SIZE = 112.0`，商店 `SHOP_SPRITE_SIZE = 48`）、`view/attack_lunge.gd`、`view/vfx_hit_feedback.gd`、`view/battle_fx.gd`、`view/run_demo.gd`（`BEAT_INTERVAL_SEC = 0.9`、`SKILL_HOLD_SEC = 1.4`）。

---

## 1. 为什么是「分件剪纸」，不是逐帧精灵 / 纯整图缩放

| 方案 | 能做到 | 做不到 / 代价 |
| --- | --- | --- |
| 逐帧精灵（旧 64×64 路径） | 任意形变、可画布褶 | 24 只 × 5 态 × 8~12 帧 × 512² 新美术 ≈ 1000+ 张新图；不能变速（×1/×2/×3 只能丢帧）；不能按状态打断 / 叠加；龙伟已经交付了 **232 个拆件**却在运行时从未使用 |
| 纯整图缩放（现状 `flat_motion.json`） | 呼吸、挤压、前倾、旋转淡出 | 只有「整只」一个自由度：**所有棋子做同一件事**；看不出是谁在动、在甩 / 在扭 / 在睡还是在压 —— 就是龙伟说的「没有棋子差异化」 |
| **分件剪纸（本单）** | 每只一套「部件轨道 + 关键帧」：头 / 臂 / 尾 / 耳 / 脚 / 道具 / 特效件各自绕 pivot 旋转 / 位移 / 缩放 / 淡出，父件带着子件走 | 单件是**刚性块**（布不会折、鳍不会弯）：必须尊重每只部件的可动半径（§2.5 实测校准），幅度不能拍脑袋写 |

分件方案的四个硬理由：

1. **素材已经在那**：`parts.json` 给了每个部件的 `rect`（256 单位空间）、`pivot`（建议旋转原点）、`z` 序、`optional` / `fx` 标记；`UnitArtFlat.load_part(unit_id, part)` 已有。运行时 0 新美术。
2. **一套 schema 服务 24 只**：部件命名有公共语汇（`body/head/arm_l/arm_r/ear_l/ear_r/tail/prop/face/belly/foot_*` + 每只 1~3 个专件如 `spout/cushion/neck/shell/log`），解释器只认 `rig.parent` 和轨道，不写死 unit_id。
3. **可与既有层叠加**：整图粗动（`root`）与单件细动（`head/arm_r/prop…`）分层；前冲位移仍归 `AttackLunge`、白闪 / 抖动仍归 `VfxHitFeedback`，分件只做**姿态与体积**。
4. **确定性**：整段动画是 `pose(state, t_ms)` 的纯函数（ms 时间轴 + 枚举 easing），暂停即停在当前采样帧，`t=0` 永远是合成图静帧（§3.5）。

代价（写清楚，下一单解释器按此兜底）：单件刚性、贴图是紧裁（`rect` 到 bbox 边），部件旋转 / 上抬会探出 256 画布 → 用 §2.4 的 **bleed 预算**约束，而不是禁止。

---

## 2. 104px 下什么幅度、什么时长能被看见

### 2.1 换算基准

- 棋盘立绘框 `s = ARENA_SPRITE × k = 104 × k` px（`k` = 行 `piece_scale` × 舞台缩放；`data/ui/arena_layout.json` 当前四行 `piece_scale` 都是 1.0，紧凑舞台 `stage_compact` 702×806 同尺度）。
- **1 单位 = 104 / 256 = 0.40625 px**（@104px）；1° = 0.0071 rad。
- 立绘框按 `pivot_feet.x` 对齐草垫中轴、按 `bbox` 最低点对齐脚底锚点（`UnitCard.arena_sprite_rect`），所以轨道里的坐标**全用 256 单位空间**，棋盘缩放 / 换行 / 紧凑舞台自动同步。

### 2.2 可读性阈值（本单 4 只 + 探针实测得出，24 只通用）

| 通道 | 104px 换算 | 「看得出来」的下限 | 本单实际取值范围 | 说明 |
| --- | --- | --- | --- | --- |
| `root` 位移 / `dy` | 1 u = 0.406 px | **≥ 12 u（5 px）** 才算「跳 / 沉」 | 2~9 u（1~3.7 px） | 只做重心 / 重量，不做位移（位移归 AttackLunge 14~46 px） |
| `root` 缩放（绕脚底） | 3% = 3.1 px 高度 | **≥ 2.5%** 才看出呼吸 | 呼吸 0.5~3.5%；压扁 0.80~0.88 | 竖向缩放绕 y=248：脚不浮空 |
| 部件旋转（杠杆 60 u ≈ 24 px） | 10° → 4.2 px；20° → 8.4 px | **≥ 10°** 明显 | 尾 ±34/20°；臂 30~90°；体 ±5~9°；头 ±8~16° | 短部件（手 20~35 u）要 ≥ 40° 或配 dx/dy |
| 部件 `dx/dy` | 1 u = 0.406 px | ≥ 10 u（4 px） | 毛巾 ±10 u；仓鼠爪 dx 14 / dy −16；头 dx −11 | 用于**同色肢体**（旋转会融进身体） |
| 部件缩放 | 1.1× ≈ 10% | ≥ 8% | 1.1~1.2× | 耳立高 1.2×、尾放大 1.18×、水柱压 0.55× |
| `alpha`（只用于 fx 件 / 可选口型件） | 0↔1 | 0.6 以下才看得出变化 | 0.35~1 | `mouth_open` 默认 `default_alpha=0`（见 §3.4） |

### 2.3 时长

- 60 fps 下 **3 帧 = 50 ms** 才起眼；峰值姿态至少停 **60~90 ms**；一个 one-shot 放 **3~5 个 beat** 最稳（2 个 beat 读成「抽一下」，6 个以上读成「拖」）。
- 现有战斗节拍：`BEAT_INTERVAL_SEC = 0.9 s`（一拍）、技能横幅 `SKILL_HOLD_SEC = 1.4 s`；`AttackLunge` 普攻 0.10+0.10+0.06+0.16 = **0.42 s**、技能 0.07+0.09+0.05+0.14 = **0.35 s**、受击后仰 0.07+0.04+0.12 = **0.23 s**。
- 本单时长表（全部落在上面窗口里）：

| 状态 | 水獭 | 柯基 | 呼噜棉棉 | 鲸鱼 | 允许范围 | 依据 |
| --- | --- | --- | --- | --- | --- | --- |
| `idle` 周期 | 2600 | 1200 | 3000 | 3600 | 1200~3600 ms | 扭要快（3.3 Hz）、睡要慢（0.33 Hz）、鲨 3.6 s 才「重」 |
| `attack` | 460 | 440 | 520 | 560 | 420~560 ms | ≤ 一拍 900 ms，与 AttackLunge 0.42 s 对齐 |
| `skill` | 820 | 760 | 900 | 1180 | 760~1200 ms | < 横幅 1.4 s，留出余韵 |
| `hit` | 380 | 380 | 420 | 400 | 360~420 ms | 与白闪 / 抖动同拍衰减，不拖到下一拍 |
| `faint` | 520 | 560 | 680 | 760 | 480~760 ms | 终值保持（`hold: true`） |

### 2.4 bleed 预算（部件探出 256 画布）

部件图是紧裁，旋转 / 抬升必然探边 —— 用**预算**而不是「禁止」来约束（`bleed_check.py` 逐 10 ms 采样、取部件 rect 四角）：

| 方向 | 预算 | 换算 @104px | 为什么安全 |
| --- | --- | --- | --- |
| 上 | 24 u | 9.8 px | 血条在立绘框上方 10~15 px（`ay−117..−112`）；立绘框顶 = `ay − 104×ink_bottom/256`（水獭 ink_bottom 251 → 框顶 ant `ay−102`，余量 ≈ 10 px）。**分件容器必须 `clip_contents = false`**（棋盘卡待机本就 false；`AttackLunge` 冲刺期也会临时放开） |
| 左右 | 40 u | 16 px | 草墩间距：后排 `u=0.27/0.50/0.73` → 161 px，立绘 104 px，相邻留白 57 px；前排 182 px |
| 下 | 16 u | 6.5 px | 草垫 / 脚下椭圆投影，纯装饰 |
| `idle` / `faint` 终值 | 收紧到 上 6 / 左右 12 / 下 4 | ≤ 2.4 px | 注意 `idle` 的呼吸 / 摆尾都在 256 画布内或只探 1~2 px；`faint` 终值保持不越界 |

实测（`bleed_check.py` 当前 0 超限）：水獭 skill 顶 20 u、faint 左 23 u；柯基 skill 左 36 u（护前排向左侧倾）、顶 16 u；鲸鱼 attack 右 21 u；呼噜棉棉全在 20 u 内。

### 2.5 「同色肢体」铁律（读图探针实测，24 只通用）

- **水獭 `arm_r`**：−30° 融进棕色身体 / 尾巴；**−60°~−90° 才在绿底上出剪影**；−120° 又融进棕色脑袋。→ 可读窗口 **−60°~−92°**。
- **水獭 `prop`（整条毛巾一件）**：绕颈 ±8° 还像围着；**±12° 领口脱颈**。→ 甩毛巾靠「臂大弧 + 毛巾 × 位移 10 + 旋转 8 + 纵向 1.06~1.07」合成，不靠大角度。
- **柯基 `tail`**：**−35° 是最清楚的翘尾**（−46° 反而贴回身体）；`+25°` 是垂尾。`arm_l/arm_r` 外展 ±25° 可读，**内收 −28/+28 会糊成一团**。耳尖 y=5（几乎贴顶）→ **不能向上拉伸 / 大角度根旋转**。
- **呼噜棉棉**：无独立头 → `face` 只是五官带，`face.rot +8°` 读成「歪头」；`arm_r` 只在 **±30°** 可读（−60° 消失），所以抓挠用 **dx 14 / dy −16**；`fx_zz` 在右上角（x 212..248, y 2..76）→ 只能小漂移 + 淡出，不能向上 / 向右大动。
- **鲸鱼**：`arm_l +` / `arm_r −` 才是**向外摊开**（反向会把鳍折进肚子，像坏掉）；`spout` 顶 y=8 → **上升只做平移、不能向上放大**（腾起时 body 先压窄 `1.06×0.94` 再上浮 7 单位）；`cushion` 与 `body` 同为 `root` 子件 → 压力让 cushion 独立压扁，而不是跟着 body 沉下去。

---

## 3. schema 规范（`unit_anim/1`）

文件：`data/anim/<unit_id>.json`（2 空格缩进；关键帧 / 部件表一行一条，便于 diff）。

### 3.1 顶层

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `schema` | string | `"unit_anim/1"`，解释器据此拒收 / 回退 |
| `id` / `name` | string | = `data/units/<id>.json` 的 id / 中文名 |
| `family` | string | 动作家族：`whip / wiggle / doze / press / tuck / flop / sway / present`（§6） |
| `signature` | string | 签名动作一句话（水獭「甩毛巾」/ 柯基「摇屁股」/ 呼噜棉棉「困到冒泡」/ 鲸鱼「重压躺平」） |
| `note` | string | 设计说明（给人看，解释器忽略） |
| `unit_space` / `baseline_y` | number | 256 / 248（= `parts.json.meta`） |
| `rest` | object | `{"state": "idle", "t_ms": 0}`：**截屏 / 暂停 / 初始化** 都取这一帧 = 静态合成图 |
| `rig` | object | `root.pivot` = `parts.json.pivot_feet`；`parts[<name>] = {parent, pivot, z, default_alpha?, fx?}` |
| `states` | object | `idle / attack / skill / hit / faint` 五个必备键 |

`rig.parts` 的 `parent` 是**层级**（父件矩阵作用到子件），`z` 是**绘制序**（= `parts.json` 的 `z` 下标，与 parent 无关）。本单 4 只的挂法：

| 单位 | 根的子件 | 键的层级（→ 表示 parent） |
| --- | --- | --- |
| 水獭 | `tail, foot_l, foot_r, body` | `prop→body`，`head→body`，`ear_l/ear_r→head`，`arm_l/arm_r→body` |
| 柯基 | `tail, foot_l, foot_r, body` | `arm_l/arm_r→body`，`head→body`，`mouth/mouth_open→head`，`ear_l/ear_r→head` |
| 呼噜棉棉 | `body, foot_l, foot_r, fx_zz` | `belly/face/ear_l/ear_r/arm_l/arm_r→body`（没有 head，`face` 就挂在 body 上） |
| 鲸鱼 | `cushion, body, fx_zz` | `belly/arm_l/arm_r/face/spout/tail→body`，`towel→tail`（毛巾搭在尾鳍上，跟着甩） |

> 解释器只信 `rig.parts[*].parent`：不要写死 `head→body`，否则呼噜棉棉（无 head）和鲸鱼（`towel→tail`）就走不通。

### 3.2 状态

| 字段 | 适用 | 说明 |
| --- | --- | --- |
| `loop` | idle | `true`；其余状态省略（one-shot） |
| `period_ms` | loop | 周期；`t = elapsed_ms % period_ms` |
| `duration_ms` | one-shot | 状态总长；到点：若 `hold` 为真 → **保持末帧**（`faint`），否则 → 回 `idle` t=0（末关键帧必须回到静止值，所以切换无跳变） |
| `hold` | faint | `true`：末帧保持到 `reset()`（= 现有 `_settled` 语义） |
| `tracks` | 全部 | `{部件名或 "root": [关键帧…]}`；没写的部件 = 该状态全程静止 |
| `note` | 全部 | 设计说明（忽略） |
| `cues` | 可选（本单 attack/skill/hit 有） | `[{"t_ms": 390, "id": "release"}]`：**给 VFX / 音效 / 第二阶段的时间钩子**，解释器只读不猜 |
| `phases` | 可选（本单 skill 有） | `[{"name": "windup", "from_ms": 0, "to_ms": 330}, …]`：分段（§8），Phase 1 解释器可整体忽略 |

### 3.3 关键帧（轨道内）

```json
{"t": 400, "rot": -8, "dx": 10, "dy": 0, "scale": [1, 1.06], "alpha": 1.0, "ease": "out_cubic"}
```

| 字段 | 缺省 | 单位 / 方向 |
| --- | --- | --- |
| `t` | 必填 | ms，从状态开始算；同一轨道严格递增 |
| `rot` | 沿用上一个关键帧 | 度，**屏幕坐标顺时针为正**（Godot `rotation_degrees` 同向；y 向下） |
| `dx` / `dy` | 沿用 | 256 单位空间，x 向右、y 向下 |
| `scale` | 沿用 | `[sx, sy]`，乘在 pivot 上 |
| `alpha` | 沿用（首帧 = `default_alpha` 或 1） | 0..1，沿层级**相乘** |
| `ease` | `linear` | 只作用于**到达本关键帧的那一段**；`t=0` 的首帧没有 ease；纯「保持帧」（值同上一帧）可省略 |

**稀疏通道**（After Effects 同款）：每个字段各自独立成键。某关键帧只写 `rot`，则 `dx/dy/scale/alpha` 各自继续按自己上一个关键帧的值走；某通道在轨道的首个关键帧之前 = 静止值（`rot/dx/dy = 0`、`scale = [1,1]`、`alpha = default_alpha`）；最后一个关键帧之后 = 保持末值（`loop` 状态里要求末关键帧落在 `period_ms` 且回到静止值）。

**合成公式**（unit 空间，y 向下）：

```
local(P) :  p' = pivot + R(rot) · S(scale) · (p − pivot) + (dx, dy)
global   :  M(P) = M(parent) · local(P)        （root 的 parent 是单位矩阵，pivot = rig.root.pivot）
alpha(P) = alpha(parent) × alpha_local(P)
```

`root` 就是「整图粗动」（轨道名 `"root"`，绕 `pivot_feet`）；单件是「细动」，两层天然叠加。`rot` 用度、`scale` 用比例，不写别的单位。

**easing 枚举（10 个，闭集）**：`linear`、`in_quad`、`out_quad`、`in_out_quad`、`in_cubic`、`out_cubic`、`in_out_cubic`、`in_out_sine`、`back_out`、`hold`。定量定义（`p∈[0,1]`）：

```
in_quad p²           out_quad 1−(1−p)²          in_out_quad 2p² / 1−(−2p+2)²/2
in_cubic p³          out_cubic 1−(1−p)³         in_out_cubic 4p³ / 1−(−2p+2)³/2
in_out_sine −(cos(πp)−1)/2
back_out 1+c3(p−1)³+c1(p−1)², c1=1.70158, c3=c1+1
hold 0（整段停在段首值，到本关键帧才跳过去）
```

### 3.4 可选部件与口型替换

- `rig.parts["mouth_open"].default_alpha = 0`：它是一张叠在最上面的张口件；不写它的轨道 = 永远不显示。
- 要张嘴时只写 `mouth_open` 的 `alpha` 轨道（0→1→0）；它盖住闭口件 `mouth`，不需要「显隐切换」API。
- `fx_zz` 同理可以淡出（呼噜棉棉 skill / faint、鲸鱼 faint）。
- `fx` 标记（`fx_zz`）= 深底导出色 `#FFF6E2`；浅底（羊皮纸卡）由解释器染 `#8A6642`（`art/units_flat/README.md` 既有约定），**不在 schema 里写颜色**。

### 3.5 行为契约

| 规则 | 说明 |
| --- | --- |
| 纯函数 | `pose(unit, state, t_ms)` 只看数据与 t，不用随机数 / 物理 / delta 累积误差 |
| 暂停 = 初始态 | `SceneTree.paused` 时不 advance，渲染停在最后一次写入的帧；**截图前 `reset()` 一律写 `rest`（idle t=0）**，此刻所有 `rot/dx/dy=0, scale=1, alpha=default_alpha` → 与静态合成图逐像素一致 |
| 变速 | run_demo 的 ×1/×2/×3 继续走 `UnitMotion.speed_scale`：`t_ms += delta × 1000 × speed_scale` |
| 幂等 | 同状态重复 `play(s, force=false)` 不重启（既有 `UnitMotion.play` 语义） |
| 被打断 | 任意状态可直接切到另一状态：从新状态 t=0 起播（t=0 = 静止值，所以不会从半空姿势跳起） |
| 未写轨道的部件 | 该状态全程静止值（不会「忘归零」——每个状态自成闭环，不跨状态叠残留） |

### 3.6 无数据回退

```
func rig_for(unit_id):
    anim = load("res://data/anim/%s.json" % unit_id)   # 缺失 / 解析失败 / schema 不符 → null
    if anim == null: 用现有 UnitMotion（flat_motion.json 五态）
```

- `data/anim/` 里没有的 20 只 → 现有 `unit_motion.gd` + `flat_motion.json`，**行为逐字节不变**，不报错、不警告（最多 `print_verbose`）。
- 文件存在但坏（JSON 错、schema ≠ `unit_anim/1`、缺五态、轨道引用了未知部件）→ 同一路径回退到 `flat_motion`；**不允许半套数据上屏**（校验器见 §9，运行期再做一次轻量检查：`rig` 里每个 part 都在 `UnitArtFlat.unit_meta(unit_id).z` 里）。
- 回退时 `flat_motion` 的既有分工（hit 压扁、faint 旋转 90° 摊平……）原样保留。

---

## 4. 与现有表现层的分工（不许双动 / 双抖 / 抢戏）

| 层 | 负责 | 不负责 | 代码 |
| --- | --- | --- | --- |
| **分件 rig**（本单 `data/anim/*.json`，下一单解释器） | 棋子**姿态 / 体积 / 表情件**：转体、抬臂、甩尾、压扁、张嘴、部件淡出 | 卡片位移、卡片旋转、白闪、颜色压暗 | 新 `PartsRig`（挂 `VBoxContainer/Sprite` 下，替代 `UnitMotion` 写 scale/rot/modulate 的那部分） |
| **AttackLunge** | 卡片**位移**：普攻前冲 14~46 px（0.10 蓄 + 0.10 冲 + 0.06 停 + 0.16 回）、技能前探 10~32 px、受击后仰 8~22 px | 任何姿态 | `view/attack_lunge.gd` |
| **VfxHitFeedback** | 受击**白闪**（加色层）+ **卡片抖动**（`jitter_px` / `jitter_deg`，2 个来回）+ 歪斜 + 伤害数字入场（配方 `impact` 块给数） | 立绘内部形变（它只碰卡片 position/rotation 与叠层） | `view/vfx_hit_feedback.gd` |
| **status 状态签 / 技能横幅** | 文字标签（`VBoxContainer/Status`）、`SkillBanner.show_cast()`（存续 1.4 s） | 姿态 | `view/skill_banner.gd` |
| **VFX 配方（几何层）** | `wet_slash / shield_ping / yawn_puff / lay_glow` 等 24 个技能特效、`impact_burst` 等 | 部件旋转 | `view/vfx_layer.gd`、`data/vfx/*.json` |
| **BattleFx 染色** | `sprite.self_modulate`：倒地 `(0.55,0.55,0.55)`、其余白 | alpha（alpha 走 `modulate`，与 `self_modulate` 相乘） | `view/battle_fx.gd` |

**硬规矩（本单数据已按此写）**：

1. **root 位移 ≤ 16 u（6.5 px）**：水獭 skill 蓄力 `dx −6` / 甩出 `dy −5`、鲸鱼 attack 起跳 `dy −2` → 砸落 `dy +4`——只做重心 / 重量，绝不模仿 `AttackLunge` 的 14~46 px 位移；`AttackLunge` 照旧负责「谁打谁」。
2. **hit 不写 `root` 旋转、不写卡片位移**（鲸鱼 hit 只 `dy 3` / `dx 3` 的沉一下）：抖动 / 歪斜归 `VfxHitFeedback`，同一拍只抖一次；rig 只做「身体被压扁 + 头偏 + 耳 / 臂弹开」。
3. **faint 的淡出**写在各件 `alpha`（= `modulate.a`，沿层级相乘），`BattleFx` 的 `self_modulate` 压暗照旧，两者相乘 → 与现有 `flat_motion` 的 `alpha 0.55` 观感一致；`faint` 终值保持（`hold: true`）。
4. **skill 时长 ≤ 1.2 s**，在 `SkillBanner` 1.4 s 存续期内收完；`faint` / `hit` / `attack` 都不跨拍（< 0.9 s）。
5. **嘴 / 表情件只归 rig**：`mouth_open` 的 alpha 轨道是唯一的口型开关，VFX 层不许再贴嘴。
6. **同一属性只有一个写入者**：解释器产出一棵 `Transform2D + modulate` 数组而不是去写 `Sprite` 节点；`sprite.scale/rotation` 归 `UnitMotion` 旧路径（回退时）；两者禁止同时启用。

**普攻时间线（0~460 ms，以水獭为例）**：

```
rig     : 0 ─ 90 蓄(体-6°/臂-28°/毛巾右8) ─ 170 甩(体+8°/臂-86°/毛巾左10) ─ 310 余震 ─ 460 回中
lunge   : 0 ─ 100 后拉(0.25×dist) ─ 200 冲到最远 ─ 260 停 ─ 420 回位
hit链   : （命中那一拍由 VfxHitFeedback 白闪 + 抖动起跑；rig 在受击方 hit 态 0~380 压扁/偏头）
```

---

## 5. 四只样板

> 每只下面给出「性格一句话 → 动作语言 → 五态时长表 → 关键帧表（部件 / 时间 / 目标值 / 曲线）」。**完整关键帧在 `data/anim/<id>.json`**（本表是骨架，数值与 JSON 一致；`→` 即一段 ease）。

### 5.1 水獭毛巾 `otter_towel` — 甩（whip）

**性格**：热心又爱显摆，手里有块湿毛巾就要甩给人看。
**动作语言**：肩膀（body）拧 → 右大臂（arm_r −34 → −90，绿底上出剪影的那条弧）→ 毛巾（prop 绕颈 ±8° + 横向 10 单位 + 纵向拉到 1.06/1.07）**三段错峰**；尾巴永远反相配重。
**签名**：`甩毛巾`（技能「湿毛巾」，`wet_towel`，`vfx: wet_slash`；3★ 是两甩 → skill 里就有两甩）。

| 状态 | 时长 | 关键帧表 |
| --- | --- | --- |
| `idle` | 2600 loop | `root.scale` 0 `[1,1]` → 1300 `[0.99,1.035]` in_out_sine → 2600 `[1,1]`；`tail.rot` 650 `+10` → 1950 `−7`（in_out_sine）；`prop.rot` 650 `−5` → 1950 `+4`；`head.rot` 650 `−2.5` → 1950 `+2.5`；`arm_r.rot` 同步 `∓5`；`ear_l/ear_r.dy` 1700/1740 `0` → 1760/1800 `−3` out_quad → 1880/1920 `0` back_out（眨耳） |
| `attack` | 460 | `body.rot` 0→90 `−6` out_quad →170 `+8` out_cubic →310 `−2` →460 `0`；`arm_r.rot` 90 `−28` →170 `−86` →300 `−46` →460 `0`；`prop`: 90 `rot −6, dx +8` → 170 `rot +8, dx −10, scale [1,1.06]` → 300 `rot −2, dx +4` → 460 静止；`arm_l.rot` 170 `+26`；`head.rot` 90 `+6` →170 `−7`；`tail.rot` 90 `−10` →170 `+16`；`root.dy` 90 `+2` →170 `−4`；耳 `dy` 90 `+2` →170 `−4`；cue `swing@150` |
| `skill` | 820 | **windup 0~330**：`body.rot` 280 `−9`（scale 1.03×0.96）→ `root.dx` 280 `−6` → `prop` 280 `rot +8, dx −10` → `arm_r.rot` 280 `−34` → `head.rot` −10 → `tail.rot` −14。**strike 330~480**：400 `body.rot +8`（0.97×1.04）、`root dx +2, dy −5`、`arm_r.rot −90`、`prop rot −8, dx +10, scale [1,1.06]`、`head.rot +8`、`tail +18`、耳 `dy −4`。**follow 480~640**：520 `prop rot +6, dx −8`、`arm_r −70`、`body −4`；**recover 640~820**：640 `prop rot −2, dx +2`、`arm_r −36` → 820 全静止。cues `release@390`、`flick2@520` |
| `hit` | 380 | `body` 70 `rot +6, scale [1.10,0.88]` out_quad → 190 `rot −3, scale [0.97,1.03]` → 280 `[1.01,0.995]` → 380 静止；`head.rot` 70 `−14`；`arm_l.rot` 70 `+40`、`arm_r.rot` 70 `−52`（都在绿底上出剪影）；`prop` 70 `rot +8, dx −8` → 200 `rot −5, dx +4`；`tail.rot` 70 `+20`；耳 `dy` 70 `+5` |
| `faint` | 520 hold | `root` 520 `rot −8, dy +2, scale [1.04,0.88], alpha 0.58` out_cubic；`head.rot −26`；`arm_l +42` / `arm_r −48`；`prop rot +6, dy +4, scale [1,1.04]`（毛巾滑下来一点）；`tail −20`；`body.rot +5`；耳 `dy +4`；脚 `dx ∓5`（外撇） |

### 5.2 柯基摇摇 `corgi_wiggle` — 扭（wiggle）

**性格**：没心没肺的憨憨，**屁股比嘴诚实**。
**动作语言**：尾（`tail` 翘 −34° ↔ 甩落 +20°）+ 臀（`body` 绕中心 ±5°、左右挪 ±4、宽窄 ±2.5%）反相，**头反向稳 ±3°**（脸朝前不动，反差萌）；耳朵 ±7° 跟着甩。攻击 = 蹲（1.09×0.86）→ 弹窄（0.93×1.0）+ 头前顶 + 张嘴；技能 = 重心左移沉身、头左偏 −16°（左移 11）、耳立高 1.2×、尾翘 −36°+放大 1.18 快摇两下（−42↔−14）。
**签名**：`摇屁股`（待机）；技能「摇尾巴吸伤」，`tail_guard`，`vfx: shield_ping`，trigger `on_front_ally_hit`。

| 状态 | 时长 | 关键帧表 |
| --- | --- | --- |
| `idle` | 1200 loop | `tail.rot` 150 `−34` → 300 `0` → 450 `+20` → 600 `0`（750/900、1050/1200 重复一轮）in_out_sine；`body` 150 `rot −5, dx −4, scale [1.025,0.985]` → 450 `rot +5, dx +4, scale [0.985,1.015]` → 600 回中（两轮）；`head.rot` 150 `+3` → 450 `−3`（反相）；`ear_l.rot` 200 `−7` → 600 `+7`，`ear_r` 镜像；`arm_l/arm_r.rot` 300 `±4` → 900 `∓4` |
| `attack` | 440 | `root.dy` 80 `+4` → 160 `−3` → 300 `0`；`body` 80 `rot −4, scale [1.09,0.86]` → 160 `rot +6, scale [0.93,1.0]` → 300 `[1.03,0.97]` → 440 静止；`head` 80 `rot +7, dy +3` → 160 `rot −8, dy −5` → 300 `0`；`arm_l/arm_r.rot` 80 `+26/−26` → 160 `−16/+16` → 300 `±4`；`ear_l/ear_r.rot` 80 `+6/−6` → 160 `−25/+25` → 320 `+8/−8`；`tail.rot` 80 `+10` → 160 `−34` → 300 `+14`；`mouth_open.alpha` 130 `0` → 160 `1` → 290 `1`(hold) → 340 `0`；cue `bite@160` |
| `skill` | 760 | `root` 220 `dx −5, dy +4`（hold 到 560）→ 760 回中；`body` 220 `rot −7, scale [1.06,0.91]` → 340 `rot −6, scale [1.04,0.94]`（hold 到 560）；`head` 180 `rot −16, dx −11` → 340 `rot −13, dx −9`（hold）；`ear_l/ear_r` 180 `rot ±8, scale [1,1.2]`（hold）；`tail` 180 `rot −36, scale [1.18,1.18]` → 260 `−42` → 340 `−14` → 420 `−42` → 500 `−14` → 560 `−36` → 760 `0, [1,1]`；`arm_l/arm_r.rot` 220 `+24/−24`（hold）；`foot_l/foot_r.dx` 220 `∓8`（hold）；cue `guard@220` |
| `hit` | 380 | `body` 60 `rot +4, scale [1.08,0.92]` out_quad → 170 `rot −3, [0.97,1.03]` → 260 `[1.01,0.995]` → 380 静止；`head.rot` 60 `+8` → 180 `−4`；`ear_l/ear_r.rot` 60 `−10/+10` → 200 `+5/−5`；`tail.rot` 60 `+16` → 200 `−5`；`arm_l/arm_r.rot` 60 `+30/−30`；`mouth_open.alpha` 70 `0` → 100 `0.9` → 190 `0.9`(hold) → 240 `0`（叫一声） |
| `faint` | 560 hold | `root` 560 `dy +5, scale [1.06,0.86], alpha 0.58` out_cubic（**不做根旋转**：耳尖 y=5 会裁顶）；`head.rot +10`；`ear_l/ear_r.rot −16/+16`；`tail.rot +14`；`arm_l/arm_r.rot +26/−26`；`mouth_open.alpha` 300 `0` → 380 `0.85`（吐舌，保持） |

### 5.3 呼噜棉棉 `snore_cotton` — 睡（doze）

**性格**：天塌了也要睡，困到冒泡。
**动作语言**：**慢半拍**（所有 beat 间隔 ≥ 120 ms，时长比其他只长 10~20%）；`body` 纵向慢呼吸 1.055（`belly` 再鼓 1.04）；`face` 只是五官带 → 歪头 = `face.rot 0→6→8→4→0`；`fx_zz` 右上角漂一漂、淡一淡；攻击是「慢、拖、但看得见」的单爪：`arm_r` **dx +14 / dy −16** 抬起 → **dx −12 / dy +4** 拍在肚皮上（旋转 ±30° 只在 ±30 内可读）；技能 = 吸气上拔（0.92×1.085、face 拉长 1.14 后仰 −12°、双耳后压 ±30°、双臂 ±34° 外移 6、belly 1.14×0.84）→ 泄气 1.06×0.90，Zz 被吹灭。
**签名**：`困到冒泡`；技能「打哈欠」`yawn`，`vfx: yawn_puff`，trigger `after_basic_attack`。

| 状态 | 时长 | 关键帧表 |
| --- | --- | --- |
| `idle` | 3000 loop | `body.scale` 1500 `[1.04,1.055]` in_out_sine（`belly` 同步 1.035×1.04）；`face.rot` 700 `+6` → 1800 `+8` → 2600 `+4` → 3000 `0`；`ear_l.rot` 1500 `−4`；`ear_r.rot` 1500 `+4` → 1900 `+4` → 1960 `+12` out_quad → 2040 `−2` → 2160 `+4` → 3000 `0`（抖耳）；`arm_l/arm_r.rot` 1500 `∓4`；`fx_zz`: 0 `alpha 1, dx 0, scale [1,1]` → 1000 `rot −2, dx 2, 1.03, 1` → 2000 `rot 3, dx 4, 1.05, 0.6` → 2700 `rot 4, dx 5, 1.06, 0` → 3000 `满亮回位`（t=0 = 静帧满亮） |
| `attack` | 520 | `body` 160 `rot −5, scale [1.04,0.95]` → 360 `rot +6, scale [0.97,1.02]` → 460 `[1.01,0.995]` → 520 静止；`arm_r` 170 `rot −30, dx +14, dy −16, scale 1.1` → 250 `rot −34, dx +16, dy −18`（停一下）→ 340 `rot +30, dx −12, dy +4, scale 1.15`（拍下）→ 430 `rot 6, dx −2, dy 0` → 520 静止；`arm_l.rot` 160 `+8` → 340 `−8`；`face.rot` 160 `−6` → 340 `+7`；`ear_l.rot` 260 `−16` → 320 `+5`；`ear_r.rot` 340 `−6`；`fx_zz` 300 `rot +5, dx +2`；cue `swipe@340` |
| `skill` | 900 | **inhale 0~340**：`body` 340 `[0.92,1.085]` out_cubic → 640 `[0.94,1.075]` → 760 `[1.06,0.90]` → 900 `[1,1]`；`face` 340 `rot −12, dy −2, scale [1,1.14]`；`belly` 340 `[1.14,0.84]`；`ear_l/ear_r.rot` 340 `∓30`；`arm_l/arm_r` 340 `rot ±34, dx ∓6`；`foot_l/foot_r.rot` 820 `±10`；`fx_zz` 340 `alpha 1` → 560 `alpha 0, rot −5, dx −3, scale 0.92` out_cubic → 900 `回 1`；cue `puff@380` |
| `hit` | 420 | `body` 70 `rot +6, scale [1.11,0.87]` out_quad → 190 `rot −5, [0.96,1.03]` → 280 `rot +2, [1.01,0.99]` → 420 静止；`face.rot` 80 `+12` → 200 `−4`；`ear_l/ear_r.rot` 80 `∓20` → 220 `±5`；`arm_l/arm_r.rot` 80 `±32`；`fx_zz` 80 `rot −6, dx −3, scale 0.94` → 200 `rot 3, dx 0, 1.04`；`foot_l/foot_r.dy` 80 `−4` → 200 `0` |
| `faint` | 680 hold | `root` 680 `rot +8, dy +3, alpha 0.58` out_cubic；`body` 420 `rot +3, scale [1.09,0.82]`；`belly` 420 `[1.06,0.88]`；`face.rot +12`；`ear_l/ear_r.rot ∓26`；`arm_l/arm_r.rot ±26`；`foot_l/foot_r.dx ∓8`；`fx_zz` 300 `alpha 0, rot −5, dx −3`（Zz 熄灭，保持 0） |

### 5.4 鲸鱼浮浮 `whale_float` — 压（press）

**性格**：佛系躺平，心里有数；看着软，落下去最重。
**动作语言**：**重**——待机 3.6 s 才一个来回（`body` 上浮 5 单位、`cushion` 反向 1.06 回弹）；攻击先**缩身腾起**（`body` 压窄 1.06×0.94 同时上浮 7 + 根 −2 → 共 9 单位）再**加速砸落**（`in_quad`：body 1.13×0.82 下沉 9、坐垫独立压到 1.15×0.66、belly 1.15×0.80、水柱 1.17×0.80、鳍从外张 34° 收到 6°）；技能**摊成一张饼**（1.13×0.80 下沉 6、根 +5、鳍 +32/−32 外摊、尾 +24° 搭下、水柱压成 1.16×0.66 半透 0.8、Zz 淡到 0.35）；`towel` 挂 `tail` 上跟着甩。
**签名**：`重压躺平`；技能「无为而治」`lay_flat`，`vfx: lay_glow`（**头顶光晕由 VFX 层落，不在 rig 里**），trigger `as_action`，2 拍。（1★ 基础版练手；★3 等后续。）

| 状态 | 时长 | 关键帧表 |
| --- | --- | --- |
| `idle` | 3600 loop | `body` 1800 `dy −5, scale [1.01,1.005]` in_out_sine；`belly` 1800 `1.02×1.02`；`cushion` 1800 `[0.97,1.06]`；`face.rot` 1200 `+2` → 2400 `−2`；`arm_l/arm_r.rot` 1800 `±4`；`spout.rot` 900 `−3` → 2700 `+3`；`tail.rot` 1200 `−4` → 2400 `+3`；`towel.rot` 1200 `+5` → 2400 `−4`；`fx_zz` 1200 `rot 3, dx 2, 1, 1` → 2400 `rot −3, dx 4, 1.05, 0.6` → 3300 `dx 5, 1.06, 0` → 3600 满亮 |
| `attack` | 560 | `root.dy` 170 `−2` out_cubic → 300 `+4` in_quad → 420 `0`；`body` 170 `dy −7, scale [1.06,0.94]` → 300 `dy +9, scale [1.13,0.82]` → 420 `[0.99,1.03]` → 560 静止；`cushion` 170 `[0.99,1.03]` → 300 `[1.15,0.66]` → 420 `[0.98,1.06]`；`belly` 300 `[1.15,0.80]`；`arm_l/arm_r.rot` 170 `+34/−34` → 300 `+6/−6` → 420 `+16/−16`；`face.scale` 300 `[1.06,0.84]`；`spout` 170 `scale [1.08,0.90]` → 300 `dy +6, scale [1.17,0.80]` → 420 `dy −2, [1.03,1.03]`；`tail` 170 `rot −18, scale 1.08` → 300 `rot +24, [1.12,0.92]`；`towel.rot` 170 `+10` → 300 `−16`；`fx_zz` 300 `dy +4, rot −16, scale 1.12`；cue `slam@300` |
| `skill` | 1180 | **enter 0~420**：`root.dy` 420 `+5` out_cubic（hold 到 900）；`body` 420 `scale [1.13,0.80], dy +6`（hold 到 900）；`belly` 420 `[1.08,0.86]`；`cushion` 420 `[1.12,0.76]`；`arm_l/arm_r` 420 `rot +32/−32, dx ∓3, dy +4`；`face` 420 `[1.06,0.9]`；`spout` 420 `dy +6, scale [1.16,0.66], alpha 0.8`；`tail` 420 `rot +24, dy +8`；`towel.rot` 420 `−18`；`fx_zz` 420 `alpha 0.35, dy +4, rot 6`；**hold 420~900**（等 `lay_glow` 落下）；**recover 900~1180** 全部回中；cues `settle@420`、`rise@900` |
| `hit` | 400 | `root` 70 `dx +3, dy +3` out_quad → 200 `0`；`body` 70 `rot +5, dy +4, scale [1.11,0.87]` → 190 `rot −2, dy 0, [0.98,1.03]` → 280 `[1.01,0.995]` → 400 静止；`cushion` 70 `[1.11,0.80]` → 190 `[0.98,1.05]`；`arm_l.rot` 70 `+30`、`arm_r.rot` 70 `−10`（不对称：一边弹开）；`face` 70 `rot −6, scale [1.05,0.93]`；`spout` 70 `rot 12, dy −2, scale [1.10,1.06]`；`tail.rot` 70 `−18`；`towel.rot` 70 `+12`；`fx_zz` 70 `rot 14, dy −8`；cue `thud@70` |
| `faint` | 760 hold | `root` 760 `rot −4, dy +4, alpha 0.58`；`body` 500 `dy +10, scale [1.14,0.78]` out_cubic；`belly` 500 `[1.08,0.84]`；`cushion` 500 `[1.15,0.66]`；`arm_l/arm_r` 500 `rot +34/−34, dx ∓4, dy +6`；`face` 500 `[1.06,0.88]`；`spout` 500 `dy +6, scale [1.18,0.60], alpha 0.55`；`tail` 500 `rot +26, dy +8`；`towel.rot` 500 `−18`；`fx_zz` 380 `alpha 0, dy −8` |

---

## 6. 铺到 24 只：8 个动作家族 × 3 只

每只只写「自己的一套 `rig`（parent / pivot 照 `parts.json`）+ 五态轨道」；**家族 = 模板参数**，特例只在表里点一句。下一单可以先写「家族模板器」把 8 个模板展开成 20 份 JSON，再用 §9 的校验器 + storyboard 微调。

| 家族 | 一句话 / 读法 | idle 主部（周期） | attack 模板 | skill 模板 | 幅度模板（unit / 度 / 倍） | 成员（签名部件） |
| --- | --- | --- | --- | --- | --- | --- |
| **甩 `whip`** | 长道具抡圆了甩 | `prop` ±8° + 横向 10 + `tail` ±12°（2.4~2.8 s） | 臂 蓄 −30 → 甩 −88；`prop` 反向 dx ±10 + rot ±8 + 纵向 1.06 | **两甩**：windup 300~340 ms → 甩出 → 回手再甩一下 → 收 | 臂 60~90°（−60~−92 才出剪影）；prop 旋转 ≤ 8°、dx ≤ 10、scale ≤ 1.07；root dx ≤ 6 | `otter_towel`(prop 毛巾)；`beaver_grind`(log 木桩 + tail 拍水 + sweat)；`weasel_karma`(abacus 算盘 + tail 扫 + ash + wheel) |
| **扭 `wiggle`** | 身子左右扭、脸不动 | `tail` 上翘 ↔ 甩落（1.2~1.5 s，2~2.5 Hz）+ `body` 反相 ±5° / dx ±4 + `head` 反相稳 | 蹲 0.86 → 弹窄 0.93 + 头前顶 −5 dy + 张嘴 | 沉身侧倾 + 头偏 −16° / 移 11 + 尾卷 −36°×1.18 快摇两下 | 尾 −35°（甜点）/ +20°；体 ±5~7°；头 counter 3°；耳 ±7~8°（±25 极限） | `corgi_wiggle`(tail + mouth_open)；`fox_envy`(tail 大尾 + mouth)；`pony_misstep`(tail + splash + foot_l/r 踢) |
| **睡 `doze`** | 慢半拍，呼吸大 + 歪头 + 泡 | `body` 纵向 1.05~1.08（3.0~3.6 s）+ `face` 歪 6~15° + `fx_zz` 漂淡 | 单爪慢抬（dx 14 / dy −16）→ 拍下（dx −12）+ 体 ∓6° | 吸气上拔（0.92×1.085）→ 保持 → 泄气（1.06×0.90）；fx 件被吹灭 | 呼吸 5~8%；时长 ×1.15；beat ≥ 120 ms；`fx_zz` 只能 dx ≤ 5 / 不 dy 负 / rot ≤ 4（右上角贴边） | `snore_cotton`(body/belly/face/fx_zz)；`capybara_drift`(leaf 荷叶 ±8° + water + basin)；`owl_tilt`(head 歪 15° 加码 ±6° + eye_l/r 眨 + book) |
| **压 `press`** | 重，砸下去 / 摊平 | `body` dy ±5（3.2~3.8 s）+ 垫 / 容器件反向呼吸 | 缩身腾起 7~9 → `in_quad` 砸落（1.13×0.82）+ 垫件 1.15×0.66 + 道具外张 | 摊平 1.13×0.80 hold 450~500 ms（等几何光晕）+ 鳍 / 臂外摊 32° | 压 12~18%；垫 0.66~0.68；root dy ≤ 6；arm_l + / arm_r − 才是外摊 | `whale_float`(cushion + spout + arm_l/r + towel→tail)；`pig_fortune`(body 圆身 + bag 福袋 + fortune)；`badger_grit`(shield 盾 + body + mouth) |
| **缩 `tuck`** | 一缩 / 一躲 / 缩回壳里 | 慢呼吸 1.02 + 缩件 0.98↔1.0（2.6~3.4 s） | 短促探出（−10~15% 缩 → 弹回 1.04） | 缩进 0.72~0.86 + 遮挡件（沙 / 壳 / 颈）下沉，hold 一次 | 缩 15~25%；时长 380~520 ms；遮挡件 dy +10~14 | `ostrich_cover`(neck 颈 + sand 沙 + wing_l/r)；`snail_wait`(shell 壳 + base + eye_l/r 缩)；`snakehead_guard`(fry_l/r 小鱼苗躲 + fin_top + tail) |
| **摊 `flop`** | 一泄气摊成一张 | 塌 0.97 / 叹气慢摆（2.8~3.6 s） | 抬起 8% 再摊下（1.1×0.90） | 全身摊平：宽 +10~14% / 高 −20%，四肢外摊 | 摊 0.78~0.82 高；臂 / 腿外摊 25~40°；时长偏慢 700~900 ms | `possum_flop`(body + 四肢摊开 + head 歪)；`snake_extra`(coil 蛇身 + tail_tip + extra_foot + brush)；`shiba_sigh`(sigh 叹雾气 + head 垂 + ear 垂) |
| **摇 `sway`** | 左右 / 前后摆，道具跟着漂 | 整只 ±4° 或 `root` dx ±6（1.6~3.2 s）+ 道具反相 ±8~10° | 前仰 −10° → 前倾 +12° + 道具前摆 | 连摇 2~3 下（±10°，每下 180~220 ms）+ 道具甩 | 整只 rot ±4~8°；道具 ±12°；根 dy ≤ 4 | `sparrow_chorus`(fx_notes 音符 + tail + arm_l/r)；`dolphin_grace`(ring 圈 + pad + flipper + lotus 荷)；`squirrel_hoard`(piggy 存钱罐晃 + acorns + tail) |
| **递 `present`** | 把东西端 / 递出去 | 道具轻晃 ±3° + 呼吸 2.5%（2.4~3.0 s） | 双臂前送：dx ±12~18 + 前倾 6° | 举高 / 端稳（臂 rot 30~45°）hold + 抖 2 下（±6°） | 臂 dx 12~18 u 或 rot 30~45°；头 dy −3；时长 700~900 ms | `raccoon_balance`(basin 水盆 + apron + arm_l/r)；`hamster_cheek`(prop 零食 + head + ear_l/r 鼓腮)；`mole_blur`(shovel 铲 + snout + glasses + ghost 残影) |

**命名特例（解释器必须按 `rig.parent` / `rig.parts` 驱动，不要硬编码部件名）**：

- 没有 `head` 的：`snore_cotton`（`face` 挂 `body`）、`whale_float`（`face` 挂 `body`）、`dolphin_grace`（`face`）、`snakehead_guard`（`face`）。
- 没有 `arm_*` 的：`owl_tilt` / `ostrich_cover`（`wing_l/wing_r`）、`dolphin_grace`（`flipper`）、`snail_wait`（`arm` 单件）、`snakehead_guard`（`arm_r`）。
- 专件当「道具 / 结构」：`capybara_drift` 的 `leaf/water/basin`、`snakehead_guard` 的 `fry_l/fry_r`、`snail_wait` 的 `shell/clock/eye_l/eye_r`、`owl_tilt` 的 `eye_l/eye_r/fx_q`、`snake_extra` 的 `coil/tail_tip/extra_foot/brush`、`mole_blur` 的 `ghost`、`weasel_karma` 的 `wheel/abacus/ash` —— 都是普通部件，按 `parent` 挂：`towel→tail`、`fry_l/fry_r→root`（躲到 body 后面时 `body` 放大即可）、`eye_l/eye_r→head`。
- 一个可选件：`corgi_wiggle.mouth_open`（`default_alpha: 0`），其余 3 只没有口型件。

---

## 7. 性能 / 实现约束

1. **部件数 ≤ 12**（24 只实测 8~11 件，232 张；最重 11 件）。每只 rig 常驻节点 ≤ 12 个（TextureRect 或一个自绘 Control 各画 12 个 Quad）。
2. **每帧只改 transform**：`position / rotation / scale / modulate`（或一次 `Transform2D` 数组 + `queue_redraw`），**不重载贴图、不换材质、不新建节点、不跑 shader**；每个部件贴图只在 `attach` 时 `load_part` 一次，跨单位共享（同一张 `Texture2D`）。
3. **只在需要时算**：状态切换时把「本状态用到的部件」compiled 成 `[{node, channel_keys}]`；`advance(dt)` 只对**有轨道的部件**（4 只实测 6~10 条轨道 / 状态）求值；`idle` 暂停态直接跳过。104px × 12 件的实现成本远低于现有的 `VfxLayer` 粒子。
4. **`parts.json` 是唯一几何源**：`rig.pivot` / `z` 必须与它逐项相等（`validate_anim.py` 已校验）；`rect` 不进 JSON，由解释器在 `attach` 时从 `UnitArtFlat.unit_meta(unit_id)` 取。
5. **纹理过滤**：沿用 `UnitArtFlat.sync_filter`（linear + mipmap），不要 NEAREST；`fx_zz` 在浅底按 `#8A6642` 染。
6. **容器不裁切**：`Sprite` 节点 `clip_contents = false`（棋盘卡本来就不裁；`AttackLunge` 会在冲刺期放开，回位时按 `_clip_before` 还原——rig 不能改回 `true`）；立绘框 104×104 不变，rig 只负责把部件画在正确 transform 上（bleed 见 §2.4）。
7. **保留纯静态合成图回退**：`data/anim` 缺文件 / 坏文件 / schema 不符 → 旧 `UnitMotion` + `flat_motion.json`（§3.6）；`art/units_flat/units/<id>.png` 永远可用（列表卡、未接 rig 的卡、golden）。
8. **截屏 / 暂停**：`SceneTree.paused = true` 时 `_process` 不跑；`reset()` / 首次 `attach` 立即写 `rest` 帧（idle t=0）→ 与静态合成图一致。所有状态 `t=0` 都是静止值（唯一例外：`faint` 的终值保持，它本来就在 `t=duration_ms` 之后不再动）。
9. **速度倍率**：`UnitMotion.speed_scale`（×1/×2/×3）作为全局秒表倍率：`t_ms += delta * 1000 * speed_scale`；不要按帧计数。
10. **不碰 `sim/` / 数值 / 测试 / golden**：本单只加 `data/anim/*.json` 与本文；解释器落地时 `view/` 新文件 + 改 `unit_motion.gd` 是下一单的事。

---

## 8. 第二阶段（施法前摇 300~500 ms + 命中 + 余韵）接口（本单只定义，不实现）

**数据侧已经埋好**（4 只 skill 里都有 `phases` + `cues`）：

```json
"skill": {
  "duration_ms": 820,
  "phases": [
    {"name": "windup", "from_ms": 0, "to_ms": 330},
    {"name": "strike", "from_ms": 330, "to_ms": 480},
    {"name": "follow", "from_ms": 480, "to_ms": 640},
    {"name": "recover", "from_ms": 640, "to_ms": 820}
  ],
  "cues": [{"t_ms": 390, "id": "release"}, {"t_ms": 520, "id": "flick2"}]
}
```

**运行时约定（Phase 2 解释器只多读两个字段）**：

| 字段 | 用法 |
| --- | --- |
| `phases[]` | `name` 语义固定：`windup`（前摇，**300~500 ms** 档：短 300 / 中 400 / 重 500）/ `strike`（命中瞬间）/ `follow`（余韵，可省）/ `recover`（收势）。同名的 `to_ms` 就是下一段的 `from_ms`，首尾相接、总和 = `duration_ms` |
| `cues[]` | `t_ms` 到点触发 `rig.cue(id)` → 交给 `VfxLayer` / 音效 / 镜头震；`id` 是自由字符串（本单：`swing / bite / swipe / release / flick2 / slam / guard / puff / settle / rise / thud`） |
| 等待语义（Phase 2 才启用） | `rig.play_skill(unit_id)` 先放 `windup`；若运行时给该段挂 `wait_for = "impact"`（或 `hold_at_end: true`），到 `to_ms` 时**定格在 windup 末姿态**，等 `sim` 的命中事件回 `rig.release()` 再接着放 `strike → follow → recover`；超时（默认 600 ms）自动放行 |
| 与 `SkillBanner` | 横幅 1.4 s；本单 4 只 skill 820/760/900/1180 ms 已在窗口内；Phase 2 的前摇若拉长到 500，总长最多 1200+300=1500 需把最慢的鲸鱼压到 1100 或允许横幅 1.5 s |
| 与 VFX 物件层 | `cues.release` 对应 `data/skills/*.json` 的 `vfx`（`wet_towel→wet_slash` / `tail_guard→shield_ping` / `yawn→yawn_puff` / `lay_flat→lay_glow`）；`lay_flat` 的「头顶光晕」就是 `lay_glow` 在 `settle@420` 时落到头顶，rig 只负责摊平 |

**Phase 2 要做的事（不在本单）**：① 解释器支持 `phases` / `cues` / `wait_for`；② 24 只 skill 都补上 `phases`（目前只有 4 只）；③ `vfx_layer` 增物件层（落下的毛巾 / 光晕等）；④ 3★ 差分（`by_star` 已有 `wet_towel` 两甩 → 本单 skill 已给两甩节奏；`tail_guard` 3★ 两个前排 / 反伤可在 skill 里加第二段 `follow` 的摆尾）。

---

## 9. 自检与复现（产物在 `/Users/work/loaf-line-artifacts/motion-design/`）

| 文件 | 作用 |
| --- | --- |
| `build_anim2.py` | 4 只 JSON 的**生成器**（唯一数据源；改数值改这里再跑） |
| `validate_anim.py` | schema 校验：rig 与 `parts.json` 对齐（parent / pivot / z）、五态齐全、轨道部件存在、`t` 递增、ease ∈ 闭集、非 hold one-shot 末帧回静止、loop 末帧 = period 且回静止、phases/cues 合法 |
| `bleed_check.py` | 逐 10 ms 采样部件 rect 四角，按 §2.4 预算报越界（当前 0 超限） |
| `rig_eval.py` | 参考求值器 + PIL 渲染器（分件合成 = 本 schema 的「可执行参考实现」：矩阵合成、稀疏通道、10 个 easing、alpha 连乘） |
| `storyboard.py` → `storyboard_4x5.png` / `storyboard_104px.png` | 4 只 × 五态峰值静帧（256 px 单元 + 104 px 实尺） |
| `seq_debug.py` / `pose_probe.py` → `debug/*.png` | 逐态序列帧 / 单件探针（§2.5 的读图校准证据） |

验证命令：`python3 build_anim2.py && python3 validate_anim.py && python3 bleed_check.py && python3 storyboard.py`；`python3 -m json.tool data/anim/<id>.json` 全部通过。

---

## 10. 解释器最小能力清单（下一单的接口契约）

1. 读 `res://data/anim/<unit_id>.json`；缺失 / 坏 / schema 不符 → 回退旧 `UnitMotion`（`flat_motion.json`），不报错。
2. 从 `UnitArtFlat.unit_meta(unit_id)` 取部件 `rect / pivot / z`（**以 `rig.parts` 为准校验**：parent / pivot / z 一致），`load_part` 一次并缓存 Texture。
3. 建立层级：`global(P) = global(parent) · local(P)`；`local = T(dx,dy) · T(pivot) · R(rot) · S(scale) · T(−pivot)`（unit 空间，y 向下，顺时针为正）；alpha 沿链相乘；`root` 即整图（pivot = `rig.root.pivot`）。
4. 稀疏通道求值：按通道独立取关键帧（跨越式 hold），`ease` 作用于到达段，缺省 `linear`；t=0 前 = 静止值（`alpha` 取 `default_alpha`）；末帧后 = 保持；`loop` 取模、one-shot 到 `duration_ms` 收尾（`hold` 保持）。
5. 10 个 easing 的精确公式（§3.3）；`hold` = 段首值。
6. 状态机：`play(state, force)` 幂等 / 可打断；`advance(dt_ms)`；`reset()` 写 `rest`（idle t=0）；`held` 终值；`speed_scale` 倍率；可选 `phases/cues` 读取（Phase 1 可忽略）。
7. 写入方式：每部件只写 `transform`（position / rotation / scale）+ `modulate.a`；不动 `self_modulate`（`BattleFx` 的倒地压暗）、不写 `Sprite` 的容器裁切；`Sprite` 节点路径与 104 px 立绘框几何不变。
8. 不支持的能力（明确不做）：物理 / 弹簧 / 随机抖动 / 贴图帧切换 / 9-slice / shader / 逐帧表混用。
