## 变更

<!-- 一句话说清改了什么、为什么。涉及玩法数值请写清前后值。 -->

## 关联评审编号

<!-- 从 docs/review/ 里挑，例如 P0-02 / ENG-03；没有就写「无」。一个 PR 尽量只修一条。 -->

-

## 类型

- [ ] feat 新功能
- [ ] fix 修复
- [ ] test 测试
- [ ] art 美术 / 数据
- [ ] docs 文档

## 自检

- [ ] `./scripts/lint.sh` 通过（gdformat + gdlint）
- [ ] `./scripts/run_tests.sh` 通过
- [ ] 动了 sim 数值 / 敌阵：跑过 `docs/review/evidence/difficulty_probe.gd`，把「通关率 / 卡死数」贴下面
- [ ] 修了 `docs/review/` 里的条目：该文件「状态」已改为 `已修（<commit>）`，且「验收标准」有对应测试或数据佐证

## 数值回归（可选）

<!-- difficulty_probe 输出摘要，例如：20 局 · 平均胜场 4.5 · 通关 0 · 卡死 3 -->
