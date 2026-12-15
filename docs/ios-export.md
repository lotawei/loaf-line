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
