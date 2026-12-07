# ENG-04 UI 全中文硬编码，国际化口子没留

- **优先级**：ENG（试玩只出中文也需要，事后返工成本高）
- **位置**：`view/run_demo.gd`（全部 `Label.text = "…"`）、`view/run_phase_chrome.gd`、`view/ui_formal_copy.gd`、`sim/run_loop.gd:20 BANDAGE_COPY`
- **状态**：未修

## 现状

- `project.godot` 里有 `config/name_localized={"en": "Loaf Line"}`，说明起过念头；
- 但 UI 文案全是字面量：`"去上阵"`、`"开战"`、`"本场胜利"`、`"至少上一只才能开战"`、`"❤ %d/%d · 胜 %d/%d …"`；
- 连 **sim** 里的 `BANDAGE_COPY`、`_settle_title()` 都返回中文字符串（规则层产出展示文案，本身也可议）。

## 影响

- 想加英文/日文（这类萌系像素游戏出海是常态）要翻遍 6 个文件，且容易漏；
- 更现实的问题：**文本长度不可控**。同一句提示放不同语言会撑破 `_lineup_hint`（现在是 `autowrap_mode = OFF` + `clip_text = true`，即直接截断），说明布局还没考虑过变长文本。
- `%d/%d` 这类格式化串散在 view 里，无法统一。

## 建议

- 最小改造：把 view 里所有字面量换成 key（`tr("shop_cta_lineup")`），放 `i18n/zh_CN.csv`，用 Godot 内置 `TranslationServer` + `CSV` 导入（不需要第三方）；
- **区分两类文本**：UI 标签走 `tr()`；规则产出的状态文案（`settle_title` / `bandage`）改成返回 key（`"settle_win"`），由 view 翻译——避免 sim 依赖展示语言；
- 顺手把 `_lineup_hint` 改成 `AUTOWRAP_WORD_SMART`，现在就试一下 2 倍长度文本不溢出。

## 验收标准

`grep -rn 'text = "' view/` 只剩 key 或 `tr(...)`；切换语言后四屏不出现截断/溢出。
