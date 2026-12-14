# G4 Native：每日累计用时的业务等价预飞

2026-12-09。只读相关源码；未改生产、任务源、解析器或队列，未构建/运行。**结论：65 是给定的历史累计秒数，不是可过滤的 timestamp；最终 activeDuration 可以因真实在页时长不同而不同，但当前 receipt 不足以证明计时窗口。应保留现有 fail-closed 合同，先补最小事件证据，再按每轮实际业务时间验证，不能要求两版秒数字面相同，也不能任意放宽容差。**

## 1. 实际计时与保存路径

主真源 `DailyClearanceController.swift` 的 before/after/main 完全相同；`DailyClearanceStore.swift` 同样未变。这是相同实现身份，不是运行结果已经等价的证据。

| 入口 / 行号 | 实际语义 |
|---|---|
| task seed `G4NativeScenarioSeeds.swift`:44–58、127–146 | 草稿 seed=52、phase=playing、activeDurationSeconds=65；startedAt/updatedAt 由当次 makeDraft 的真实 Date 创建。初始全字段 JSON 与实际保存值逐项相等。65 是夹具给定的历史累计，**不能从此刻 startedAt 推回此前 65 秒**。 |
| controller `start`:331–353、`resumeActivity`:359–362 | 恢复草稿/规则/盘面后 resume。仅当 activeSince=nil 且 draft 非 nil，才以传入 timestamp 或实际 now() 设置 activeSince；不立即增加已保存累计值。guard **不是 phase==playing**，不能在验证器里自行排除 manualRacked/failed 等有 draft 的状态。 |
| `elapsedSeconds`:325–329 | 屏幕读数是 `persisted + max(0, now()-activeSince)`；active 时未保存的这一段可继续增长。persisted 不变不代表计时暂停。HUD 最终按秒向下取整（FreePlayView:1777–1779），不适合作精确累计证据。 |
| `flushActivity`:365–373 | 取得**实际 end**，`A += max(0,end-started)`；updatedAt=end，activeSince=nil，更新 draft 并 saveDraft。重复 flush 因 activeSince=nil 无增量，不能重复计入。 |
| `handleShotSettled`:376–413 | 只有 awaitingShot、playing draft、rules engine 的 guard 成立才受理。取得实际 timestamp；若 activeSince 存在，同样结算，并将 activeSince 重置为 timestamp，随后更新杆数/规则/盘面并保存。击球开始没有暂停；实际求解、播放与等待也在该活动段内。 |
| `finishCompletion`:583–595；store:151–174 | 完成先再次 flush，再把累计 A 原样转入 completion，清 draft/activeSince。completedAt 是稍后的另一次 now()，不能当作前次 flush 的精确 end。 |
| `resetAndBeginManualRack`:569–581 | 先 flush 旧局，再创建 A=0 的新局并 resume；须分 attempt，不能把重开当累计突然回退。当前 daily 脚本没有主动重开。 |

真实消费者：FreePlayView 的 onAppear 首次设置调用 start（native 副本:593–665）；onDisappear 调用 stop→flush（694–717）；scenePhase 非 active 时 flush、active 时 resume（720–751）；控制布局编辑开始 flush、结束且 active 才 resume（345–356）。`FreePlayRulesSession.connect` 在同文件:3567–3575 接真实 `onShotWillStart→prepareShot` 与 `onShotSettled→handleShotSettled`。`savePlacedBoard`、开球结果、规则选择等也会写 updatedAt，**updatedAt 不是通用的计时启动/暂停事件标识**。

持久化载体是 UserDefaults 的 `dailyClearance.activeDraft.v1` / `latestCompletion.v1` JSON（store:97–103、140–148），不是 SwiftData TrainingSession。helper 的 TrainingReadCommit generation/writeEpoch 不能当这些保存的次数或屏障。没有发现把该累计值转成 TrainingSession.duration 的消费者，不应与其它训练时长字段一并归一化。

## 2. 当前四流程证据能证明什么

`testDailyInputAndClothReleaseRound`:148–200 会真实入页、调瞄准/力度/打点、切镜、打一杆、离页，再经两种台呢设置各重入/调瞄准/离页。累计活动时间包括在页期间**所有**实际等待、AX 操作、诊断快照/编码、求解与播放，不只是被 timed 包围的动作。设置页期间应在前次 stop 后不再累计。

现有 `G4NativeScenarioSeeds.dailyState`:271–305 输出实际原始 archive、JSON/SHA、phase/规则/杆数/updatedAt/activeDuration 等；helper 输出 VM playing/computing/cameraBusy、预测就绪，以及 action/actionAndSettling 的单调时钟耗时、publication/playback 计数。**缺少 controller activeSince、实际 resume/flush/settled 时点、guard 是否受理、可见/前后台/编辑暂停的完整转移记录。**

因此目前只可严格核初始 65、数据类型/finite/非负、已观察持久化值和其它原定业务字段；不能完整证明：

- 最终 `A-65` 等于哪些已关闭活动段；首个 resume 在 setup/restore 之后，startedAt 不是其替代。
- 没有重复计时、漏算某段、在离页/后台继续计时。`vm != nil` 只表示登记对象，不能证明 activeSince 非 nil；native unregister 还发生在同一 onDisappear 的 stop 之前。
- 通过 action.wallMS 的和校正 A。它漏了动作间等待/回放/快照等，也使用 CACurrentMediaTime，而业务计时用 Date；同日/同 timezone 检查不能证明系统墙钟没调整。
- 仅由两个 raw updatedAt 推导所有区间。每杆结算虽把 activeSince 改为同一 timestamp，但未记录中间 pause/resume，且多个非计时保存也改 updatedAt。

`g4-native-analysis-r2/native_receipts.py`:257–266、408 明确对 daily raw/activeDuration 返回 unsupported_semantics；对应拒收测试:174–176 保留。此处保持，不建议删除 duration、把它归入 timestamp 忽略名单、用“±几秒/若干百分比”放行，或把 SHA 不同的整个 archive 排除比较。其它三个流程没有 daily 草稿的原定空状态、TrainingSession/DrillSet 等其它时长合同仍严格保持。

## 3. 最小可证明的任务侧记录（仅建议，未写补丁）

复用现有 native helper，新增只在任务编译条件启用的 **MainActor 非 Observable、有界内存事件表**，不加定时器、不每帧读取、不在手势中编码/写盘/抓 AX。仅在真实 timer 转移处旁路记已有值；完整性不足或 overflow 使本轮计时证明无效。

最小需要三个 task-only 接点：controller 的 timer 转移、现有 FreePlay 可见/scenePhase/编辑生命周期接线、现有 helper 动作后的导出。不能只订阅 `$draft`：其 willSet payload 与保存时点不同，而且 resume 仅改 private activeSince，不发布 draft。也不能只监听 UserDefaults 变更通知来推断所有中间写入。

每个事件保留：

- `runID / eventSequence / controllerInstance / attemptIdentity`，实际 reason、受理或 no-op、draft/completion 存在、phase、shotCount；attempt 关联 seed/day/game/真实 startedAt，不仅按 seed 跨实例误合并。
- 转移前后 **A 与 activeSince（含 nil）**；用该次业务分支已经取得的 started/end/timestamp，不二次调用 Date 来伪装原端点。记录 Date reference-seconds 与 TimeInterval 的原始 Double 位模式，避免 epoch 转换/格式化丢精度。
- 实际计入的 `max(0,end-started)` operand、结果 A、updatedAt，resume/flush/settle/reset/complete 的边界；保持原业务赋值和调用顺序，旁路记录不改产品 now、不冻结/暂停计时、不清状态。额外 monotonic 时点只供排序/时钟异常诊断，不替代业务 Date。
- FreePlay 可见、scenePhase、editing 的实际转移与上述调用关联，以证明离页/后台/编辑暂停。按真实 guard 建模，不凭 phase 或 isPlaying 猜 timer 是否运行。
- 动作后导出关联现有**实际** persisted raw archive。每个持久化对照点须匹配最近相应保存的 A/updatedAt/attempt；store.saveDraft 会捕获编码错误，所以“函数返回”本身不是保存成功证明。无需在热路径重新解码/编码整个草稿；若要声称每一次中间保存也成功，才另补 store 实际存储结果证据，不能从末态反推。

## 4. 保持严格合同的验证方法

每轮各自从给定 `A0=65`、activeSince=nil 重放事件，按源码同序的 Double 运算：

`resume: S←真实起点，A不变`；`settle: A←A+max(0,t-S)，S←t`；`flush: A←A+max(0,t-S)，S←nil`。相应 guard 不受理时状态不变；reset 开新 attempt；completion 等于最后 flush 的 A。无 activeSince 的 settle 不补造增量。

利用精确输入位模式重放并比较结果位模式（先用相同 Swift/Foundation 算术验证离线实现），再与保存 JSON 解码值核对；不以任意秒数 epsilon 修错。证明事件连续/没有漏项后，两版比较**同一业务转移/guard/保存语义**；实际 Date 端点及最终 A 允许随各自观测到的活动区间变化。全部其它规则/盘面/计数/保存与来源字段继续按原合同核验。raw SHA 用于各侧数据完整性，不能要求有合法时间差的两个原始 archive SHA 相同，也不能因此取消完整字段比较。

若存在无法解释的墙钟变化、转移缺失、保存读回不匹配、未确认的 no-op 或 overflow，计时等价保持未证，不把差值归因为优化变快。即使该计时证书通过，也只说明累计语义正确；CPU/主线程/分配/峰值收益仍由独立 G4 指标证明。

现有 `DailyClearanceControllerTests`:489–549 已覆盖 fake clock 下的 flush 幂等、后台/编辑暂停、逐杆保存与恢复，可用作算法合同参考；本次未运行，也不以它们替代真实 native 生命周期证据。下一步若不加上述最小记录，可先采 pilot 原始材料，但 parser 必须继续明确拒收 daily 的完整语义验收。

## 核读身份

| 文件 | SHA-256 |
|---|---|
| DailyClearanceController.swift，main/before-r2/after-r2 相同 | `f4faa45fb51d91f53706d25c5a06223017c9eadedddc21f3a0d53f2cad347c29` |
| DailyClearanceStore.swift，三者相同 | `02fd87c444618e0ca33c8697a87e80263562b767883b45ca0661b70a802f42d2` |
| native-r2 FreePlayView.swift（含任务登记接线） | `d785c5296e6d85fae331a3718b790255f16331a8259b356da6342046937e52f1` |
| native-r2 G4NativeMeasurement.swift | `24032200ecfae5150178adcf467d1440b7c2612ea828a247b0637b33a0b2f0c8` |
| native-r2 G4NativeScenarioSeeds.swift | `674c95544e165efd341565ad7e5cfde0cd7eb51f88b6d76187c92b2d95753d64` |
| native-r2 G4NativeContinuousUITests.swift | `3021205e090174dce32ba85b222c3a51cf1b9483a528084cf89109dba9dcce03` |
| g4-native-analysis-r2/native_receipts.py，本次只读时 | `b3556b92fbb3dde230fccef341de641ad17e616bd307e7aa831181ec2e0edab1` |
