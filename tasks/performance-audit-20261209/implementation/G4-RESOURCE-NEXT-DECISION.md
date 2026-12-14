# 首批资源验证的后续范围

2026-12-10，主控裁定：**当前不新增资源采集作业，先完成已准入的Daily与Arrangement补证，并补齐逐批资源账本。** 不降低原G4的30对离散、冷热分开、3轮原生及分配/峰值/常驻要求；未证部分仍为待验，不签发整批通过。

[资源方案](../../../output/performance-wave1-20261209/allocation-g4-after-r4-next-scope/PLAN.md)与[独立方法审查](../../../output/performance-wave1-20261209/allocation-after-r4-scope-challenge/REVIEW.md)均由主控全文审读。600条trace来自新定义10个资源套件×30对×两侧，900来自15个独立profile；它们是方法与粒度选择的条件预算，原合同没有直接指定这些数量。四域8条接线试采也未自动准入。

## 当前统计能说明什么

R1b r4的一对原始trace完整、同二进制两独立PID、业务及自然释放一致，公开Statistics守恒已核。其Heap总量包括录到的启动、ready/go轮询、夹具、预热、工作、验证、编码和退出；两侧ready轮询实际19/13次，录制时长也不同。主控亲读真实launch和runner边界，不能把总差归为writer收益，也不能反向断言全部来自轮询。

30对交错可以描述该完整工作包的重复分布，不能自动分离缓存持有净字节或纯冷/热窗口。累计分配、当前持有、进程绝对峰值是不同指标，需并列报告。既不通过扣floor或样本内除法制造归因，也不把精确拆出全部allocator/框架字节升级为原合同的新门槛。

## 接下来实际做什么

- 保留已完成的600对CPU/wall/mainCPU原始结果及既有G1/G2、受控画面和自然释放证据，不重复相同测试。
- 逐批列出新增/延长持有的对象与元素规模、owner、释放/失效路径及真实证据边界；逻辑规模不冒称实际堆字节。
- 原生业务可比后，优先复用原有resident、footprint及两个PID生存期绝对高水位字段。诊断轮计时不混入收益，高水位不相减成操作峰值。
- 账本若仍暴露某缓存明确未观测的持有/释放状态，再审该状态的有限观察；如确需整进程分配趋势，先冻结一个清楚的问题和原30对口径，不直接铺开五域大矩阵。

本决定只收敛测量范围。旧513已知分配控制、List差额、历史截断、PAIR1严格拒收与G4/G5缺口全部保留；没有新增生产改动、构建或资源录制。

## 已完成的资源账本

[五批资源账本](../../../output/performance-wave1-20261209/wave1-cache-resource-ledger/LEDGER.md)已完成并停写；主控全文审读、核101条SHA/大小/full mode输入，另从52个真实action原件重新比对完整action/settling对象、runID/PID/sequence与既有汇总相同。12生产文件与integrated-r11仍逐字一致；[主控复核](../../../output/performance-wave1-20261209/wave1-cache-resource-ledger-root-review/RESULT.json)。

A1a的派生存储随实际存活完成结果和路径点总量增长，不能把三槽当全部owner或给固定MiB；R1b每个合格材质最多一个同色标记，实际49槽自然释放有证，但private标记自身未单独weak观测。D1是同次求值的字典/数组，SwiftUI闭包可延长持有，已有未保存draft不是新增缓存；D4每操作最多U个成功资源，历史detail另持至多一个存在事实；D5复用原Set并延长至校验结束，不必然跨整个编码/落盘。

D1/D5已有原生1对业务可比的页面整体内存观察可复用；Daily/Arrangement原PAIR1仍拒收，不能借其读数宣称收益。A1a多owner持有、R1b同态held、D4操作context和detail事实、D1/D5较大规模暂存仍按具体状态登记未测，不将参数化逻辑容量误写成真实堆字节或内存已归还OS。

## 本轮有限补证

[A1a/D4生命周期r2](CACHE-LIFETIME-R1.md)三个真实方法及主控/独立复核已通过：测试额外owner仍持有时对象不提前释放，移除最后owner后弱引用为空；D4每次成功/抛错返回后context释放、失败不缓存、未保存字段保持。此证据补三个明确状态，未枚举所有生产owner，也不证明内存已归还OS。

[D1/D5](G4-D1-D5-NATIVE-CONTINUATION-R1.md)已按原五方法完成第三对及收尾，三对等价通过和描述性进程读数已汇总；仅统计这两域已可比的原生窗口，不混入Daily/Arrangement拒收读数，不新增分配trace矩阵。
