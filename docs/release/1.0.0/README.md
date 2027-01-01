# Floppy Frontline（趴趴战线 / Loaf Line）1.0.0 上架记录

> 状态（2027-01-02）：App Store 资料已通过 API + ego-browser 全部填写并上传构建，**只差你在 App Store Connect 确认 Paid Applications Agreement 后点 Add for Review 提交审核**。
> App Store ID：`6855150923` · 商店名：Floppy Frontline（en-US）/ Floppy Frontline 趴趴战线（zh-Hans）· Bundle ID：`com.lotawei.loaflinenet` · SKU：`com.lotawei.loaflinenet` · Team：`ZHT99R3SEW` · 版本 1.0.0（Build 1）· 仅 iPhone，竖屏，iOS 15.0+

## 1. 当前状态（一句话）

**已完成**（App Store Connect ID `6855150923`）：
- 构建：1.0.0（Build 1，`com.lotawei.loaflinenet`）已上传并提示 `VALID / APP_STORE_ELIGIBLE`，已挂到 1.0.0 版本；签名 `Apple Distribution: wei long (ZHT99R3SEW)` + Store Profile；`ITSAppUsesNonExemptEncryption=false`；IPA 在 `/Users/work/game/build/export/LoafLine.ipa`（Delivery UUID `ae2816c2-f34c-402a-add2-ab756132a48f`）。
- 商店页面：en-US + zh-Hans 描述/关键词/推广语/支持 URL/营销 URL 已填（`What's New` 首版页面暂不可编辑，App Store Connect 状态限制）；Name `Floppy Frontline` / `Floppy Frontline 趴趴战线`，副标题 `Cozy Animal Auto-Battler` / `萌宠自走棋，10 分钟一局`；隐私政策 URL `https://lotawei.github.io/loaf-line/privacy.html` 已上线。
- 截图：zh_CN / en_US 各 8 张，6.9"（1320×2868，写入 `APP_IPHONE_67` 集）和 6.5"（1284×2778，写入 `APP_IPHONE_65` 集）全部 `UPLOAD_COMPLETE`。
- App 信息：分类 Games > Strategy（子类 Strategy + Casual）、年龄分级 **9+**（卡通幻想暴力 Infrequent/Mild）、内容版权声明「不含第三方内容」、App 隐私 **Data Not Collected** 已 Publish。
- 定价/可用性：**US$2.99**（手动价，proceeds $2.10）已保存；**174 个国家/地区可用，中国大陆不可用**。
- 审核信息：不需要登录；联系人 Wei Long / +86 19938857381 / lotaweiamzing@gmail.com；Notes 已写离线单机走查路径。
- 代码/素材：版本 `1.0.0`、1024 图标（无透明）、截图脚本 `scripts/capture_appstore.gd`、截图裁切工具仓库已更新 6.9" 预设与 CLI、隐私/支持页已通过 GitHub Pages 上线（HTTP 200）。

**仍需你本人做的最后一公里**：确认 **Paid Applications Agreement + 银行/税务** 已在 Business 生效（付费 App 必须），然后在 App Store Connect 1.0.0 页面点 **Add for Review → Submit for Review**（提交审核涉及法律确认，按约定由你点）。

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
| Release Archive / IPA | `/Users/work/game/build/LoafLine-1.0.0.xcarchive`、`/Users/work/game/build/export/LoafLine.ipa` | 1.0.0 Build 1，iPhone-only，App Store 分发签名，已上传 App Store Connect（VALID） |
| 上传工具 | `scripts/appstore_asc.py` | 使用 `AuthKey_6NGWZCHHFN.p8` + Issuer `36807c1f-e988-4ee6-aaf3-f4b09fa8aaa9` 创建 JWT；列出 App / altool 上传 IPA |

## 3. 当前剩余动作（只差最后一步）

1. **【你】确认 Paid Applications Agreement**：App Store Connect → Business → Agreements, Tax, and Banking，确认 Paid Applications Agreement 生效、银行账户与税务信息已填（付费下载 US$2.99 必须；若未生效，提交时会拦截）。
2. **【你】提交审核**：打开 App Store Connect → Apps → Floppy Frontline → iOS App 1.0.0（Prepare for Submission）→ 检查页面无红色缺失 → 点 **Add for Review** → **Submit for Review**。
3. 审核通过后按你选择的发布方式（当前 `AFTER_APPROVAL` 自动发布）上架；首发 storefront 为 174 个国家/地区（不含中国大陆）。

> 已完成（不用再点）：App 记录（ID `6855150923`）、构建 1.0.0(1) 上传+挂载、8 张×中英×6.9"/6.5" 截图、中英文案、分类 Games>Strategy / Strategy+Casual、年龄分级 9+、内容版权声明、App 隐私 Published、定价 US$2.99、Availability 174 国（排除中国大陆）、审核联系人/备注、隐私政策/支持页上线。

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
# 4) 归档（生成 Xcode 工程后要移除 pbxproj 里 Godot 写死的 CODE_SIGN_IDENTITY，否则自动签名报 conflicting provisioning settings）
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
