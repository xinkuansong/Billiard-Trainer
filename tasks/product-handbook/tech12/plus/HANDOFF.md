# 1411 与 1412 · 供主控合并

2026-12-21，受管 Mac mini，iPhone 16 / iOS 26.2（23C54），简中，角度题小偏差另测英文。仅隔离 Debug 模拟器测试。前 1395、1396、1397 共 52 个不同的已通过方法未执行。没有修改应用或正式测试、基线、签名、共享进度或全书。

| 作业 | 结果与证据 | 检查 |
|---|---|---|
| [1411 逐项报告](1411.md) | [原结果](../../../../output/product-handbook/tech12/plus/cases.json) 11 通过、13 失败，0 跳过。[132 对原图和树](../../../../output/product-handbook/tech12/plus/index.html) | 2,716 份摘要、安装前及执行后 2,966 文件包指纹一致。 |
| 1412 | [原结果](../../../../output/product-handbook/tech12/plus/edge/cases.json) 22 通过、4 失败，0 跳过。[180 对原图和树](../../../../output/product-handbook/tech12/plus/edge/index.html) · [四处失败录像和数值原图](../../../../output/product-handbook/tech12/plus/edge/focus.html) | 2,288 份摘要、安装前及执行后 2,966 文件包指纹一致。12 个相同失败方法重验，1 个失败方法只补统计分支，另 13 个新增。未重跑此前 63 个不同的已通过方法。 |

[1412 实际日志](../../../../output/product-handbook/tech12/plus/edge/remote-edge/evidence/tests.log) · [原包](../../../../output/product-handbook/tech12/plus/edge/remote-edge/evidence/tests.xcresult) · [签收](../../../../output/product-handbook/tech12/plus/edge/remote-edge/cleanup-response.json) · [指纹](../../../../output/product-handbook/tech12/plus/edge/bundle-fingerprints.jsonl) · [附件清单](../../../../output/product-handbook/tech12/plus/edge/review-edge/frames.json) · [变更](../../../../output/product-handbook/tech12/plus/edge/CueLanguageUITests.swift.diff) · [冻结清单](../../../../output/product-handbook/tech12/plus/edge/manifest-edge.json)。

两次均为失败作业，不能合称一批通过。每批独立构建的包指纹不同。1412 与 1411 的 **5,281 项输入完全相同**，唯一变更是隔离 CueLanguageUITests.swift。共同的隔离副本里商品加载固定返回空列表。主树在首次提交至最终回查之间 [另有 16 项变化](../../../../output/product-handbook/tech12/plus/edge/source-after.txt)，包含相机、球房和场景，未把新源混入复验。[核对脚本](evidence.py) 加 --edge 的 [输出](audit.log) 记录方法去重、指纹、图文配对和切镜前后状态。已逐张查看两批全部缩览，重点核过 [关键图、树及录像清单](details.json)。

## 两处显示差异

- **T03**。同一次基本功第 1 课，2/1 无效成绩经过最小化和后台仍保留，修正为 2/15。注入首次保存失败，重试后历史仅一个记录，编辑 99/15 被拒，修正 4/15 后仍为一条。详情合计 4/155 显示 2%，动作定杆停点 4/105 显示 3%。同次进入统计，基础 4/155 为 3%，定杆停点 4/105 为 4%。数量一致，百分数显示不一致。见 [原图及控件树](../../../../output/product-handbook/tech12/plus/edge/focus.html) 中 score-edited 与 score-statistics-detail。TrainingDetailView.swift 第 300、440 行直接转整数，TrainingSummaryView.swift 第 174、267 行同类处理。StatisticsInsights.swift 第 26 行和 StatisticsDetails.swift 第 89 行用 rounded。建议主控统一显示规则后只对这两个分数补断言。该用例通过不能关闭显示差异。
- **R01 角度题**。输入 48°，注入实际值 47.6°。同屏结果卡显示实际 48°、误差 0°，作答行及平均误差保留 0.4°。GeometricAngleQuizView.swift 第 325、375、455–462 行明确分两种精度。需确认这种提示是否会把近似命中误读为精确，未发现作答数据被改写。

## 条目增量

- **T02、guide.V04、T08**。[核对脚本](trace.py) 对 [11 条连续路径](trace.log) 每条核 9 个阶段。定杆停点、中袋直线出杆、厚球分离角控制、初级蛇彩、四球同袋走位，普通和模拟 Pro 均完成搜索、收藏回流、精讲、加入今日、暂停最小化、恢复计时、结束、保存、唯一历史记录和同名详情。贴库球处理另有普通锁定及关闭空商品订阅页返回搜索，模拟 Pro 走完整条链。c042 普通一条在 3 秒内未捕获已加入提示，但已见准确排课标识与唯一历史记录。用例未逐杆打完，短时结束属于带未完成组的记录，不能证明全部剂量完成或仅发生一次数据库写事务。
- **R01 图集、T02**。另测上述六课共十形，逐形从开局图进图集，核总数、索引 1 到 2、关闭后原选中态。多形先选最后一种再倒序返回。测试与完整训练路径分开，未逐帧验完全部媒体。与 1411 的模拟 Pro 计划实际激活、1395 的双身份收藏和计划准入合用。教练实桌和整计划连续训练仍缺。
- **T04、T08**。翻袋、解球、防守各自实测瞄准尺末次操作、视图切换、后台再入、击球、同题重试再击球。日志 BOOK-STROKE 第 381、7357、5414 行，答题次数 1 且重试未再扣。按 [局部 TP 检查](1411.md) 的 TP10、13、15、16、19、25、26、30、33 补上述操作，按业务调整，防守探针不含方向向量。未核物理解与最后一次微调逐数吻合，未核全页持触、跨页隔离、回放撤销、设备帧节奏。
- **T11**。复用 [交易旧证据](transaction-evidence.json)，见 [边界](STATUS.md)。没有重做已有 StoreKitTest、账号、真实交易或服务验证。

## 四项失败均保留

[失败对照](../../../../output/product-handbook/tech12/plus/edge/focus.html) 内四段 mp4 的 SHA 均命中原始 xcresult 摘要。末段取帧用于定位。

| 停点 | 已证与最小下一步 |
|---|---|
| V57 练习次数 | 两次首次保存后均未显示 1，录像可见加载指示。第二次明确点按钮并按原用例同时查卡片和子节点。见 [冻结源码核对](fixture.txt)，专用宿主另建内存库和固定 owner，未注入对应读服务，也未把默认训练 Tab 切到动作库。列表读取须在动作库可见、身份一致。先修隔离宿主注入，再补 0→1→2→1→0，不能报正式动作库故障。 |
| 多球游客重开 | 1412 日志 6814 起开局后 2D 和 3D 均为第 1 局、已用 1、得分 0。切镜后截图显示菜单已关闭，下一局按钮未到达。后续应先重开菜单。旧 [12 月 3 日对照](../../../FREE-QUOTA-5-RESULTS-20261203.md) 有 20 项通过，含独立重启证据。[摘要与日志复查](quota.log) 表明 6 处相关输入已变化，不能替代本次缺口。 |
| 普通统计取消 | 录像确见「此功能为 Pro 专属」及「解锁 Pro」，未暴露统计数据。按 premiumLock.unlock 查找未命中，尚未点进订阅页并取消。下一步以实际按钮文案及控件树确认路由。 |
| 小偏差返回 | 只显示角度练习链接、无瞄准原理链接，点入训练设置成功。返回仍见本轮 1 题和 0.4° 偏差，但已没有结果链接。GeometricAngleQuizView.swift 101–103 和 GeometricAngleViewModel.swift 62–65 在出现时出题并重置结果。明确保留结果还是出新题，再确定返回断言。 |

## 收尾与边界

两批传输均遇连接超时，已按同一作业续传，原日志、返回文件、失败构建和设备全部保留。[租约](../../../../output/product-handbook/tech12/plus/leases-after.json) 均为 null，两个远端作业均有收据。双机预算均已释放。Mac mini 当前 [总名额 8/8，同型同系统 2/2](../../../../output/product-handbook/tech12/plus/edge/slot-after.log)，均为失败或保护状态。没有清除任何现场，没有绕过上限新增设备。尚未完成其他导航宿主的全状态、飞行模式空安装、游客三档、全部项目实扣及真实轮长、真实身份、商店、真机、异机同步、独立审核和正式候选核验。主控统一更新工作版，未授权自动签收或发布。
