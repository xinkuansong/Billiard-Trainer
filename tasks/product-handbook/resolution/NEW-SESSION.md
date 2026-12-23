# 独立上下文检索结果

2026-12-21 · 开工时工作代 `1d09d02896c2b180f4e6`。本次使用未接收主会话历史的复核智能体，只给开发主题和几个检索问题，要求只读，不提供技能名或命令。实际新建的三语测试会话另行推进，并未拿它代替本次检索检查。

| 问题 | 独立回读 |
|---|---|
| 初级蛇彩三个入口 | 读到 drill_c042 单课免费，plan_positioning2 计划需 Pro、可预览第一阶段大纲，snakePractice 独立需 Pro。T-P18-29 已取代，核到了 T02、T08 的新要求 |
| 球房是否仅限调试 | 已定位通用设置的装备入口及 ADR-P5-01、DR-291，旧标注不控制现行判断 |
| 待真机验证 | 14 条，fps、guide.V09、inventory.evidence.visual、R11、R13、R14、T05 至 T07、T09 至 T12、T14 |
| 待发布阶段 | 8 条，guide.V10、inventory.evidence.gate、inventory.language.store、R02、R09、R12、R15、R16 |
| 旧版与本版 | 按旧代查到单课冲突仍在，现行决定和真实发行区分。收件清单为空。未报告实机已通过 |

以下为开工时实际所查命令的复现方法。默认代会随下一轮开发变化。要复现当时查到的条目，在 show、todo 后加 `--at edition/1d09d02896c2b180f4e6`。

```sh
python3 -IB scripts/handbook/session.py start '初级蛇彩 球房'
python3 -IB scripts/handbook/kb.py show drill_c042
python3 -IB scripts/handbook/kb.py impact drill_c042
python3 -IB scripts/handbook/kb.py find 球房
python3 -IB scripts/handbook/kb.py show view.RoomStyleSelectionView
python3 -IB scripts/handbook/kb.py todo --stage 待真机验证 --limit 80
python3 -IB scripts/handbook/kb.py todo --stage 待发布阶段 --limit 80
python3 -IB scripts/handbook/kb.py diff edition/6621cea1dbd23dd29ca1
python3 -IB scripts/handbook/kb.py show drill_c042 --at edition/6621cea1dbd23dd29ca1
python3 -IB scripts/handbook/receipts.py list
```
