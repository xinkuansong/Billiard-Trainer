# 公共完整分配历史能力验证

2026-12-10。两次本机独立 C 程序已经实际运行，`malloc_history -allEvents` 成功导出，目标均通过所属管道正常退出。**这只验证工具能力；尚未测 App 或 Simulator，不关闭 G4。** 主控逐项核验交付文件，并从原始文本独立重算事件与窗口；没有改生产代码、旧 Instruments 证据或全局分配器配置。

| 实际场景 | 已知成功分配 | 已知释放事件 | 请求字节 | 已证明的范围 |
|---|---:|---:|---:|---|
| 单线程短命与地址复用 | 126 | 126 | 692,928 | 252条事件与原调用账本逐项匹配；118次额外同址分配 occurrence |
| 保留标记、calloc/realloc、三个worker | 53 | 47 | 1,061,121 | 99次API操作对应100条已知heap事件；全部392条公开事件解析，6个标记在查询时仍存活 |

第二轮包含一次失败 realloc：返回 NULL/ENOMEM，旧块有效，未出现对应成功分配事件。同址 realloc 64→32 实际表现为 FREE旧记录＋ALLOC 32；迁移 realloc 另有 VM backing 事件，不能重复加进 heap 请求字节。调用次数、成功分配次数、请求字节、allocator可用尺寸、VM和存活量必须分别报告。

按两个实际保留标记的文本事件序号划界，两个同步窗口分别得到28次／1,057,751 B和18次／2,509 B，与独立调用账本一致。第三个窗口为0，但被明确延迟的worker随后确实分配并释放333 B，原文完整保留。这直接表明同步窗口不能自动代表业务的全部异步后果。

11条源码规定的先后关系均满足，10个离线反例均拒收；同时放行的两个worker本轮没有观察到事件交错。公共手册也没有明确承诺跨线程线性化顺序或导出原子截点。因此这里只接受这个已知工作、指定工具版本的观察结果，不能外推任意并发App的精确阶段计数。NoCompact日志、保留标记和导出协议自身有成本，不能与未插桩CPU或帧率结果混用。

原件和完整方法：

- [单线程能力包](../../../output/performance-wave1-20261209/allocation-full-history-local-capability/README.md)，32件清单；[主控独立复核](../../../output/performance-wave1-20261209/allocation-full-history-local-root-review.json)。
- [多线程与保留标记能力包](../../../output/performance-wave1-20261209/allocation-full-history-concurrency-capability/README.md)，30件清单；[主控独立复算](../../../output/performance-wave1-20261209/allocation-full-history-concurrency-root-review.json)。

下一步仅准备最小Simulator能力验证的执行设计，核实际进程身份、环境传递、公共工具权限、完整文本规模及正常退出。App实际工作接线、完整样本、跨侧比较与分配收益均待验证；旧 Instruments 的30条／5,248 B明细差额继续保留，不能由新工具反向补证。
