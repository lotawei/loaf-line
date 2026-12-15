# iOS / Web 导出注意事项

## 必须：非资源文件要写进 include_filter

Godot 导出的 `export_filter="all_resources"` **只带资源类文件**（`.png/.tscn/.gd/.tres`）。
本项目的数据全部是 `.json`（`data/` 下 106 个），**默认不会被导出**。

症状：Mac 上编辑器里跑（F5）一切正常；导出到 iOS 真机/模拟器后「资源全没」——单位、技能、饰品、敌阵全空。
原因不是代码，是 `export_presets.cfg` 里：

```
# 错误
include_filter=""

# 正确（iOS 与 Web 两个 preset 都要改）
include_filter="*.json"
```

## export_presets.cfg 不在版本库

`.gitignore` 第 5 行忽略了它，所以**换机/重新生成 preset 后要手动补回 `include_filter="*.json"`**。
改完若编辑器已开着，关掉导出窗口重开（或重启编辑器）让它重新读取，再导出。

## 自检

导出后用命令行看 pck 里有没有 json（或用 Godot 的 `--headless -e` 挂 pck 校验）：

```bash
strings <export_dir>/LoafLine.pck | grep -c '"id":'   # > 0 说明 data/*.json 进去了
```

扁平矢量棋子资源（`art/units_flat/`）自检：

```bash
strings <export_dir>/LoafLine.pck | grep -c "units_flat/"           # 应 > 0（6 合成 + 57 部件，PNG 会编成 .ctex）
strings <export_dir>/LoafLine.pck | grep -c "units_flat/parts.json" # 应 >= 1（走 include_filter="*.json"）
```

排查口诀：**图片/场景一律 `ResourceLoader.exists()` 判定**（导出后 PNG 变 `.ctex`，`FileAccess.file_exists` 永远 false）；
**JSON 等非资源文件才用 `FileAccess`**。

## iOS 导出警告：godotsteam.gdextension 找不到 arm64 库

症状（导出日志 / Xcode 构建时出现）：

```text
[GDExtension] No "arm64" library found in res://addons/godotsteam/godotsteam.gdextension
```

原因：本地 `addons/godotsteam/` 只因 `.godot/extension_list.cfg` 挂着而被扫描，项目
`view/ sim/ data/ platform/ scripts/` 对 Steam **零引用**（没有用到），所以 iOS 没有
对应的 arm64 动态库。**这条警告无害，不需要为它删插件或改代码。**

处理：在本地 `export_presets.cfg` 的 iOS 与 Web 两个 preset 里把插件目录排除出导出：

```ini
exclude_filter="addons/godotsteam/*"
```

`export_presets.cfg` 被 `.gitignore` 忽略，换机 / 重建 preset 后要手动补回（与
`include_filter="*.json"` 同理）。排除后导出包不再带该 GDExtension，警告消失。
**不要直接删 `addons/godotsteam/` 目录**——先与项目负责人确认确实不用 Steam 再删。
