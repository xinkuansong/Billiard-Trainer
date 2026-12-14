# G4 Native r3：独立审查与精确计时回放

2026-12-09。仅新增 `output/performance-wave1-20261209/g4-native-analysis-r3/` 及本报告；未改生产、探针、r1/r2 历史解析器或冻结源，未访问远端/运行 App。已 pin 主控封存的 r3 原/候选源；后续 r4 UI 快照必须另行核身份，不能沿用 r3 自报通过。

**交付状态：100 项本地合成测试通过；实际 native 兼容性尚未执行。** 原生试跑、全业务 G1、视觉/GPU、G4 三轮与 G5 均未由此完成。计时子证书不会跳过完整 archive 比较，也不会自动开放 formation/训练 payload。

## 独立审查结论与可闭合边界

已全文读 timer README/IDENTITY/404 行补丁/192 行 recorder；亲读三 overlay 的实际插桩与上下文、start/resume/flush/settle/complete、页回调、保存模型、真实 UI 驱动和 seed。未声称完整重审 3,000 余行 FreePlayView。确认新增块去除还原原源码的主控证据；本解析器另外核两侧冻结三文件及 consumer/model SHA，详见 `SOURCE-REVIEW.json`。

| 问题 | 本次处理 |
|---|---|
| Scalar 的 JSON 数值和真实位值不是同一种证据 | 以无符号十进制 UInt64 bits 还原 binary64，要求 finite/值一致。实际本机 Foundation 双阶段编码证明仅负零 numeric value 会变成0，精确接纳这一表示转换；运算保留原 bits。不泛化 ULP 容差。 |
| Date 运算顺序会影响末位 | 任务隔离 Swift/Foundation oracle 实跑8组；直接 reference-seconds 相减、Swift max、加A。先转 Unix 再减在2组产生不同结果；拒绝该捷径。Swift max(0,-0) 取-0已验证。是本机 Foundation 证据，不冒充远端 iOS 二进制测试。 |
| probe semanticStatus 只是待验声明 | 必须仍为 `requiresExternalExactReplay…`；伪填 passed 反而拒收。只在严格回放后产生受限 `exact_Date_input_rule_replayed`。 |
| 段内系统时钟变化不可由该schema排除 | 证明原规则对真实记录 Date 输入的结果。负向端点照原 max(0,…) 回放并报告 anomaly，不改公式、不自动归因于候选回归；不声称绝无正向跳时，也不新增这项强制门槛。 |
| post-action 与内部before的证据粒度不同 | after raw 与同次导出的 current 完全绑定；before没有timer事件索引，只能要求其timer值匹配已重放保存状态、完整raw保留参与A/B。明确 `beforeSnapshotExactEventIndexProven=false`，不称逐次中间save成功。 |
| 未插桩的 awaitingShot / updatedAt | 只开放真实显式击球→prepareShot的 false→true，须有该label和playback>0、原draft/rules guard，结束须匹配settle。`savePlacedBoard`是拖球结束路径（FreePlay:1019–1029），另有DEBUG fixture:1902；当前脚本仅拖控件、未拖球。开球/规则选择/改评分也非本脚本已证动作；未解释的 updatedAt/phase/attempt变化仍unsupported，不忽略、不扩探针。 |
| 首入合法旋转俯视枚举 | 核旧任务 FreePlay:2266–2269真实size回调。只在 daily-first-entry stop seq3 的 before/after允许topDown2DRotated，后续set3D消费者要求perspective3D。没有原始几何则不声称orientation因果。 |

## 最小严格合同

1. 原 envelope、内存 schema2、PID/runID、完整phase ledger/occurrence/附件SHA/顺序/CPU finite/端点及绝对高水位门槛保留。新增 dailyTimer仅出现在snapshot/stop/stopPreview/finish；ping不能伪带此字段。非daily必须不可用、空事件/无current且daily档案仍空。
2. 从实际首个ping档案绑定carry-in：game/seed52/phase、A=65、shot/foul/retry、6球初始盘面和完整初始rules逐项核。65是历史给定累计，不从startedAt推导。每次新controller从上次保存状态恢复，同run attempt 的game/seed/day/startedAt不变；同View重现不补造原代码没有的resume。
3. 256事件/8controller/8层嵌套上界、累计前缀不可改写/截短、sequence连续、operation进入编号连续且同步栈匹配。页面begin/end都核；上下文变化与真实callback对应，首appear内部计时仍持有旧hasAppeared context，直到appeared才更新。visible=false的disappear开头允许尚未flush，返回必须关闭。
4. resume仅按S=nil且draft存在；不添加phase==playing假守卫。flush受理才消费真实end并更新A/updatedAt/清S；guard拒绝无clock无变更。settle三条件guard及唯一timestamp、局部accrual尚未增加shotCount/updatedAt，再核真实发布；complete→flush只计剩余活动段并原样带入completion。未完成操作/错误/溢出/重开/未知转移拒收。
5. 同次raw SHA/base64/byteCount/json/完整已知模型校验，timer字段逐位绑定；同时保留所有盘面、规则、计数、评分可选键、completion元数据。当前seed无scoring；非空scoring/scoringSummary没有擅自开放，明确unsupported。formation/progress及非空训练payload仍由原拒收保护，交独立业务模块后再由主控整合。
6. `compare_daily_indices`/CLI重新验证两侧完整index后，才比较每个before/after支持档案的全部业务叶。仅对已经各自重放的A、不可变本run startedAt、已证明保存角色的updatedAt和实际completion构造Date作显式角色替换；其它键/数组/整数/坐标bits一项不丢。不把整archive SHA差异归为“都是时间”。

## 真实验证与产物

- `SELFTEST.log`：100 passed，包含原58项拒收意图、计时正反例、真实`validate_index`完整daily序列、CLI跨包逐叶对照、before业务/时长变异、prefix篡改、错误guard/endpoint/栈/可选键、缺settle的finish拒收等。全为明确合成材料，不是原生采样。
- `DATE-ORACLE.json`、`date_oracle.swift`：实际本机 Swift/Foundation8组结果；`PARSER-SELFTEST.json`记录版本/命令/范围。仅生成任务私有compiler cache，进程结束后已移除该cache；未执行iOS工程构建。
- `native_receipts.py`：原外壳+严格接线，单index仍报告结构/计时范围；`daily_timer.py`：schema/精确回放/完整raw支持范围比较。`PARSER-CONTRACT.json`、`SOURCE-REVIEW.json`、`R2-DELTA.patch`给身份/变更依据。
- 早期合成失败留档：`BASELINE-FIRST.log`为拒收错误文字缺少旧断言关键词，改为列完整required/missing/unknown字段、未删断言；`INDEX-FIRST.log`为反例选中snapshot而非含before的stop，修夹具位置，未放宽解析规则。最后100项全部通过。

使用（在分析目录）:

```sh
python3 native_receipts.py INDEX.json --output report.json
python3 native_receipts.py BEFORE_INDEX.json --compare-with AFTER_INDEX.json --output comparison.json
python3 -B -m unittest discover -s . -p 'test_*.py' -v
```

## 冻结来源与剩余

- before r3 snapshot：`c82ddbcdf7d380b90246f82ace2ce19629bea801318faec14af833bfc9bdecb1`
- after r3 snapshot：`a73660072c8b8e82e87ee706fdc515cb4a6f5d84b6f909a15062d0d62af5a2de`
- measurement producer：`17b240a5aebe8fbc4d79888d131f0243319a2b4d453eacd326001b4492976921`
- seed：`674c95544e165efd341565ad7e5cfde0cd7eb51f88b6d76187c92b2d95753d64`
- r3 UI：`3021205e090174dce32ba85b222c3a51cf1b9483a528084cf89109dba9dcce03`
- 原 r2 parser仍为：`b3556b92fbb3dde230fccef341de641ad17e616bd307e7aa831181ec2e0edab1`

下一步由主控独立复跑并用已校验原生附件校准；任何真实未覆盖字段/转移先拒收并解释，不能临时归一化。绘图首次nil→空对象导致的UI修订属于新r4身份；当前r3工具不会接受其新snapshot/producer组合。完整G1/G4还须独立业务模块、原生四流程/三轮、实际结果等价与设备证据，不能用本子证书替代。
