# G4 原生 pilot r7 隔离修订预飞

2026-12-09；D05；沿用当前模型。**仅准备，未提交、未构建 App、未运行设备。** 原 r6 的 1 通过 / 3 失败、两份真实 crash 与完整附件封存于 `G4-NATIVE-PILOT-R6-RESULT.md`，不改判。主仓生产/正式测试/r6 frozen source/reader均未修改。

## 两个最小任务补丁

每侧以本侧 r6 冻结树独立 CoW 创建；4,920文件中仅两个文件改变，全部执行位保留。新前后侧仍恰为原12个性能生产文件差异、4,908项一致。

1. **任务副本 RootView.swift:60**：`if startupServicesReady, let deepLink = Self.uiTestDeepLink`。在 bootstrap 的真实 auth/entitlements、seed空库检查、initial validation、measurement.configure 全完成前，不让 `v54.todayState` 深链提前建立 MainTab/Home。仍使用原 Home fixture 和真实页面任务，不在 bootstrap 重复播种、不吞 Error、不加等待、不重启。正式 RootView未改。具体 r6 thrown Error 子类未采到，仍不能冒称已证；此次修确定的门控缺口，下一轮若仍throw需按实际记录继续拒收。

2. **任务 G4NativeContinuousUITests.swift:180–191**：评分关闭的正常每日没有 undo（FreePlayView:2566–2582），改为原生 `dailyClearance.playback` 的同一 Button 等待，仍60秒、exists/hittable/enabled/完整窗口几何检查。该 ID 在冻结 FreePlayView:2590 唯一构建；`:2596` 明确 `vm.isPlaying` 时 disabled，且要求 vm.canPlayback。只等就绪，不点击回放、不改输入、不切评分模式。

   等待后新增一条 `snapshot("daily-strike-completed")`，完整导出现有 state/timer/SwiftData/defaults，不创建缩略receipt；断言 `state.vm.playing == false`、`dailyTimer.current.awaitingShot == false`、`current.draft.shotCount == 出杆前持久草稿shotCount + 1`。出杆前值读原 timed 返回的 **shot receipt**，不读坐标对象。保留原一次 strike 和 `playbackStartsDuringWindow > 0`，保留所有相机、方向/力度/旋转、返回、Blue/green实际设置和重入、finish业务断言。

Controller `handleShotSettled:427/444` 在真实awaitingShot守卫后清除等待并增加shotCount，随后保存完整草稿；新增断言匹配该转移。评分不启用，原6球fixture不改变；不把“按钮亮”单独当作完播。不根据超时倒填成绩或完播状态。

## reader 合同

独立 `g4-native-analysis-r7-preparation/` 仅接受本次两侧精确source/manifest/UI SHA。

- Daily ledger增加必需 `daily-strike-completed`：19→20receipt，33→34before/state；五selector合计61receipt/88state，四flow为58receipt/84state。顺序、kind、sequence、runID/PID、原始SHA仍严格验证；缺少/重复/交换阶段仍拒收。
- 完播检查要求真实VM不在播放、timer不在等结算、相对于本launch出杆前计数精确+1。保留原 cumulative timer 事件逐步算术回放，新增snapshot不能绕过真实prepare/settle链。
- `business_common.py / daily_timer.py / native_formation_semantics.py / native_payload_semantics.py / outer_business.py` **与r6逐字相同**；history dirty999、账号/关联/UUID角色、日期绑定、完整payload/drawing语义不变。完整原始叶字段继续输出；没有宽泛忽略UUID/日期/浮点/dirty的规则。
- 新snapshot在原timed窗口外，会增加诊断读取/编码工作并可能影响后续缓存和PID终身内存高水位；两侧同协议，不能与r6不完整日程直接拼接作同轮收益，也不能称零开销。

## 已实际执行的本地检查

- 两侧2文件Swift parse均exit0。两侧**完整原UI测试文件**用本机真实iPhoneSimulator27.1 SDK、Swift5模式、XCTest Swift module typecheck均exit0（无stub）。这不替代远端26.2 App构建/链接/原生执行；Root全App typecheck尚未运行。
- frozen reader完整 **160 tests通过**；包含仍playing/awaiting、无VM/draft、错误杆数/Bool、缺失/重复完播phase、重算SHA后伪完播、旧r6身份拒收，以及真实r6边界形态“strike还在playing，后续snapshot才settle”的完整index回放。
- 5个完整before/after CLI合成场景exit0；4个CLI负例exit2：缺必需source、缺完播phase、仍playing但重算SHA、committed history999。它们是工具验证，**不是r7原生或业务运行结果**。
- q.verify新两侧及旧r6两侧通过；旧r6 reader214项、r6实际review1848项SHA全部保持；新树inode独立，reverse替换回r6两个原文件逐字相同。证据见 `FINAL-SOURCE-PROOF.json`。
- 本地第一轮预飞误把坐标变量strike当receipt，parse未检出；已另名保留 `g4-native-*-r7-preflight1-rejected-source` 与补丁/错误日志，没有提交或运行。最终改为shot后实际完整typecheck通过。reader初次包装漏Date oracle导致1自测error，现复制r6同SHA oracle，保留失败日志后160全通过。未用这些失败版本冒充最终状态。

## 最终冻结身份（唯一可提交版本）

| 侧 | Snapshot | manifest SHA |
|---|---|---|
| before | `cd73acd9b46e2d9810fd2e806f0223a0458161a11d38193fa85bf6680162a095` | `5fdf2f9428c4e7792feaf324f433a218440a548ded03124e91e246a663401027` |
| after | `ceba295a7a54fce99d3400d050a9f857e8f5d996e2f5b1bd24591dcc7ac4c613` | `3ee39e5c9daba38bdd1fb0b10d64fbafb012c9986275e31ff57a78a481b113d3` |

`g4-native-r7-FREEZE.json` SHA `0c8163d9b226e3e2bec17980d31b3115517fdbae46e4040ca2313edea952c3ad`。UI SHA `c38ae9eb627410ec5880eeb048b05df73916ac27ec34a341f7afe6feba1fac16`；task Root SHA `865ec7f3d34e974aff601204fe8a9d581b9a06a61cd52f3d9f74df907095c6f3`。Measurement/Seeds/计时helper/工程/资源/其余业务源原字节不变。

产物位于 `output/performance-wave1-20261209/`：`g4-native-r7-preparation/`（四source补丁、reader差分、类型检查、reverse/身份证明）、`g4-native-{before,after}-r7-source/`、`g4-native-analysis-r7-preparation/`。最终各包清单SHA见同目录MANIFEST。主控独立审后才可提交。

拒收条件仍包括启动异常、missing/error receipt、字段/身份不符、出杆未发生/未结算、剩余旧生产或旧测试失败。当前不处理未实际触发的Foundation Double位桥接差异；本轮formation成功不证明所有数值无该风险。
