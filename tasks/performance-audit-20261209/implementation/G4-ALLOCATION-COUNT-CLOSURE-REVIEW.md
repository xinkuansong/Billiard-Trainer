# G4 分配计数最小路径复核（只读，2026-12-10）

结论：找到了 Apple 公开支持的按时间导出入口，已在本机真实执行；它能缩小 Statistics/List，但本次实际输出仍不满足“精确业务 phase 分配计数”。G4 分配门槛继续未闭合。此次没有修改 App、采集器、旧报告、冻结件或 trace，没有新增录制、远程操作、模拟器操作或 GUI 操作。

证据目录：`output/performance-wave1-20261209/allocation-count-closure-readonly/`。`RESULT.json` 由 `analyze_exports.py` 从原始 XML 复算；导出脚本、每条命令、exit code、stdout/stderr、两次失败参数尝试都保留。只对新 APFS clone `query-clone.trace` 使用 CLI；旧原件 172 文件 SHA/size/mode 与此前冻结清单一致，既有关闭 GUI 副本及本次 query clone 也未改变。

## 1. 实际公开入口与版本

Apple [Xcode 27 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes) 的 Instruments 条目 171320057 明确提供 `time-start`、`time-end`、`duration` 用于 `xctrace export` 的时间范围。

本机实际版本为 `xctrace 27.1 (27A9275)`，原 trace 录制器为 `26.0 (17C52)`。本轮没有在远端 26.0 测试这些新参数，不能声称两版本都支持。27.1 的 `help export` 没有列出这些参数，但实际解析器接受整数单位：

- `--time-start 2.182758500s`：exit 49，拒绝该值。
- `--time-start 0ns`：exit 49，拒绝该值；前缀查询改为省略 start，不擅自把 0 改成 1。
- `--time-start 2182758500ns --time-end 2793868208ns`：exit 0，Work Statistics/List 实际输出明显缩小。

实际成功命令格式（路径及整数来自保存的 command.json；不是待验证伪命令）：

```sh
xcrun xctrace export \
  --input '/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/allocation-count-closure-readonly/query-clone.trace' \
  --time-start 2182758500ns --time-end 2793868208ns \
  --xpath '/trace-toc/run[@number="1"]/tracks/track[@name="Allocations"]/details/detail[@name="Statistics"]' \
  --output '/tmp/g4-work-statistics-review.xml'
```

改 `detail` 为 `Allocations List` 可得到同次工具范围的列表。此命令的成功只证明范围作用于该 legacy detail，并不证明它严格使用闭/开区间的纳秒事件谓词。

## 2. 30 条 / 5,248 B 的实际差额

| 口径 | 数量 | 字节 |
|---|---:|---:|
| 全程 Statistics：Heap + Anonymous VM | 120,939 | 110,934,112 |
| 全程 All Allocations List | 120,236 | 110,872,464 |
| Default List 中 All List 未包含的 0 时刻集合 | 673 | 56,400 |
| 两份 List 按实际 identifier 联合去重 | 120,909 | 110,928,864 |
| Statistics 与联合 List 的剩余差额 | **30** | **5,248** |

差额全部位于 Heap 类别：32 B × 19、64 B × 2、512 B × 1、1,024 B × 1、1,536 B × 1、16 B × 1、144 B × 1、224 B × 2、336 B × 1、496 B × 1。没有缺少的 VM 类别。`count-events` 不是分配对象数，不能替换 `count-total`；全程 Heap 的 221,500 events 与 120,876 allocations 是不同字段。

新范围导出进一步定位了**响应集合中的差额**：

| 工具查询范围 | Heap Statistics 数量 / 字节 | Heap List 与 Statistics |
|---|---:|---|
| 省略 start，end = Work begin | 113,529 / 13,688,320 | 补入已存在的 673 个 0 时刻对象后，仍差同一 30 / 5,248 |
| Work begin → Work end | 610 / 10,499,472 | 逐类别数量和字节全部相同 |
| start = Work end，省略 end | 6,737 / 1,189,072 | 逐类别数量和字节全部相同 |

三个 Heap Statistics 响应逐类别相加等于全程 Heap Statistics；三段 List 的 identifier 联合恰等于全程 All List。Heap + VM 总项有一条重叠：`identifier=206844`、2 MiB `VM: MALLOC_LARGE`，同时位于前缀与 Work；减去这条**实际可见交集**后，总项也逐类别守恒。不能把该 VM 和同地址的 2 MiB malloc 再加成两份业务堆分配。

这比“差额位置完全未知”更具体：30 条差额出现在前缀导出响应，Work 和后缀响应没有 Statistics/List 总数差额。但仍没有这 30 条各自的 identifier/address/timestamp，不能把此响应定位升级为它们全部发生在严格 Work 边界之前，更不能推广到其他 trace/正式业务窗口。

`identifier` 也不能用来猜缺失时间：联合 List 的数值 ID 范围 0…221601，中间有 100,693 个间隙，并非仅缺少 30 个连续分配编号。

## 3. 精确窗口的实际反证

List 的原始 XML 只有 `timestamp="00:02.334.218"` 这类**微秒显示格式字符串**；没有对应的原始整数纳秒字段。下表差值是将该字符串换算为纳秒后与真实 signpost 整数比较，**不是测得的分配时刻纳秒值**，不能追加 125 ns 容差或声称已校准取整方式。

| 请求窗口 | 被纳入的行 | XML 显示时间与请求 end 之差 | 独立身份依据 |
|---|---|---:|---|
| before Work | 206844 / 2 MiB VM | +4,500 ns | 与 Work List 实际交集 |
| round 0 | 207133 / 16 KiB malloc | +4,250 ns | 收据证明它是 round 1 首块 |
| round 1 | 207550 / 16 KiB malloc | +2,917 ns | 收据证明它是 round 2 首块 |
| round 2 | 207818 / 16 KiB malloc | +750 ns | 收据证明它是 round 3 首块 |
| Release | 208088 / 512 B ArrayStorage | +1,500 ns | 无整数 allocation time，不能精确归属 |

前三个 round 的 Statistics 与其 List 各自完全一致，但分别包含“本轮 128 个已知块 + 下一轮 1 个已知块”；相邻轮的交集正是上表 16 KiB 对象。round 3 包含自己的 128 个块；其首块 XML 显示值比 begin 小 125 ns，是已有量化歧义，不能用该显示值否定真实收据/source 顺序。

因此，至少前三轮确实发生了跨轮纳入；不能把问题全部解释成展示精度，也不能凭经验假定“总是减最后一条”即可修复一般业务数据。当前没有文档证明这种边界纳入的机制、是否覆盖所有类别、空窗口及 realloc 行如何处理。

另一个独立控制：对 `data/table[@schema="os-signpost"]` 使用完全相同的 Work 参数，输出仍是与无范围导出相同的 12 行，包含原始整数时刻 `2793868291`、`2793934500` 的 Release begin/end（都大于 Work end `2793868208`）。这些是 schema 的整数值，**没有微秒显示精度歧义**。该次 schema 查询没有体现同样的裁剪，不能假定范围参数对所有 table 生效。

最初用 TOC duration `5.564193 s` 作为后缀 end，也没有涵盖全部 List：实际导出的末行显示到 `6.847475 s`。因此正式分析不能拿 TOC duration 截掉尾部；本轮另存了省略 end 的完整后缀，有限 end 试验也保留。此处只报告两个输出时域不同，不臆测收集/停止的内部机制。

## 4. 当前能证明与不能证明的内容

能证明：既有 trace 中 513 个已知 malloc 块均按实际地址、size、identity 匹配，共 10,485,760 B；新 Work List 同样完整包含它们。该 Work 工具响应的 Heap 总量为 610 / 10,499,472 B，和其 Statistics 逐类别一致；上述 30 条残差被定位到前缀响应；公开时间参数真实可用。

不能证明：任意正式业务 phase 的精确分配数量/字节、30 条各自事件时刻、一般末端纳入规则、释放时间或区间瞬时峰值。Work 本次一致不证明所有 15 profile / 1,200 个阶段都一致。也不把 receipt 的 513 次请求当实测总分配数，不改变 seq896 的 failed 状态，不把 seq906 的 5 wrapper 通过说成分配采样通过。

SDK 兜底也不成立：本机公开 `malloc_statistics_t` 只有 `blocks_in_use`、`size_in_use`、`max_size_in_use`、`size_allocated`；这些是存量/高水位/保留空间，不能用差分伪造累计分配次数。公开 Instruments scripting dictionary 只暴露 document 的只读 name/modified/file，没有可直接设置精确范围的 command。Apple 对 [Allocations Statistics 的说明](https://developer.apple.com/documentation/xcode/gathering-information-about-memory-use) 支持用 Statistics 查看数量和大小，但没有解决本次 export 的边界行为。

## 5. 最小后续方案

1. **保留并复用本轮整数 ns 导出脚本作为能力探针，不接入正式验收解析器。** 原/候选实际录制继续不能靠“同样偏一点”取消边界错误；上一轮的 30 对、连续 3 轮、内存门槛不变。
2. 如继续验证精确范围，最小输入就是这份既有 trace 的四个 round。通过标准必须是每轮完整 128 个已知块、邻轮交集为 0、Statistics/List 逐类别守恒，并有可复核边界，而不是任意删除末行。可将本次命令和反例交给 Apple 澄清/反馈；在 UI 恢复可用后，主控可仅在另一副本将 inspection range 精确绑定到 signpost，再看它是否仍复现同一个 legacy detail 问题。**GUI 操作本身不保证修复；本轮没有操作 GUI，也不需要新增录制。**
3. 未取得可解释的边界合同前，不能把 whole-process Statistics 代替分支/profile 对照，也不建议新增大量进程规避。现有自然释放 98 槽、native PID 生命周期绝对 resident/footprint peak 继续提供各自证据，不能替代 allocation count/bytes。

当前没有一个已证明、可直接封入正式 G4 的更小精确计量替代。新公开入口减少了 GUI 依赖，也缩小了差额定位范围；边界的实际反例仍要求 G4 分配保持未闭合。
