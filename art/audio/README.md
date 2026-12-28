# 背景音乐（BGM）

- 入包三首（全部自合成，无第三方素材、无版权风险；`python3 scripts/build_bgm.py`，numpy + 标准库 + ffmpeg，编码优先走系统 libvorbis，见 `scripts/ogg_encode.c`）：

| 文件 | 场景 | 风格 | 时长 | 响度 / 峰值 |
| --- | --- | --- | --- | --- |
| `bgm_nap_meadow.ogg` | 标题 / 设置 / 带队人 / 选关 / 图鉴 / 我的 / 摊位 + 第一关（`stage_1`，含每日挑战） | 「午后草垫」C 大调 · 88 BPM · 八音盒主旋律 + 卡林巴分解和弦 + 暖垫 | 32.73s | -18.0 LUFS / -6.0 dBFS |
| `bgm_puddle_pluck.ogg` | 第二关（`stage_2`）及其对局 | 「水洼拨弦」G 大调 · 92 BPM · 轻摇摆拨弦 + 八音盒点缀 | 31.3s | -18.0 LUFS / -7.2 dBFS |
| `bgm_forest_sway.ogg` | 困难关（`stage_1_hard`）及其对局 | 「林间摇椅」F 大调 · 80 BPM · 马林巴 + 暖垫，更慢更困 | 36.0s | -18.0 LUFS / -5.5 dBFS |

- 三首都是 **-18.0 LUFS**（ebur128 积分响度，落在 -20~-16 目标内），真峰值 ≤ -1 dBFS，LRA 平缓；无缝循环（整数小节循环缓冲、尾巴回绕、无淡入淡出；
  编码后解码回 PCM 做接缝检查，结果存档在 `/Users/work/loaf-line-artifacts/bgm-candidates/manifest.json`）。
- 场景 → 曲目映射（`view/bgm.gd` 纯函数，便于单测）：
  - `Bgm.track_for_route(route)`：`main` / `stage_select` / `collection` / `profile` / `stall` 都 → `bgm_nap_meadow.ogg`；未知 / 调试页也回落默认曲。
  - `Bgm.track_for_stage(stage_id)`：`stage_1` → `bgm_nap_meadow.ogg`；`stage_2` → `bgm_puddle_pluck.ogg`；`stage_1_hard` → `bgm_forest_sway.ogg`；
    未登记 `*_hard` → `bgm_forest_sway.ogg`，其余回落默认曲。
- 切换点（都只调 `Bgm.set_route_track` / `Bgm.set_stage_track`，内部走 `set_track`）：
  - `view/base_scene.gd` `_ready`：每次进路由页按 `route_id()` 设（图鉴 / 我的 / 摊位 / 选关 / 主壳）；
  - `view/app_shell_run_wiring.gd` `enter_run`：进对局按关卡设（续玩读断点快照 `stage_id`、每日挑战读当日关卡 `stage_1`）；`apply_stage_track(host, stage_id)` 可直测；
  - `view/app_shell.gd` `_show_title` / `_show_leader` / `_show_stage_select`：回标题侧页面切回默认曲。
- 切换行为：**同一首不重头播**（`set_track` 返回 false、不换流不淡变）；换曲走短淡出（0.12s）→ 换流 `play()` → 短淡入（0.2s），音量段沿用同一份
  `settings`（`bgm_enabled` / `bgm_volume` 0~100，默认 60%，比音效 0 dB / 100% 轻）；淡变中途改开关 / 音量会把待切曲立刻落定并套新增益。
- 缺文件 / 空路径回退默认曲 `bgm_nap_meadow.ogg`（`Bgm.resolve_track`），默认曲也缺就静默不崩（headless 单测同样静默）。
- 播放：`view/bgm.gd`（`class_name Bgm`，进程内唯一实例懒创建后挂 `/root`，切场景不重头播；`AudioStreamOggVorbis.loop = true`；
  读 `GameSave` 的 `bgm_enabled` / `bgm_volume`，缺文件静默不崩）。
- 设置入口：标题设置页（`view/settings_screen.gd`）与局内环形菜单 → 设置卡（`view/top_menu.gd`）都有「音乐」开关 + 音量滑条（0~100%），重启后保持。
- 测试：`tests/unit/test_bgm.gd`（设置默认 / 持久化 / 常驻节点 / 缺文件）、`tests/unit/test_bgm_tracks.gd`（映射纯函数、同曲不重启与异曲淡变、
  缺文件回退、开关音量对任意曲生效、路由页切回默认曲、app_shell 进对局（第二关 / 困难关 / 第一关）/ 每日挑战 / 续玩 / 回标题的选曲）。
- 候选母带仍在 `/Users/work/loaf-line-artifacts/bgm-candidates/`（三首均已入包；`manifest.json` 记接缝 / 响度 / 频段）。选 `bgm_nap_meadow` 作默认曲的原因：
  中频（800~2500 Hz）能量占比 17%、高频（2.5k~6k）仅 0.2%、频谱重心 ~636 Hz——旋律清楚但最不抢音效；88 BPM + 五声音阶最贴「趴趴 / 犯困 / 摸鱼」。
