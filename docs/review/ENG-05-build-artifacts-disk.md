# ENG-05 仓库外堆 680M derived + 431M export

- **优先级**：ENG（磁盘/备份卫生，不影响功能）
- **位置**：`/Users/work/game/loaf-line-ios-derived`（680M）、`/Users/work/game/loaf-line-ios-export`（431M）
- **状态**：未修

## 现状

```
680M  /Users/work/game/loaf-line-ios-derived
431M  /Users/work/game/loaf-line-ios-export
```

内容：

- `loaf-line-ios-derived/`：Xcode DerivedData（`ModuleCache.noindex`、`SDKStatCaches.noindex`、上百个 `.pcm` 预编译模块、`Build/Products/Debug-iphoneos/LoafLine.app` + `.dSYM`）；
- `loaf-line-ios-export/`：Godot 导出的 Xcode 工程 + `libgodot.a`(220M) + `libMoltenVK.a` + 两个 visionOS `.xcframework`。

两者都在 `/Users/work/game/` 下，和源码目录平级——**不在任何 `.gitignore` 保护里**，因为根本不在仓库内（`loaf-line/.gitignore` 只覆盖 `*.app` `*.pck` `dist/` 等，且有 `Build/` 的目录在 derived 里）。

## 影响

- 备份/同步工具（Time Machine、iCloud、任何 `rsync`）会把这 1.1G 一起搬；
- `godot --headless --path .` 与本目录无关，但任何「在 game/ 下全局搜索/grep」都会被这些二进制拖慢；
- 试玩版 `LoafLine.app` 是 30MB + `LoafLine` 104MB（未签名 fat/调试符号），易被误当成发布产物。

## 建议

- 删除 `loaf-line-ios-derived/`（Xcode 会自己重建）；
- `loaf-line-ios-export/` 保留但加一条 `/Users/work/game/.gitignore`（或至少加 `README` 标注「生成物，可删」）；
- 在项目根写一句最短导出流程（配合 ENG-01），让导出目录成为可按需重建的产物，而不是「先辈留下的黑箱」。

## 验收标准

`du -sh /Users/work/game/*` 中不再有 >400M 的构建目录；重新导出能在 10 分钟内复原。
