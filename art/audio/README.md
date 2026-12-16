# 背景音乐（BGM）

- 入包曲：`bgm_nap_meadow.ogg`（「午后草垫」，C 大调 · 88 BPM · 12 小节 · 32.73s · 48 kHz 立体声 OGG Vorbis ≈ 138 kbps）
- 整曲自合成，无第三方素材、无版权风险：`python3 scripts/build_bgm.py`（numpy + 标准库 + ffmpeg，编码优先走系统 libvorbis，见 `scripts/ogg_encode.c`）
- 响度：**-18.0 LUFS**（ebur128 积分响度，落在 -20~-16 目标内），真峰值 **-6.0 dBFS**（≤ -1 dBFS 上限），LRA 2.2（平缓无突兀起音）
- 无缝循环：整曲写进「整数小节长度」的循环缓冲，音符/混响尾巴回绕到开头，首尾不加淡入淡出；
  编码后再解码回 PCM 做接缝检查（边界一阶差分 ≤ 全曲 99 分位、二阶差分 ≤ 99.9 分位、接缝两侧 0.75s 响度比 1.13、±5ms 内自然过零、头尾频谱重心 x1.20）。
  结果存档在 `/Users/work/loaf-line-artifacts/bgm-candidates/manifest.json`。
- 播放：`view/bgm.gd`（`class_name Bgm`，进程内唯一实例懒创建后挂 `/root`，切场景不重头播；`AudioStreamOggVorbis.loop = true`；
  读 `GameSave` 的 `bgm_enabled` / `bgm_volume`（默认 60%，比音效 0 dB / 100% 轻），缺文件静默不崩）。
- 设置入口：标题设置页（`view/settings_screen.gd`）与局内环形菜单 → 设置卡（`view/top_menu.gd`）都有「音乐」开关 + 音量滑条（0~100%），重启后保持。

## 试听候选（不入包，避免加大 pck）

都在 `/Users/work/loaf-line-artifacts/bgm-candidates/`：

| 文件 | 风格 | 时长 | 响度 / 峰值 | 结论 |
| --- | --- | --- | --- | --- |
| `bgm_nap_meadow.ogg` | C 大调 · 88 BPM · 八音盒主旋律 + 卡林巴分解和弦 + 暖垫 | 32.73s | -18.0 LUFS / -6.0 dBFS | **选中，已入包** |
| `bgm_forest_sway.ogg` | F 大调 · 80 BPM · 马林巴 + 暖垫，更慢更困 | 36.0s | -18.0 LUFS / -5.5 dBFS | 备选（未入包） |
| `bgm_puddle_pluck.ogg` | G 大调 · 92 BPM · 轻摇摆拨弦 + 八音盒点缀 | 31.3s | -18.0 LUFS / -7.2 dBFS | 备选（未入包） |

选 `bgm_nap_meadow` 的原因：中频（800~2500 Hz）能量占比 17%、高频（2.5k~6k）仅 0.2%、频谱重心 ~636 Hz——旋律清楚但最不抢音效；
88 BPM + 五声音阶（C D E G A）+ 八音盒/卡林巴最贴「趴趴 / 犯困 / 摸鱼」；三首里循环接缝与响度检查全过。
