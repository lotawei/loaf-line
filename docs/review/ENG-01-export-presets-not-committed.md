# ENG-01 `export_presets.cfg` 被 gitignore，但它是唯一出口配置

- **优先级**：ENG（换台机器就导不出包）
- **位置**：`.gitignore`（`export_presets.cfg` 行）、本地 `export_presets.cfg`
- **状态**：未修

## 现状

`.gitignore` 里有 `export_presets.cfg`，但 demo 能不能导出来**完全依赖这个文件**：

```
platform="iOS"
export_path="../loaf-line-ios-export/LoafLine.xcodeproj"
application/app_store_team_id="ZHT99R3SEW"
application/bundle_identifier="com.lotawei.loafline"
application/min_ios_version="15.0"
application/export_project_only=true
```

而同目录的 `loaf-line-ios-local-run.md` 写的是「仓库内**没有** `export_presets.cfg`…签名信息需你在 Godot / Xcode / Apple Developer 自行填写」——文档与现状已经不一致。

## 影响

- 换机 / 换人 / CI 出包：起手就是「Bundle ID 填什么？Team 填什么？min iOS 多少？导出是 project-only 还是打包？」全靠口头传承。
- 试玩版发给别人装，`.ipa` 的 bundle id 不一致会导致覆盖安装/描述文件对不上。
- 一旦有人把带证书路径/描述文件 UUID 的版本提交上去，又是另一类事故。

## 建议

二选一：

1. **入库脱敏版**：把 `export_presets.cfg` 从 `.gitignore` 移出，保留 `bundle_identifier / min_ios_version / export_project_only / architectures`，清空 `provisioning_profile_uuid_*`、`code_sign_identity_*`、`app_store_team_id`；
2. **入库模板**：`export_presets.example.cfg` + 一段 `README` 说明「复制为 `export_presets.cfg` 后填 Team/UUID」，`.gitignore` 保持忽略真文件。

同时修 `loaf-line-ios-local-run.md` 里那句过时描述。

## 验收标准

新机器 `git clone` 后，照文档 5 分钟内能完成一次 iOS project-only 导出，无需口头补充信息。
