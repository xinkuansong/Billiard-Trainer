# G4 Native 全业务解析接线 — r4 preparation

状态：**工具准备与本地自测完成，待主控审阅冻结；未执行或接受原生 r4 结果。** 仅新增 `output/performance-wave1-20261209/g4-native-analysis-r4-preparation/` 和本文。r1/r3 原模块、任务源码、主树生产/测试均未修改；无远程、设备、模拟器或真实数据操作。

## 交付入口

- 新全入口：`g4-native-analysis-r4-preparation/native_business.py`；必须指定精确 `--source-bundle`，成对时另指定 `--after-source-bundle`。
- 原结构/计时入口副本仍为 `native_receipts.py`，返回明确的窄结论；它的成功不能算全业务通过。副本只改 r4 身份、schedule 原始载荷交由全入口解析、formation 独立形状解析和准确范围说明，补丁已保存。
- r1 `business_common.py`、`native_payload_semantics.py`、`native_formation_semantics.py`、资源及 21 测试，r3 `daily_timer.py`、100 测试和 Date oracle 均按原 SHA 复制；旧文件未变证明见 `local-validation/ORIGINALS-UNCHANGED.json`。
- `BINDING.json` 绑定 root 交付的 r4 freeze：before `fe099670…f9a95`、after `8afcc28f…72325`；UI `b2357948…b90fa`。measurement/seeds/timer 为 r3 原身份。两个 r4 源包各 **4,920 文件**已逐文件核 SHA，r1 的 22 资源/实现引用也通过。

## 接通范围

| 消费流程 | receipt / before+state | 业务约束 |
|---|---:|---|
| Bootstrap | 3 / 4 | 空九表、隔离身份、真实初始化偏好、无网络和写中态 |
| Daily | 19 / 33 | 原精确 Date 重放、完整草稿/结果叶字段、恢复时 used-day、明确 set3D 边界、全部导出 VM 状态 |
| Template + Journal | 10 / 14 | templateCard 固定 UUID / 4 动作 / 3 session / 12 entry / 1 schedule+payload；心得 4 原记录、2 可见日期、精确全文插入、1 条 update 队列 |
| Official + TemplateOnly + Source | 15 / 20 | 官方→动作库完整载荷/顺序、独立动态模板 UUID、原 activePlan 无进度变化；来源已提交 8 分钟、10/8 set、真实 c001 内容 hash |
| Formation | 13 / 16 | 独立 L 形、15 球身份+母球、Float32 往返、两次完整保存/重入、generation 1/2/3；copy drawing 缺省，save 精确空对象 |
| 合计 | **60 / 87** | 8 次 launch；27 个 timed before 均参与校验与比较 |

全部九表字段、嵌套与全局子记录、inverse、owner、数量、身份唯一性、实际日期、原始 payload/raw archive 被保留。相同字节以各自 base64/SHA/byteCount 核验；跨侧只对经过完整解析的树按具体角色进行比较，同次运行的只读字节仍须完全相同；tablePreferences 仅两个实际 openEditor→apply 阶段允许同一完整树重编码，形成新字节基线，不延伸到球形存档或 payload。所有未声明字段、历史非空 payload、formation progress、未知 scoring 都拒绝。

模板三次历史训练是三个同质子图：按完整子图枚举 **3! 双射**，输出所有合法 before→after 映射并标歧义；没有按 UUID 大小推导业务顺序。固定 templateCard UUID 保留，templateOnly 动态 UUID 必须贯通计划、payload 和 row。每条历史 entry 的原 orderIndex=0 保留。

Date 仅有明确字段语义：实体构造时绑定一次并冻结；activePlan.updatedAt 必须等于 startDate；schedule.updatedAt 只在新增 item 的 attach 阶段换绑定；journal queue.createdAt 只随这次保存建立；formation 按 generation 的实际 Date 保留且允许原逻辑的回退/相等。无所有 `created/updated` 字段通用豁免，原始数值和角色表仍在报告内。

心得不是“包含新增短句就通过”：要求原整段文字不删改、实际输入仅插入一次且位置可唯一反推；跨侧比较该位置与完整全文。保存产生一条 `TrainingSession/update`，实体必须指向今日被改记录；旧日期/其他心得/动作/成绩均冻结。UI 未导出 caret，故不声称实测光标事件。

历史来源从实际 frozen Codable DTO/资源生成独立 c001 编码参考（本机 Swift/Foundation，不运行 App），再核 producer 的 Bundle hash。`sourceContextHasChangesBefore/After` 必须在观察前后相同，并参与跨侧精确比较。未保存主 context 字段并未被导出；若已提交历史变成 999，解析器明确拒绝，绝不做 999 白名单。

## 采样边界与不能宣称的覆盖

Home `.task` 的 fixture 安装没有 await；Darwin 测量回调通过 `Task @MainActor` 入队。templateCard 内确实先保存 schedule/payload，随后写三次历史再保存。解析器只在启动 ping，以及 template 的 plan-list-entry before 接受完全空或完整预期图；arrangement 加入按钮依赖 Home 图，其 before 已须完整，不能接受任何中间不完整图；完整图出现后不能回退为空。后续真实 consumer 必须有完整图。若实际采到中间图，失败并保留边界，不用两边都缺数据来通过。

只覆盖 `dailyState()` 实际导出的 UserDefaults 键和 `TablePreferencesStore` archive。weeklyGoal 底层键、cloth 存储值、主 context 未保存字段、截图、球 rotation/orientation、UI 光标、关系数组导出前的原始顺序均不在 producer 中。例：心得 export 的 search 固定为空，UI 搜索结果仍必须由原生断言证明；历史 entry 同序号时 producer 已按 UUID 排序，不能反推原关系数组顺序。

所有导出的 generation/writeEpoch、dirty Bool、VM 字段/输入/坐标 bit/相机模式/求解 duration 均保留精确跨侧比较，不把异步时点或物理值差异统称噪声后抹掉。工具源包完整性只证本地冻结身份，不能替代队列 engine、构建、实际 xcresult/selector 和安装执行身份。

## 验证结果与后续

- **151 本地测试通过**：121 原测试 + 30 新外层测试。新反例覆盖不完整 Home、跨实体 UUID alias、源记录 999、错误 Bundle hash、错误队列/owner/entity、心得全文/插入点、Date 只读变更、payload 嵌套剂量、未知偏好、dirty/generation/VM 叶字段。见 `local-validation/SELFTEST.log`。
- **五个真实新 CLI 入口合成成对流程通过**，分别 3/19/10/15/13 receipt；缺少冻结 source 返回 exit 2；单改已提交历史为 999、重新计算附件 SHA 仍 exit 2。正/负输入分目录保留，见 `local-validation/cli-synthetic/RESULTS.json`。均为合成工具自测，不能计入 App 测试数或 G4 数据。
- 原始准备失败日志保留：缺失复制 Date oracle、旧 CLI 契约接线尝试、预计边界数 93 与实际 87 的自测断言错误均已修正；没有放宽业务断言或改旧原件。
- 源码锚点/逐项 SHA 见 `SOURCE-REVIEW.json`，完整阶段见 `PHASE-CONTRACT.json`；本地 Codable oracle 与源码片段反向证明单列。
- 待 root 审读冻结工具，待实际 r4 完整 receipt/索引/xcresult。r3 bootstrap seq890 仍按 r3 合同，不能由本工具自动改认 r4。原生完整流程、画面/P36、3 轮性能、内存/分配和 G5 各自仍需真实证据。

已知实际等待边界：journal 的 timed stop 没有另等后台保存完成；若其 receipt 尚未提交新文字/队列，全解析会拒绝并保留采样阶段，不能自动归因为生产回归。完整原生数据到来后再决定采集协议，当前不放宽已提交结果合同。

封存时状态补充：root 已通知 r3 bootstrap 因旧 task helper 的 optional duration 编译错误而 0 执行；本 r4 工具未因此取得任何原生结果。root 将另冻 r5 helper/身份，本目录不得原位改绑。
