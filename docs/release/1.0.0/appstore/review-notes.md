# App Review Notes · 《趴趴战线 / Loaf Line》1.0.0

感谢审核。本应用是**完全离线的单机游戏**，无账号、无登录、无内购、无广告、无第三方分析 SDK、无网络请求。

## 审核复现路径

1. 启动 App → 首页（首次可能出现 4 步新手引导，可点「跳过」）。
2. 点「开始冒险」→ 选一位带队人（三选一，任意选择都可用）→ 点「出发」。
3. 选关页 → 选择「午睡公园 · 第一站」→ 点「出发」。
4. 进入商店：货架 5 格可直接点买；备战席棋子可点选后再点棋盘格上阵；点底部橙色主按钮「一键上阵」/「开始本回合」推进。
5. 自动战斗为 6 回合 6 胜，初始 5 心；任意胜负都会进入结算；可反复回大厅继续。
6. 底部四个 tab：首页 / 图鉴 / 摊位 / 我的 均可直接浏览；图鉴包含 24 只棋子、12 件饰品、9 条羁绊、5 篇手记。
7. 「每日挑战」在首页入口，使用当日固定随机种子；成绩只保存在本机。
8. 设置：首页右上角齿轮，可切换音效/音乐/震动开关与音乐音量；语言跟随系统/应用内设置为简体中文或 English。

## 可能引起疑问的点

- **震动开关**：设置中存在震动开关，但当前版本尚未启用 iOS 原生触觉桥接，不会触发震动；无功能影响，后续版本补齐。
- **每日挑战无排行榜**：本地单机成绩，不需要联网或登录。
- **无内购**：1.0.0 为免费完整版，所有内容均可直接游玩，无付费墙。
- **数据**：只在本地 `user://` 保存进度与设置；删除 App 即清除；不收集任何用户数据。
- **内容**：轻量卡通动物打斗，无血腥、无文字聊天、无外部链接、无用户生成内容。

## 联系方式

GitHub Issues：https://github.com/lotawei/loaf-line/issues

## English

Loaf Line is a fully offline, single-player portrait auto-battler. No account, login, IAP, ads, analytics, or network requests.

Review path: Launch → Home → "Start Adventure" → pick any leader → "Set Off" → select "Nap Park · Stop 1" → "Set Off" → shop screen (tap cards to buy; tap a bench unit then a board slot to place; press the orange "Start Round" button) → automatic battle (6 rounds / 6 wins, 5 hearts) → settle screen. Bottom tabs: Home / Codex / Stall / Profile. Settings via gear icon on Home. The Haptic toggle is present but native haptics are not wired in this version. Daily Challenge scores are local only. No personal data is collected; saves are stored locally and removed with the app. Contact: https://github.com/lotawei/loaf-line/issues
