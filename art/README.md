# 美术说明

> 当前美术契约是**扁平矢量**（见下）；旧的「暖垫 16 / 64×64 像素」规格已退役，只保留 `art/units/` 作无扁平图时的兜底。

## 当前资产

| 路径 | 内容 | 说明 |
| --- | --- | --- |
| `art/units_flat/units/<id>.png` | 12 只扁平矢量立绘（512×512 透明底） | 池内 12 只：旧 6 + 处世哲学首批 6 |
| `art/units_flat/parts/<id>/` + `parts.json` | 拆件 116 张（旧 6：57，新 6：59）+ 枢轴/色板元数据 | 规格见 [`units_flat/README.md`](units_flat/README.md) |
| `art/ui/` | 场地底图 `arena_bg.png`、森林背景 `forest_bg.jpg` | 由 `scripts/build_arena_field.py` 等生成 |
| `art/audio/` | BGM 3 首：`bgm_nap_meadow.ogg` / `bgm_puddle_pluck.ogg` / `bgm_forest_sway.ogg` | 说明 [`audio/README.md`](audio/README.md) |
| `art/items/`、`art/status/` | 饰品 / 状态图标素材 | — |

## 扁平矢量规则（锁定）

1. **无描边**：不画轮廓线，层次靠色块明度差、透明度、柔和投影。
2. **纯平色**：无渐变、无纹理；棋子精灵完全不透明（运行时不许 `modulate` 压暗或染色）。
3. **圆润小动物**：单位空间 256×256、脚底基线 y=248、合成 512×512 透明底；每只点缀道具 ≤2 件。
4. UI 皮肤与色板规范见 [`../docs/design/flat-ui-spec.md`](../docs/design/flat-ui-spec.md) 与 `data/ui/theme.json`。

## 旧像素资产（兜底，不再上棋盘）

`art/units/<id>/` 的 64×64 五态像素横条表只作为 `UnitAnimPlayer` 的 fallback 保留，见 [`units/README.md`](units/README.md)。`palette.json` / `palette-warm16.png` 属于旧像素色板，仅随旧资产保留，新美术不要再用。
