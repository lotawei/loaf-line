# 《趴趴战线 / Loaf Line》1.0.0 上架准备

> 目标：2027-01-02 可送审。本文只列「已经做完的」「需要你本人操作/拍板的」和「第一版已知薄弱项」。
> 版本：1.0.0（Build 1） · Bundle ID：`com.lotawei.loafline` · Team：`ZHT99R3SEW` · iPhone 竖屏（iPhone 15.0+）

## 1. 当前状态（一句话）

代码/图标/截图/隐私政策/商店文案/Release Archive 都已备好；**现在卡在 3 件必须你本人或你提供 Issuer ID 才能做的事**：① App Store Connect 建 App 记录；② 提供 App Store Connect API Key 的 **Issuer ID**（或在这台 Xcode 登录开发者账号）以便生成 App Store 分发证书/描述文件并上传；③ 确认定价（已拍板：**付费下载 US$2.99 / 约 ¥18**，无 IAP；需先完成 Paid Applications 协议 + 银行/税务，首发只上美国区等海外区，避开大陆备案/软著）。

## 2. 已准备好（可直接用）

| 项 | 位置 | 说明 |
| --- | --- | --- |
| 版本与图标 | `project.godot`、`art/appstore/icon_1024.png` | 版本 `1.0.0`，App 图标 1024×1024 无透明通道；iOS 导出会生成全套 AppIcon |
| 截图（6.9" 1320×2868） | `appstore/screenshots/zh_CN/1320x2868/`、`en_US/1320x2868/` | 8 张/语言：首页、带队人、商店备战、战斗、结算、图鉴、我的、摊位；用 `lotawei/python_store_size_crop_tool` 从真渲染 1320×2860 裁成 Apple 精确尺寸 |
| 截图（6.5" 1284×2778） | `appstore/screenshots/zh_CN/1284x2778/`、`en_US/1284x2778/` | 同上 8 张/语言（6.5" 为可选项，已备好） |
| 图标 1024 | `appstore/icon/app_icon_1024.png` | 上传 App Store Connect / 备用 |
| 截图生成脚本 | `scripts/capture_appstore.gd` | 真渲染 1320×2868 窗口，自动走 8 屏；`--locale=zh_CN|en_US` |
| 商店文案 | `appstore/metadata.md`、`appstore/asc_metadata.json` | 中英文名称/副标题/描述/关键词/推广语/审核备注，全部按 Apple 字符上限核对 |
| 隐私政策 / 支持页 | `docs/privacy.html`、`docs/support.html`、`docs/index.html` | 无数据收集；拟公开地址 `https://lotawei.github.io/loaf-line/privacy.html` / `support.html` |
| 审核备注 | `appstore/review-notes.md` | 单机离线、无登录/内购/广告，审核复现路径 |
| iOS Release Archive | `/Users/work/game/build/LoafLine-1.0.0.xcarchive` | 构建成功；`MARKETING_VERSION=1.0.0`、`CURRENT_PROJECT_VERSION=1`、iPhone-only、`ITSAppUsesNonExemptEncryption=false`；当前用开发证书签名（本机只有 Development profile，需改为 App Store 分发签名后导出 IPA） |
| 上传工具 | `scripts/appstore_asc.py`（待 Issuer ID 填入后运行） | 使用 `AuthKey_6NGWZCHHFN.p8` 创建 JWT；可列出 App / 通过 altool 上传 IPA |

## 3. 明天送审前的操作顺序（你要做的 / 我能做的）

1. **【你】在 App Store Connect 建 App 记录**：My Apps → + → New App → iOS，名称 `趴趴战线`（主语言简体中文；英文名 `Loaf Line` 可在本地化里填），Bundle ID 选 `com.lotawei.loafline`，SKU 建议 `loafline-ios-1`，User Access 全权限。
2. **【你】确认协议/税务**：App Store Connect → Business：因为选**付费下载**，需先签 Paid Applications Agreement，并补齐银行账户与税务信息（美国区销售税务问卷）。免费 App 协议不等于付费协议，未生效前 App 不能设价/上架。
3. **【你】给我 App Store Connect API Key 的 Issuer ID**（App Store Connect → 用户和访问 → 集成 → App Store Connect API → 发行商 ID；它不是 Key ID `6NGWZCHHFN`，也不是 Team ID `ZHT99R3SEW`），或在这台 Mac 的 Xcode → Settings → Accounts 登录你的 Apple ID。拿到后我执行：`xcodebuild -exportArchive` 自动创建 App Store 分发证书/描述文件 → 导出 IPA → 上传构建到 App Store Connect。
4. **【我】/【你】上传素材**：App Store Connect 版本页填 `appstore/metadata.md` 文案，上传 `appstore/screenshots/...` 截图；**Pricing 选 Paid → US$2.99（约 ¥18）**，Availability 先勾美国区等海外区（避开大陆）；App 隐私选 **Data Not Collected**，年龄分级建议 **9+**（含轻度卡通打斗），出口合规选 **No/Exempt**（`ITSAppUsesNonExemptEncryption=false` 已在 Info.plist）。
5. **【你】添加构建并送审**：等待处理后的 1.0.0 Build 1 → 选为版本构建 → 提交审核（对外提交、签署协议、付费/税务都只由你本人点）。

> 中国区提示：若首发大陆区，App 备案/软著等合规件可能需要；若只先海外/美区试水可先跳过。请告诉我目标 storefront，我按对应要求补。

## 4. 第一版已实现功能（可写进商店/审核）

- **核心**：24 只可玩小动物（12 普通 / 8 稀有 / 4 史诗），每只 1 个主动技能并有 1★/2★/3★ 三档成长；2 合 1 升星。
- **一局**：6 回合 / 6 胜（初始 5 心），每回合商店 5 格可刷新/冻结，5 格上阵 + 8 格备战，自动战斗拍子制（前左→前右→后左→后中→后右）。
- **构筑**：9 条羁绊（2 只起效、部分 4 只升级）；12 件饰品「一件就够，每件都有代价」；5 种商店事件；24 只可玩单位各有技能、元素 VFX、分件签名动作与结算演出。
- **带队人**：3 位（暖垫店长 / 公园巡查员 / 浴场救生员），不同初始棋子、被动与 3 个成长阶段。
- **关卡**：`stage_1` 午睡公园·第一站、`stage_2` 夕照河堤·第二站（通关 stage_1 解锁）、`stage_1_hard` 午睡公园·加练场（通关解锁）；选关页与结算下一关入口。
- **局外**：图鉴（棋子 24 / 饰品 12 / 羁绊 9 / 手记 5）、每日挑战（同日同 seed、本地最佳与连签）、我的页（战绩 / 连签 / 手记进度 / 称号）、杂货摊 3 个称号（纯外观，无付费）。
- **体验**：4 步新手引导；本地存档与断点续玩；设置（音效/音乐/震动开关 + 音乐音量）；3 首场景 BGM；简体中文 / English；竖屏 720×1560 逻辑画布 + 刘海安全区适配；**完全离线、无账号、无网络请求、无广告/分析 SDK**。

## 5. 第一版薄弱项 / 风险（如实说明，不阻塞送审）

1. **付费下载（US$2.99）+ 无内购/无试玩切分**：商业化计划的「免费试玩 3 回合 + 解锁完整版」尚未实现，首版按付费买断（Paymium）上；需要你先完成 Paid Applications 协议、银行与税务信息，且无法拦截退款/试用，首版没做 App 预览视频。后续可补 StoreKit 试玩切分。
2. **每日挑战仅本地成绩**：无服务端、无全球排行榜；连签/最佳存在本地。
3. **触觉未桥接**：`platform/ios_shell.gd` 只有抽象与日志，真机无震动（游戏内震动开关存在但实际不触发）；设置里可关闭，不影响审核。
4. **真机 QA 未完整闭环**：BGM、VFX、安全区在模拟器/桌面验证过，尚缺真机系统版本与不同机型走查；建议送审前用 TestFlight/真机跑一局。
5. **素材**：只有 App 图标 + 8 张截图（中英）+ 无 App Preview 视频；Apple 不强制预览视频。个别棋子美术较弱（鸵鸟 cover 等），启动图使用 Godot 默认 Launch Screen。
6. **本地化**：仅 zh_CN / en_US；无其他语言。
7. **合规**：首版只上美国区等海外区（避开大陆 App 备案/软著），因此暂不需要大陆合规件；隐私政策/支持页已上线 GitHub Pages。
8. **可访问性**：无 VoiceOver/色弱模式；触控目标已按 720 宽放大，但未做系统级适配。
9. **性能/包体**：Release `.app` 约 170MB（含 arm64 二进制 + 23.6MB pck + MoltenVK 等框架）；高于小游戏预期，首版可接受，后续可裁剪框架/压缩纹理。

## 6. 复现构建（本机）

```bash
cd /Users/work/game/loaf-line-wt-release-1.0.0
# 1) export_presets.cfg 不进 Git；本机从主仓复制并确认：
#    include_filter="*.json"、exclude_filter="addons/godotsteam/*"
#    application/short_version="1.0.0"、application/version="1"
#    application/targeted_device_family=0（仅 iPhone）
#    application/bundle_identifier="com.lotawei.loafline"
# 2) 导出 Xcode 工程
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-release "iOS" ../loaf-line-ios-release/LoafLine.xcodeproj
# 3) 生成 Xcode 工程后移除 Godot 模板写死的 CODE_SIGN_IDENTITY（否则自动签名报 conflicting provisioning settings）
#    保留 CODE_SIGN_STYLE=Automatic、DEVELOPMENT_TEAM=ZHT99R3SEW
# 4) 归档（不带 Issuer ID 时先用开发签名；分发/上传需执行 exportArchive + 认证参数）
xcodebuild -project LoafLine.xcodeproj -scheme LoafLine -configuration Release \
  -destination 'generic/platform=iOS' -archivePath /Users/work/game/build/LoafLine-1.0.0.xcarchive \
  -derivedDataPath /Users/work/game/build/DerivedData -allowProvisioningUpdates archive
```

截图重生成：
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . -s scripts/capture_appstore.gd -- \
  --out=/Users/work/loaf-line-artifacts/appstore/raw/zh_CN --locale=zh_CN
cd /Users/work/game/python_store_size_crop_tool
python3 image_resizer.py --batch --input /Users/work/loaf-line-artifacts/appstore/raw/zh_CN \
  --out /Users/work/loaf-line-artifacts/appstore/final/zh_CN/1320x2868 \
  --width 1320 --height 2868 --mode crop-center
```
