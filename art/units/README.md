# 旧像素精灵（兜底资产，不再上棋盘）

> 当前棋子美术是扁平矢量（`art/units_flat/`）。本目录的 64×64 像素五态精灵表**只作为无扁平图时的回退**（`view/unit_sprites.gd` / `view/unit_anim_player.gd`），不是当前美术契约，不要按这里做新美术或新棋子。

| id | 中文名 | 目录 |
| --- | --- | --- |
| snore_cotton | 呼噜棉棉 | `snore_cotton/` |
| possum_flop | 负鼠翻车 | `possum_flop/` |
| hamster_cheek | 仓鼠腮帮 | `hamster_cheek/` |
| corgi_wiggle | 柯基摇摇 | `corgi_wiggle/` |
| otter_towel | 水獭毛巾 | `otter_towel/` |
| sparrow_chorus | 麻雀合唱 | `sparrow_chorus/` |

每只目录含：`idle/attack/skill/hit/faint.png` 横条精灵表、分帧子目录、`animation.json`、`animation.md`。
