# ENG-06 `pygamedemouselearning/` 与本项目无关，混在同一目录

- **优先级**：ENG（目录卫生）
- **位置**：`/Users/work/game/pygamedemouselearning`（1.7M，`src/entry/main.py` 等）
- **状态**：未修

## 现状

`/Users/work/game/` 下同时存在：

- `loaf-line/`（Godot 4，本项目）
- `pygamedemouselearning/`（Python + pygame 的小游戏学习项目，2025-02 的文件时间）
- `小飞机.blend` / `小飞机.blend1`（Blender 源文件，2.3M）
- `godot-templates/`、`loaf-line-ios-derived/`、`loaf-line-ios-export/`

`pygamedemouselearning` 有自己的 `src/entry/main.py`、`gameconstant/`、`.vscode`，与《趴趴战线》无任何引用关系。

## 影响

- 新人拿到 `game/` 会以为有四个子项目，不知道该读哪个；
- 任何 `find . -name "*.py"` / 全局搜索都会命中无关内容（本次审计确实遇到了）；
- 若以后把 `game/` 打成压缩包发出去，等于附带一个无关仓库。

## 建议

- 挪到 `/Users/work/lab/pygame/` 或直接归档（它不是本项目资产）；
- `game/` 只留：`loaf-line/`（源码，含 `docs/review/` 评审板）+ 必要的 `godot-templates/`；
- 在 `game/README.md`（目前没有）写一句「本目录只有 loaf-line 是本项目」。

## 验收标准

`/Users/work/game/` 下每个子项都能一句话说明与本项目的关系。
