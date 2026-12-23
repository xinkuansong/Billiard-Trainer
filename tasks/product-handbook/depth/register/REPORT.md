# register 分区逐条核实

固定代：`docs/handbook/editions/ae24019eecf6b5304a76/handbook.json`。选择条件严格为 state=待核 且 ID 以 archive. 或 inventory.market. 起首。实际 508 个 ID，较委派所述 507 多一张全球发行总表 inventory.market.policy。该总表有同样的前缀及状态，纳入本区。

| 范围 | 条目 | checked | pending |
|---|---:|---:|---:|
| 历史登记 | 332 | 289 | 43 |
| 独立地区登记 | 175 | 175 | 0 |
| 全球初筛总表 | 1 | 1 | 0 |
| 合计 | 508 | 465 | 43 |

- 正文历史引用 2894 处：逐行重新读取原始登记文件，以实际原行复核编号、标题或变更类别、引用位置与固定代 claim 值；匹配 2894，失配 0。保留原 claim 行号并为每页写入具体编号、题名、记录类别和数量。64 处原条目明确标有“关系待核”，涉及 43 页；保留 pending，其余页仅核历史定位。
- 175 个地区逐行按两字国家或地区编码复核身份、分组、当前流程评估、发行决定，匹配 175，失配 0；补充原表对应开放前条件。由独立原表重新计数 6 个上海单区建议暂缓、21 个现行依据不足、148 个逐项待核，175 个发行决定未确认。全球总表原件与合计一致。
- 历史原件的过往验收状态及历史记录之间的继承关系不因此升级为当前实际实现。市场条目核实的是 2026-12-19 的登记事实，具体法律适用、生产措施、当地交易和正式批准保持待查。
- 自查命令：`PYTHONDONTWRITEBYTECODE=1 python3 tasks/product-handbook/depth/register/check_register.py`。实际输出 selected 508、historical occurrences 2894、markets 175、archive checked 289/pending 43、inventory checked 176、distinct evidence refs 3074、result readback equal。六字段、证据格式及范围、键覆盖、JSON 读回逐条断言。
- 仅产出 register.json 及本区局部程序和报告。未运行共用 sync、review、verify 或 session，未触发应用构建、真机、生产或商店操作。
