# UI 中文字体（可商用嵌入）

## 选用

| 文件 | 用途 | 许可 |
| --- | --- | --- |
| `NotoSansSC-Regular.otf` | 简体中文主字体（Noto Sans SC Regular / 同源思源黑体 SC） | SIL OFL 1.1（见 `OFL.txt`、`LICENSE`） |
| `NotoSansSymbols2-Regular.ttf` | 符号回退（覆盖 `❤` 等主字体没有的符号） | SIL OFL 1.1（见 `OFL-NotoSansSymbols2.txt`） |
| `cjk_ui_font.tres` | Godot `FontVariation`：主字体 + 符号回退 | — |

可嵌入游戏、可商用；勿单独售卖字体文件。保留版权与 OFL 文本。

## 挂载

- 主题：`res://view/ui_theme.tres`（`Label` / `Button` / `RichTextLabel` + `default_font`）
- 项目设置：`gui/theme/custom` → 上述 Theme

## 如何更新 / 换字重

1. 从 [notofonts/noto-cjk](https://github.com/notofonts/noto-cjk/releases) 的 `18_NotoSansSC.zip` 取官方静态字重（推荐 Regular），或从 [google/fonts ofl/notosanssc](https://github.com/google/fonts/tree/main/ofl/notosanssc) 取同源文件。
2. 符号回退从 [ofl/notosanssymbols2](https://github.com/google/fonts/tree/main/ofl/notosanssymbols2) 更新。
3. 覆盖 `fonts/` 下对应文件，保留或更新 OFL/LICENSE。
4. 若 UID 变化，同步改 `cjk_ui_font.tres` 的 `ext_resource`。
5. **不要手砍子集到漏字**。若必须子集化，须覆盖 `UiFormalCopy.all_strings()` 的全部正式文案，并跑 `tests/unit/test_ui_cjk_font.gd`（关掉系统字体回退后断言有字形）。
6. Godot 重新导入字体后执行：`scripts/run_tests.sh -gselect=test_ui_cjk_font` 与 `scripts/lint.sh`。

来源版本参考：Noto CJK Sans 2.004（`18_NotoSansSC.zip` 内 Regular）。
