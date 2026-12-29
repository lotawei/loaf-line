# UX Refresh v1：首页 / 带队人 / 我的（pen.dev 设计稿）

> 日期：2026-12-29 ｜ 设计源：`/Users/work/loaf-line-artifacts/ui-redesign/ux-refresh.pen`（3 帧横排：`Home 首页 v2` / `Leader 带队人` / `Profile 我的 v2`）
> 生成器：`/Users/work/loaf-line-artifacts/ui-redesign/build_ux_refresh.py`（数值即源，改数值重出 .pen）
> 导出：`home-v2.png` / `leader-v2.png` / `profile-v2.png`（均 720×1560，本目录）
> 沿用令牌：`docs/design/ui-redesign/design_tokens.json` 与 `home-codex-redesign.md`（森林底 + 暖纸洗色、纸卡无描边、只靠明度/透明度/投影分层、精灵 100% 不透明不压暗）

---

## 0. 目标与原则

1. **顶部控件「一把尺」**：同一行控件统一 64px 高、胶囊圆角 999 / 圆钮 32、统一阴影与 12px 间距；不再出现 66 头像 + 48 胶囊 + 16px 小字按钮混排。
2. **首页统计卡**：三张等宽卡（210×100）+ 统一图标圆底 + 22 号数字，信息层级一眼可读。
3. **带队人页**：对齐首页/图鉴的纸卡语言；去掉旧木框 + 上下弹簧，三张 664×356 卡填满屏幕；精灵放大到 184 并放在 196×220 纸底托上（不透明不压暗）；阶段信息做成 3 个回合小格，按钮统一为底部 124 高悬浮栏（返回 112×96 + 橙色主 CTA）。
4. **我的页**：把原来 892 之后约 500px 的大空洞填掉——新增「我的称号」真实数据展示卡（读 `stall_owned/stall_equipped`），四张卡（战绩/每日挑战/手记/我的称号）均分页面高度，信息密度与呼吸感平衡。
5. **无描边红线不变**：所有新元素 `border_width = 0`，不用分隔线；层级只靠底色、透明度、柔影。

---

## 1. 首页 `Home 首页 v2`

### 1.1 顶部栏（`HomeTopBar` x=28 y=44 w=664 h=72，垂直居中，两端对齐）

| 元素 | 尺寸 | 样式 |
|---|---|---|
| `HomeProfilePill`（等级+头像） | 高 64，圆角 999，padding x16/y6，gap 10 | 纸底 `#FFF6E6E6` + 柔影；内 `HomeAvatar` 52×52 圆底 `#FFF6E6` + `cat` 图标 28 `#B5784E`；`HomeLevelLabel` 22 号 700 `#3B2A28`：`Lv.12 小老板` |
| `HomeCoinPill`（金币） | 高 64，圆角 999，padding x18/y10，gap 8 | 同款纸底 + 柔影；`coins` 图标 28 `#D99A1E` + 数字 26 号 700 等宽 `#3B2A28`（示例 `1,260`） |
| `BtnSettings`（设置） | **64×64 圆形**，图标 `settings` 30 `#3B2A28` | 同款纸底 + 柔影（纯图标；游戏内保留无障碍文本/提示） |
| 右侧组 `HomeTopRight` | 横向 gap 12，垂直居中 | 金币胶囊 + 设置圆钮；整组贴右 |

- 三者高度统一 64；垂直中心线一致（y=44+36=80）；设置右缘 692 与屏幕右边距 28 对齐。
- 英文 `Settings` 不再撑宽按钮：图标钮宽度固定 64，天然兼容 en_US。

### 1.2 底部统计条 `HomeStats`（x=32 y=1274 w=656 h=100，横向 gap 12，三张等宽）

- 卡片：`#FFF6E6EB`，圆角 26，投影 `(0,6) blur 14 rgba(36,24,17,.10)`，padding x12/y10。
- 结构：上排 左「标签 19 号 600 `#6A4338`」+ 右「32×32 图标圆底 + 18 号图标」；下排 数值 32 号 700 `Noto Sans Mono` `#3B2A28`。
- 三张：`胜场`（`trophy` / `#EE8640` / 底 `#FFE3CC`）、`图鉴`（`book-open` / `#3A7A8C` / 底 `#DCEBE8`）、`最深`（`flag` / `#B5784E` / 底 `#FFF6E6CC`）。
- 数值示例：`46`、`18 / 24`、`6 回合`；实际仍由 `_home_data()` 真实数据驱动，滚动器逻辑不变。
- 与上方次按钮（y=1158..1258）留 16px，与底部 TabBar（y=1396）留 22px。

### 1.3 其他

- 新增 `TitlePlaque`：x=222 y=120 w=276 h=88，纸卡 `#FFF6E6F2` 圆角 26 + 柔影，`趴趴战线` 40 ZCOOL + `Loaf Line` 16 500；替代原来的重木框观感，与整套纸卡统一。
- 老板娘 / 气泡 / 主 CTA / 继续·今日挑战 / TabBar 均沿用既有设计（未改坐标与结构）。

---

## 2. 带队人 `Leader 带队人`

### 2.1 Header（x=28 y=44 w=664 h=108）

- 左：`带队人` 56 ZCOOL `#3B2A28`；副标题 `选一位搭档，开启不同的开局节奏` 22 号 500 `#6A4338`。
- 右：`LeaderCountPill`「3 位可选」纸胶囊（高约 44，圆角 999，`cat` 图标 22 橙 + 20 号 700）纸底 + 柔影。

### 2.2 三张带队人卡（x=28 w=664 h=356，y=166 / 538 / 910，卡间距 16，圆角 36）

- **未选**：纸底 `#FFF6E6F2`，投影 `(0,6) blur 16 rgba(36,24,17,.13)`。
- **已选**：暖橙纸底 `#FFEAD9`，橙棕投影 `(0,10) blur 26 rgba(180,86,31,.34)`；右上 `已选` 橙胶囊（`check` 18 + 18 号 700 纸字），绝对定位 x≈548 y=20；无描边。
- 卡片内容（左 196 + gap 16 + 右弹性）：
  - **左列 `LeaderMark`**：`LeaderSpritePlate` 196×220 圆角 32 纸底（已选 `#FFF6E6D9` / 未选 `#EAD3AE80`）+ 184×184 精灵（`contain`，原图不透明不压暗）；下方 `起始 · <伙伴名>` 纸胶囊（`cat` + 18 号 700）；再下 `推荐 · <羁绊>` 小胶囊（`moon`/`sparkles`/`droplet` + 17 号 600）。
  - **右列 `LeaderInfo`**：名字 40 ZCOOL + 定位短句 21 号 600 `#6A4338`；`被动` 框（`#FFF6E6AA`，圆角 20，`sparkles` 22 橙 + 19 号正文，最多 2 行）；`成长阶段` 框（`#EAD3AE66`，圆角 22）：标题行 18 号 700 + `阶段详情` 小胶囊（`chevron-down` 18），下面 3 个 `fill_container` 小格（`#FFF6E6CC`，圆角 16，内 `第 N 回合` 14 号 600 + 阶段名 18 号 700）。
- **状态**：点击卡选中（不变更布局）；折叠状态下 3 小格即摘要；点 `阶段详情` 展开 3 行完整文案（`SkillInfoCopy.leader_stage_rows`），按钮文案/箭头切换 `展开/收起`（`leader.stages_toggle/collapse`），展开卡可在卡内滚动或按原逻辑增高（实现时二选一并补测试）。
- 真实数据来源：`data/leaders/*.json` 的 name/blurb/starter/affinity.habits/stages + `SkillInfoCopy`，文案全部走 `I18n.content_text("leaders", …)`。

### 2.3 继续入口 `BtnLeaderContinue`（x=32 y=1280 w=656 h=72，仅当有断点存档时显示）

- 纸底 `#FFF6E6E6`，圆角 28，柔影；`rotate-ccw` 26 + `继续上一局 · 第 2 站` 24 号 700 + `chevron-right` 24；内边距 x16/y12。

### 2.4 底部操作栏 `LeaderBottomBar`（x=32 y=1396 w=656 h=124，圆角 44，纸底 `#FFF6E6F7` + 柔影，padding x12/y14，横向 gap 12）

- `BtnLeaderBack`：112×96，圆角 30，`#F7E8CE`，`arrow-left` 30 + `返回` 24 号 700。
- `BtnLeaderGo`：fill 剩余宽（≈468×96），圆角 32，渐变 `#F7B065 → #EE8640`，投影 `(0,8) blur 20 rgba(180,86,31,.34)`，`swords` 36 + `出发` 42 ZCOOL 纸色。
- **禁用态**（未选带队人）：按钮底 `#EAD3AE`，图标/文字 `#9A8470`，无投影；文案保持 `出发`（或按 i18n `leader.pick_hint`），点击不触发；选中任一卡后恢复橙色渐变。

---

## 3. 我的 `Profile 我的 v2`

Header（x=28 y=44 w=664 h=108）：左列 `我的` 56 ZCOOL + 当前佩戴称号小胶囊（`crown` 20 橙 + 20 号 700，纸底 `#FFF6E6E6`，未佩戴不占位）+ 副标 `你的战线小档案` 22 号 500；右侧 72×72 圆头像（纸底 + `cat` 36 `#B5784E`）。

四张主卡（x=28 w=664，圆角 32，纸底 `#FFF6E6F2` + 投影 `(0,8) blur 18 rgba(36,24,17,.12)`，padding x24/y24，纵向 gap 12~14）：

| 卡片 | y / h | 内容 |
|---|---|---|
| `ProfileCard_battle` 战绩 | 168 / 392 | 标题行 `战绩` 28 号 700 + 右侧说明 `每一局都算数` 18 号 500 + 36 圆图标底 `swords`；2×2 等宽等高数值块 142 高（fill `#EAD3AE66`，圆角 24，padding x14/y14）：左标签 20 号 600 `#6A4338` + 值 42 号 700 等宽；右 48 圆色底+24 图标：通关 `trophy` 橙 / 失败 `rotate-ccw` 玫红 / 开局 `play` 青 / 最深回合 `flag` 木色 |
| `ProfileCard_daily` 每日挑战 | 580 / 300 | 标题行 `每日挑战` + `每天同一套挑战` + `flame`；两格数值（每日通关 `calendar-check`、当前连签 `flame`，值 `3 天` 36 号）；底部连签条 `#FFE3CC` 圆角 18 高 48：`flame` 22 + `已连续打卡 3 天，明天继续～` 19 号 600（0 连签时显示引导文案，不显示假数字） |
| `ProfileCard_journal` 手记 | 900 / 204 | 左侧 `手记` 28 号 700 + `解锁的战场小故事` 18 号 500；右侧 `3 / 5` 44 号 DISP；进度条 14 高圆角 7 底 `#EAD3AE99` + 填充 `#EE8640`（宽度 = 已解锁比例，3/5→370/616）；提示 `还差 2 篇解锁全部手记`（全解锁换满收集文案） |
| `ProfileCard_titles` 我的称号（新） | 1124 / 248 | 标题行 `我的称号` + 右侧 `已拥有 2 / 3`；3 个 `fill_container` 小卡 198×100 圆角 22：已佩戴 `#FFE3CC`（`crown` 橙 + `佩戴中` `#8F3D0C`）、已拥有 `#EAD3AE80`（`award` + `已拥有`）、未解锁 `#EAD3AE55`（`lock` + 未解锁 `#9A8470`，文字同色弱化）；说明 `在杂货摊购买称号，佩戴后展示在首页与我的页` |

- 数据全部读真实 meta：`runs_cleared/runs_lost/runs_started/best_round`、`UnlockTable.metric_value(...)`、`DailyChallenge.streak_days(...)`、`UnlockTable.unlocked_count/total`、`StallOffers.offers()` + `meta.stall_owned/stall_equipped`（`equipped_title`）；空存档显示 `0` / `—` / `0 / 3` / 引导文案，不写死示例数字。
- 底部 `TabBar`（x=32 y=1396 w=656 h=124，圆角 44）沿用首页同款；`我的` active（橙 icon + 文字 700 + 顶部 34×6 橙胶囊）。
- 四张卡下缘 1372，与 TabBar 1396 留 24px；彻底消除原页面 892→1396 的 500px 空白。

---

## 4. 需要新增 / 调整的文案 key（实现时双表同步，en_US 无中文残留）

- `leader.count_pill`（3 位可选）、`leader.passive_prefix`（被动：）、`leader.stage_round`（第 {round} 回合）、`leader.recommend_habit`（推荐 · {habit}）、`leader.stages_toggle` 文案按设计「阶段详情」/「收起」；`leader.pick_hint`（未选时禁用提示，如需要）。
- `profile.battle_note`、`profile.daily_note`、`profile.daily_streak_strip`（{days}）、`profile.daily_streak_empty`、`profile.journal_hint` / `profile.journal_all_done`、`profile.section_titles`、`profile.titles_owned`（{owned}/{total}）、`profile.title_equipped` / `profile.title_owned` / `profile.title_locked`、`profile.titles_hint`。
- 修改界面 key 总数后，同步 `test_i18n_daily_title_source.gd` / `test_i18n_residual_scan.gd` / `test_i18n_residual_view_copy.gd` 的计数断言。

---

## 5. 实现提示与验收

- **节点映射**：保留现有契约名（`HomeTopBar/HomeAvatar/HomeLevelLabel/HomeCoinPill/HomeCoinsLabel/BtnSettings`、`HomeStatCard_*`、`LeaderCardList/LeaderCard_*/LeaderSprite_*/LeaderStages*/LeaderStagesToggle_*/LeaderStagesDetail_*`、`BtnLeaderContinue/BtnLeaderBack/BtnLeaderGo`、`ProfileHeader/ProfileTitle/ProfileTitleBadge/ProfileCard_*/ProfileTile_*/ProfileStat_*/ProfileStatLabel_*`、`TabBar`）；新卡 `ProfileCard_titles`、`ProfileTile_*` 命名按节点表补齐单测。
- **无描边 / 不透明**：所有 StyleBoxFlat `border_width_* = 0`；精灵 `modulate = Color(1,1,1,1)`；不新增位图；图标全部走现有 `UiIcons`/矢量或 lucide 对应形。
- **动效**：沿用 `UiMotion` / `UiMotionAnimator`（页面进入 rise、数值滚动、卡片 stagger）；首次帧稳态不变；禁用/展开切换不重播整页。
- **安全区**：设计坐标 720×1560，实现仍走 `LogicalCanvas` + safe insets；720×1400 需无溢出（`LeaderCardList` 压缩卡高，卡片最小 ~310，内部纵向 gap 可缩）。
- **golden 影响**：首页 `title.png`、`leader.png` 会变 → 合法 `--update --only=title` / `--only=leader` 并抽帧/OCR 复核；`profile` 不在 golden。中文逐字不变，en_US 补全后跑 `capture_i18n_en_us.gd` 检查 0 溢出。
- **建议切片顺序**：
  1. `ux-profile-v2`（填空白 + 称号卡 + 数据块好看；纯 view/i18n，风险低，profile 不在 golden）
  2. `ux-home-v2`（顶部栏统一 64 高 + 统计条 + TitlePlaque 纸卡；改 title golden）
  3. `ux-leader-v2`（结构/按钮/阶段小格；改 leader golden，需 720×1400 无溢出测试）
- 每个切片：新/改测试覆盖节点尺寸、间距、无描边、en_US 不溢出、空数据态；全量 GUT / lint / golden / validate / python tools 全过。
