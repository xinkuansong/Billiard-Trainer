# 产品全书工具

[当前入口](../../tasks/product-handbook/CURRENT.md) · [查询、收尾和收件](../../tasks/product-handbook/OPERATIONS.md) · [验收](../../tasks/product-handbook/runs/Q01/2/RESULT.md)

仓库根目录运行 Python 3，建议 `python3 -IB`。数据生成和检索只用标准库。开发会话共用 [product-handbook 技能](../../.agents/skills/product-handbook/SKILL.md)，检查回执和补证见[会话流程](../../tasks/product-handbook/depth/WORKFLOW.md)。

| 模块 | 职责 |
|---|---|
| followup.py | 按稳定编号为本代待核条目标注下一项缺失证据，保留原代分类与未分配提示 |
| session.py | 开发开工查证、收尾同步、项目内补丁兜底 |
| assess.py | 绑定核实范围、补证原件和独立审校，不在普通收尾中自动签收 |
| kb.py、contract.py、reader.py | 来源定位、引用校验、排序、跨代查询与反查 |
| surfaces.py、content.py、systems.py | 视图和资产、课程与题库、计算与判分 |
| engineering.py、inventory.py、chronicle.py | 接口与权益、市场和发布、历史决定与失败索引 |
| maintenance.py、lifecycle.py | 差异、事件去重、审校、保留旧代与原子切换 |
| sitegen.py、reader.html、packet.py | 只读站点、打印和隔离交接 |
| dispatch.py、receipts.py | 第二代队列与单独的版本收件记录 |

```sh
python3 -IB scripts/handbook/session.py start '开发主题'
python3 -IB scripts/handbook/kb.py todo --limit 10
python3 -IB scripts/handbook/kb.py todo --stage 待技术核实 --limit 80
python3 -IB scripts/handbook/kb.py --help
python3 -IB scripts/handbook/kb.py inspect
python3 -IB scripts/handbook/kb.py verify
python3 -IB -m unittest discover -s scripts/handbook -p 'test_*.py' -v
```

普通使用不需要浏览器自动化。复测页面时需本地 Node、Playwright 和 Chrome。使用现场已具备的依赖。指定一个已建好的证据目录，运行 `node scripts/handbook/check_site.cjs 证据目录`。附加 `--pdf` 会刷新 output/pdf 下两份打印件，运行前保留需要的旧版本。

更改规则后先在隔离样本中试验，再按维护流程重核采集来源及旧回执。版本回执只有收件号与证据完全一致时才可作为相应制品的依据。
