# before-native-r2 图片基线清单

本页仅登记已回传的原始产物及缺口，**不属于视觉通过报告**。当前没有 after 配对。逐文件 SHA、像素尺寸、实际 selector、状态名与查阅状态见 [UI-BEFORE-R2-IMAGES.json](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/UI-BEFORE-R2-IMAGES.json)。

设备为 iPhone 17 Pro / iOS Simulator 26.2（23C54），UDID `C513A136-702B-42BC-888D-628F2EACD9E5`。已将原日志实际执行方法与 15 项队列逐项核对：12 passed、3 failed、0 skipped；不是 iPad / 真机结果。原件在 `output/performance-wave1-20261209/native-before-r2-evidence`，本次只读取文本、JSON、PNG 和已导出录屏，没有打开或改写 pristine xcresult。

| 流程/消费者 | 原 PNG 数 | 原录像数 | 图片已覆盖的状态名；仅元数据盘点 |
|---|---:|---:|---|
| ClothAppearance 两项离屏配色渲染 | 12 | 0 | 两个真实 selector 各 6 色；同名 `ClothPreview_*` 不可跨 selector 混配 |
| 训练心得 Light / Dark | 10 | 0 | 各 5：列表、详情、键盘、编辑、单日多次训练 |
| 历史来源消失 / 来源跳动作库播放 | 4 | 0 | existing/deleted、source/library-playback |
| 轨迹隐藏记忆与全局同值重选 | 2 | 0 | local-hidden-restored / global-full-unhides |
| 试打完整序列（失败中断） | 4 | 1 | sequence-ready、sequence-settings、free-settings、aim-options |
| 每日三视角瞄准特写 | 6 | 0 | 两个输入各 2D、第三人称、第一人称 held；状态名不替代动态后置断言 |
| 每日目标球接触点菜单 | 2 | 0 | 开关前/后 |
| 每日菜单保留（失败中断） | 4 | 1 | aimCloseup、tableGrid 各前/后；尚未生成轨迹选择完成图 |
| D1 计划列表/训练目标（失败中断） | 0 | 1 | 未到两个预设截图点，不能以失败录像作列表统计/目标页已验依据 |
| 其余三项材质逻辑回归 | 0 | 0 | 原生测试通过，未提供 PNG；不计入图片覆盖 |
| 合计 | **44** | **3** | 完整 before/after 视觉配对 **0** |

为本轮测试定位仅目视了 tryout `546E142E-5E26-4F17-A423-AC1B4BFE245F.png` 与 menu-retention 失败录屏末帧；确认可见子菜单及关闭 X，不据此判画质或完整流程通过。其他 43 张 PNG 的尺寸/SHA 已读取，尚未逐张目视。三份录像的文件存在/SHA 不代表已完整观看。

r3 同测前必须补足的 before 状态：tryout 的实际击球结果、重打、暂停、3D 暂停、完成及切模式恢复；菜单保留的轨迹选中/返回位置/关闭后状态；D1 的 `d1-plan-list-count-and-order`、`d1-training-goal-one-day-of-four`。原失败与缺图保留，r3 另立源和附件身份。r3 测试修订冻结 SHA 与原因见 [UI-TEST-FIXES.md](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/UI-TEST-FIXES.md)。

候选附件到齐后，以 **完整 selector + 状态名** 配对；核源/测试修订、设备、窗口、外观、输入与相机状态，再按实际适用的 57 UI 审查、设计系统及球桌 TP 条款逐张审查。原图只证明可见状态，时序/菜单操作/训练结果依实际测试和必要录像；页面固有能力差异、时钟/随机输入差异不能混成优化画质变化。仅本设备/已采状态可下结论，未采状态保持未验。
