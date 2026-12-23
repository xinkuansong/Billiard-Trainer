# 历史索引独立核对

qa.focushistoryidx.1222 直接装载已核 8101d6cfaabb051ba39b 和 WORK d447169535ab99343351。限后者 318 个待核 archive 页。仅核历史编号与引文性质，不据此判定产品生效、运行效果、签收或上线。

两代 manifest、handbook、审计账本摘要通过。重算两代断言输入、旧 2,832 条断言签收、318 页旧补证签名，均相符。按原件重新取历史条目，与新代逐项核对 key、来源、性质、内容、条件和例外。8 份文件摘要与指定新代一致，按修订后位置核对 2,929 个不同引文。旧 2,832 处全部原文同摘要，其中实施日志 1,182 处行号加 4，界面规范 723 处加 2，其余 927 处不移。另有 40 页 161 处加长证据（158 个不同引文），实施日志 111 处、失败日志 49 处、阶段卡 1 处，迁移后摘要全同。补证中的 60 个归档行号不移动。

新增 DR-513 仅三条。tasks/IMPLEMENTATION-LOG.md 第 1–3 行记录年龄确认与游客入口，tasks/UI-IMPLEMENTATION-SPEC.md 第 1 行变更记载和 3947–3949 行标题、说明对应。docs/00-讨论记录.md 第 2744–2746 行为并行追加的年龄与游客决定，第 2748–2750 行为训练成功率决定，均无编号标题，正文中的链接不计入新编号。蛇彩决定在第 2740–2742 行。三者均不改变旧 146 处讨论记录引文。

review.json 按指定代只列 2,834 条待核断言，排除已复核的 archive.dr.021.03/DR-030.6a311534775c.1。findings.json 只列该代登记已正确的 archive.fl.091.04。其余 317 页旧证据行号尚未迁移，不可按旧登记签收。主控迁移后需按迁移后的代回读。

## register.json 最小修订建议

以下为以旧签收页 a 和指定新代页 b 为输入的内存补丁。names 为本组 318 个 ID。须保留额外引文，不能仅复制 sources。

```python
def move(ref):
    p, r = ref.split('#')
    off = {'tasks/IMPLEMENTATION-LOG.md':4, 'tasks/UI-IMPLEMENTATION-SPEC.md':2}.get(p,0)
    return p + '#' + re.sub(r'\d+', lambda m:str(int(m.group())+off), r)

reg = {n:{**a[n]['assessment'], 'evidence':[move(s) for s in a[n]['assessment']['evidence']]} for n in names}
r = reg['archive.dr.511.01']
r['evidence'] += b['archive.dr.511.01']['sources'][4:]
r['finding'] = r['finding'].replace('DR-511、DR-512，共4处（标题3处、变更记载1处）','DR-511、DR-512、DR-513，共7处（标题5处、变更记载2处）')
```

未修改登记、同步、签收或运行产品测试。
