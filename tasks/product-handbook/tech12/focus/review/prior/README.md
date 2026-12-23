# 历史索引提供器变更复核

qa.focusprior.1222 · WORK 2d388ecefbf5d034c159 对比 e45735c4c32d54b76bde。复核范围仅 archive.*。

- 生成器差异为 inventory.py 与 surfaces.py。inventory 提供的可比条目内容变化仅见 inventory.brand.surfaces、inventory.brand.tab。[历史入口](../../../../../../scripts/handbook/inventory.py#L166-L170)继续调用 chronicle.entries，chronicle.py 摘要相同。当前代码与本代生成器指纹一致。
- 从原件重新读取历史入口，334 页全数匹配。两代正文、来源、关系、编号、题名、限制与例外一致。2915 条断言除复核状态外逐字段相同，逐条以原代审计账本核对旧回执与本代输入，均匹配。本代由提供器变化转待核，旧断言回执已失效，故[新代复核候选](review.json)含全部 2915 条。已核对事件格式并读回。
- 逐一核对 2915 处索引和 168 处补证，共 3015 个不同引用。9 份原件的文件摘要和各行段摘要均与两代一致。334 项登记、证明摘要及独立签名逐项重算一致，断言复核后原签名仍适用，[需重签的结论](findings.json)为空。
- 仅确认历史记录位置。未操作同步、签收或运行测试，不据此确认功能、设备或发布。
