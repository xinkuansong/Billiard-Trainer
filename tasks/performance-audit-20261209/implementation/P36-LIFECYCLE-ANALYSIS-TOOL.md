# P36 lifecycle-r2 分析器交付

2026-12-09；Test Engineer，同会话模型。**隔离工具准备完毕，79 项本地合成自测通过；尚未消费真实 r2 附件。** 主控告知原版原生方法已通过并归档，但这一状态没有混入本工具自测，也没有被用于任何 P36 因果结论。停写交主控独立审查；不改生产、探针、冻结 App 源或历史解析器，不操作远端/设备。

工具目录：[p36-analysis-r2-preparation](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-analysis-r2-preparation)。使用入口与限制见 [README.md](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-analysis-r2-preparation/README.md)；沿用 [只读预飞](P36-LIFECYCLE-ANALYSIS-PREFLIGHT.md)，不修改其历史“尚未实施”状态。

## 已实现

- `source_contract.py` 实际核两侧各 5 文件及 manifest，共 10 项源身份；原 protectedPlacement/clearance 尾段 5,175 字节逐字提取，SHA `5b8ff9432d23ba93305d89432849948690dd42ec1eff3dbf2105e497dfa0b694`。只加 Foundation/CoreGraphics 壳；独立 validity 包装也逐字核对原 bounds/valid 闭包。
- `make_index.py` 从实际导出 manifest 和 activities 的原 attachment title/name/UUID/payload/time 构造索引；不猜导出文件名。校验 job/source/selector、fetch、真实单方法执行结果/设备、18 份目标附件，不能索引只选择重复 occurrence 中的一份。外部 Apple 元数据完整原件以 SHA 保留；trace 业务 payload 严格字段白名单。
- `p36_schema.py` 校验完整 cumulative emit 前缀、4096/64 容量、所有计数和合法省略、actual Published incoming 摘要、可见性前后、真实 previous 写入、epoch 初始 0/重复可见入口、projection 连接和 revision。evaluation 序号缺口必须计入 seen/omitted，不能假装前 8 次也被合法省略。
- `analyze.py` 绑定三次 launch/九个阶段，保留完整事件、每条 solver 输入/输出、相机原值、匿名节点矩阵和 nil→nonnull 发射区间。先按本机原算法精确重放，再把“记录输入不同”“不同合法 previous 被原规则保留”“重放未闭合”等分别报告；不抹掉数组顺序或几何差异。
- 原算法与无 previous 的**离线反事实**分别输出；反事实不计作 App 实际调用。按原 Swift CGFloat/Equatable 比较，不增加容差，同时保留 JSON 重建的 Double bits。每条记录结果不同均留存，失败方法维持 partial，完整视觉/性能放行始终为 false。

## 实际验证

[SELFTEST.log](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-analysis-r2-preparation/SELFTEST.log)：`Ran 79 tests in 2.074s / OK`；[逐方法 SELFTEST.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-analysis-r2-preparation/SELFTEST.json) 记录 79 执行、0 失败、0 跳过与实际命令。日志 SHA `41f21d8769ecc6f105509d22ece8278d5a6852d57143c2590a65cc80efa4c68c`。这是工具测试时长，**不是 App 性能值**。

实际编译/执行了任务目录中的 macOS 纯 Swift 程序，`-Onone`、Foundation/CoreGraphics、64 位 CGFloat；命令、Swift/机器身份与源/二进制 SHA 存在 `build/placement-*.json`。没有 App 类型检查、模拟器或真机执行。已知结果覆盖原合法 previous 返回、1 ULP 变异拒收、无空间/无交集 nil、原缩径到 96、四类硬障碍与其他球软惩罚。完整 `manifest/activity → index → raw/report → launch → Swift → A/B CLI` 用合成原形数据真执行，不能充当实际 App 附件分析或独立算法正确性金标准。

首轮真实失败保留在 `SELFTEST-FIRST.log` / `BUILD-FIRST.stderr.log`：61 方法中 12 个 error（含类 setup/子案例）来自独立 `OriginalValidity.swift` 缺文件级 Foundation/CoreGraphics import。仅修包装 import，原算法原文未改，未删/放宽断言；第二轮 72、第三轮 77、最终 79 方法通过，历史日志保留。

## 独立审查入口与边界

| 文件 | 当前 SHA-256 |
|---|---|
| `p36_schema.py` | `81554b4e081101ef7277eea87d1b6a22db1b35e70ea77645a7d42cf23336fc07` |
| `analyze.py` | `5bdf4e6ac2f1fdb7b0c0de0ea42af7c6d619cf560f21473d09f0d0b4003c8e20` |
| `make_index.py` | `e216058b466cf6bdce097d2646d2c2a070664fd175f0589947b505b3219dfece` |
| `FrozenPlacement.swift`（含 imports/空 enum 壳） | `ea57807c4eb92511b641922b3e27afbacf06c7d3700d314f1e61f8fa14585e0f` |
| `OriginalValidity.swift` | `cc84b96ffc6323902291e3f5de208c7f9cc05dd97a79825fd21032394a04b0b3` |
| `main.swift` | `1a22664def0cca4373d6264991d0818adf1a2d6a0333a17fcccfd7f1955677b6` |
| `swift_replay.py` | `139ed03fc3a8d02620e575b86e6e64f2de343edf1fe88f59f06c85bed5b07133` |

源合同和其余准备器文件见目录 `FILES.json`；它不把可重建的 module cache 当证据。工具只接受当前 r2 身份，不追认未来探针/UI 修订。

仍明确保留：无外部 nonce（只有 sessionID/PID）；AX getter 可能早于 `.value` 读取窗；retention 会省略部分同结果输入；snapshot 是摘要而非全路径；sceneMode 的粗分支不能独自证明机位；相机是 solve 后顺序读取；节点没有 ballKey/parent/model/home/实际纹理绑定，工具仅作匿名同 session/observer 节点追踪，未作球号/姿态根因推断。自动选择的是匹配相机子集的首个**保留**手势内记录，不能称切镜后首次 evaluation。nil→nonnull 间无隐藏回调也不证明同 runloop 或由优化变快导致。

**下一步：主控先审工具并独立复跑，再使用已校验的真实 before-r2 原件；真实 schema 如有差异，按 producer/导出依据提出修订并补拒例，不能修改原件或降低断言。原 P36/r6/Pad P40 未决保持。**
