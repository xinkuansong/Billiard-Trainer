# D4 / D5 独立只读复核

2026-12-09 · `/root/audit_x02_challenge` · **未发现需要阻断集成的源码矛盾；不代表运行通过。** 未修改候选源码、构建或运行测试/设备。

亲读 D4 报告/测试清单、D5 报告及 d05 的全部 8 文件 diff，回读相关执行函数与新增反例；8 个文件的当前 SHA 均与 D4/D5-TESTS.json 一致。冻结基线为 `c9a35029451b7648a63532272dfed29173fceeea`。

| 检查 | 独立结论与源码依据 |
|---|---|
| D4 权限顺序 | `TodayTrainingScheduleService.addOfficialLessons/addTemplate/addLibraryDrill` 仍先授权，再 `requiredToday`、去重与写入；`.live` 仅替换内容读取闭包，`decision` 仍实时执行。`ProContentAccess.drillRequirement.didSet` 撤销 Bundle 标记，保留显式自定义规则；未把失败/缺失当免费。 |
| D4 内容身份/范围 | `BundleContentReadContext.drill` 仅缓存本次同步操作成功解码；每次 service 操作建立新 context，剂量/顺序仍逐引用解析。Bundle URL/build/content/decoder/kind/id/resource URL 构成身份，不跨事务保留内容。未变更 frozen payload 的生成公式与持久化字段。 |
| D4 历史来源 | `TrainingSourceExistenceResolver.exists` 持有一个来源事实；owner/session/kind/parent/source/lesson 与资源身份都参与匹配。坏读不缓存。成功解码但不存在 lesson 可缓存 false，成立于当前 immutable Bundle 前提，并非把坏读永久记为不存在。模板每次仍走当前 owner+ID 查询；body/点击都调用同一 resolver，冻结文案和导航守卫未改。 |
| D5 dirty/保存 | `CustomFormationRepository.validate:182–221` 的模板校验、重复/游标、metadata、pending 错误顺序保持；只把原已有 ID Set 留给成员判断。`save/transaction:223–237` 仍 validate→atomic write→通知，无变化 transaction 仍保存/通知；未改变 dirty、ack、pending、receipt、墓碑、cursor、owner 或统计分母。 |
| 计数有效性 | D4 probe 在真实 `Data(contentsOf:)` / JSON decode 前；D5 在真实 validate、ID 输入、旧线性比较/Set query、读写/备份/通知边界。DEBUG 对照仍走当前业务入口，非仅外层 mock；无共享起点/reset。次数属于尝试边界，不是成功 IO、系统调用或毫秒。 |
| 反例质量 | D4 新测授权拒绝无 dirty/空排课、权限重新检查、失败后修复重试、owner/来源/版本替换、模板删除、全字段/嵌套 payload 负控制。D5 新测 14 类无效档、原文件字节保留、v1 备份、pending/dirty、无变化事务仍保存；原/候选使用同一份无效数据，错误与 IO 对照有实质判别力。 |

**必须保留的待验边界**：本次未实测。D4 的 raw decoder 新增 Bundle 身份构造/定位工作、D5 Set 寿命延长和 DEBUG probe 开销需要独立 Release 采样；decode/比较次数不能换算提速。D4 新测试直接验证 resolver，不能替代实际历史页导航/模板删除 UI 回归；D5 通知与宿主隔离仍按 B00 合同。原/候选对照使用同一候选代码中的 DEBUG bypass，不是旧二进制性能证据。集中构建、逐 selector xcresult、原始计数附件与局部 UI 结果由主控验收；任何结果/权限/保存差异拒收，不以本报告豁免。
