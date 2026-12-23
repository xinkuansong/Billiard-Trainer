# 训练成功率与十项技术核实 · 2026-12-22

[产品决定](../../docs/handbook-decisions/training-success-rate.md)　·　[核验入口](../product-handbook/tech12/rates/RESULT.md)　·　[原测试计划](TP-P8-CuePhys-1.0.md)。这里按证据来源拆分，签名候选包的验收栏仍留给该包实测。

## 训练成绩

显示百分比统一从成功数和目标数计算。组、动作、整课和分类都按各自范围加总后取一次整。半点进一。分享卡的总计、动作、明细都走同一格式化方法。原始比率仍用于配色、进度和排序。旧版 [1412](CuePhys-1.0-plus-20261221.md#L23) 的差异保留作修复前对照。

直接抽取冻结版 TrainingSuccessRate 在 Swift 中运行。目标从 1 到 1000，成功数从 0 到各自目标，独立用 (200 × 成功数 + 目标数) 整除 (2 × 目标数) 核对。共 501,500 组，其中 1,300 组在半点，差异为零。脚本与摘要见[边界核查](../product-handbook/tech12/rates/rounding.py)和[输出](../product-handbook/tech12/rates/rounding.log)。无目标时方法返回空，分享显示横线。

## 可复用的既有证据

**T03 组间休息**　1411 原日志第 4714–4787 行，点「不允许」后无通知弹窗，面板 0:55。最小化、切至后台、回前台再展开为 0:49。两帧都有最小化、加 30 秒和完成。该方法通过，未验证通知送达、实际锁屏或声音。[两对原件索引](../../output/product-handbook/tech12/plus/index.html)和[复核记录](../product-handbook/tech12/rates/reuse.txt)可查。保留该批其他失败。

**T02 和初级蛇彩**　1412 的 73 对截图与树覆盖六课十形的正文、图集与收藏路径。标题、非空正文、图注及 61 个配图按钮顺序对应。图集关闭后按钮坐标一致。51 杆的旋转分量和速度与母序列一致。蛇彩两形有 15 个按钮，含两个开局和 13 杆。逐形全屏看过开局和第一杆，共 20 页，其余 41 页没有逐页实翻证据。[逐项表](../product-handbook/tech12/rates/sequence/order.tsv)与[核查说明](../product-handbook/tech12/rates/sequence/REPORT.md)。坐标相同不证明训练收起后滚动恢复。

**T01 和 R10**　1397 游客空训练和空月，与另一批三语不可读记录可区分。独立离线资源试验七种条件合计 2,408 行，当前 172 份译包与旧摘要一致。另有 iOS 17 的授权临时失败、后台停止重试、退避测试。见[离线与异常状态](../product-handbook/tech12/rates/offline/REPORT.md)。未测当前正式包飞行模式空安装、真实弱网或三档数据。

**同步覆盖**　旧隔离试验中损坏项阻止整批上传拉取，另读仍有两个待办。夹具修复后重新同意并重复确认，共上传两条、拉取两次，待办清零。旧字段缺失和空值可恢复两条，重放跳过两条。详见[原件对照](../product-handbook/tech12/rates/offline/evidence.tsv)。未证明线上索引、异机读回或服务端收据。

**T04 球桌**　[14 份日志中的 56 条通过记录](../product-handbook/tech12/rates/interaction/methods.tsv)按原批次保留。每日清台有正常持触与早松。拖瞄有末笔和取消、慢求解与模式变化。单独的机位用例中，击球前为 A，滚动时为 B，回放前为 C，回放从 A 起，结束回 C，重打回 A。多页有独立保存重试和下题隔离证据。[输入变化](../product-handbook/tech12/rates/interaction/snapshots.tsv)限制复用范围。未覆盖全部当前页面的连续操作或真机帧时间。

**T08 会员**　[13 组项目路由](../product-handbook/tech12/rates/interaction/routes.tsv)对应 13 个独立额度命名空间，同一个项目的两列路由共用一个实例。扎杆、跳球的两列各自同名。不能据此声称每项都有两个独立入口。两球与三球另有既有单测。实际换号、跨页耗尽、整轮与恢复待核，见[交互对照](../product-handbook/tech12/rates/interaction/REPORT.md)。

**R01 工程与导航**　写盘登记与当前 221 项同序。按原扫描器比对登记 53 项和当前 55 项，30 变、4 入、2 出。并集 57 份输入与本轮冻结清单相符。新查登录年龄选择和统计弹层迁移。离开扫描范围的页面仍可有入口。另找回旧版三语删除最后一条心得和大字休息选择，见[导航报告](../product-handbook/tech12/rates/navigation/REPORT.md)。未批准签名或更新覆盖基线。

**T15 审核路径**　[中英文六步内部候选](../product-handbook/tech12/rates/navigation/REVIEW.md)补「练习 → 准度 → 角度练习」、退出游客模式、年龄选择、有存档时从训练设置检查持续练习、原号自动识别与手动恢复分别记录。未提审，待独立人员从空安装按备注复现。账号删除另需获准的可销毁测试身份。

## 本次新增用例

七个选择器和此前七批的 91 个已过方法无重合。1416 排队时撤回，未开始。修正精讲测试中会提前确认组次的键盘操作，并校准三处预览数据后提交 1417。受管 iPhone 16 模拟器，iOS 26.2。保留[输入清单](../../output/product-handbook/tech12/rates/manifest-rates.json)、[选择器](../../output/product-handbook/tech12/rates/selectors-rates)与[核验脚本](../product-handbook/tech12/rates/proof.py)。

**1415 登录专项**　[独立批次](../product-handbook/tech12/rates/age/REPORT.md)在 iPhone 17 Pro 模拟器 iOS 26.2 的 3 个单元和 8 个界面测试通过。与 1417 比对 5,282 项，仅 4 项输入有差异，7 份登录相关源码同摘要。已确认年龄后从游客进入模拟授权，无须重复选择年龄。跳过引导后另测选择已满、开启同步但不合并。受限场景查看更正方式，关闭再打开仍受限。未用真实账号、未发邮件。

**1417 成功率单测**　[统计和分享卡](../../CuePhysTests/ShareCardImageRendererTests.swift#L527)逐项核对 14 组有效输入，含 1/200、1/201、23/40、29/100 和大计数。无目标时统计值为空、分享显示横线。负数和超范围结果返回空。未导出分享图片做像素检查。

**1417 初级蛇彩**　[完整保存](../../CuePhysTests/ActiveTrainingViewModelTests.swift#L1868)用放行的隔离策略，逐组填入 16 笔成绩，前 8 组各 15 球、后 8 组各 5 球。调用保存两次，成功写入回调一次，新上下文只读到一条训练和一条同步待办。组序、成绩、目标数、两形标识和日程关联相符。内存库验证，不代表实桌打完 160 球或生产同步。

**1417 日程与计时**　[三项重排](../../CuePhysTests/V54ScheduleDomainTests.swift#L1370)先排蛇彩、半台、定杆，另读后删除中间项，重新打开保留相同日程、蛇彩和定杆原快照。另一个[时长测试](../../CuePhysTests/ActiveTrainingViewModelTests.swift#L1844)使用注入时钟，计 59.75 秒、暂停 185 秒、再计 60.5 秒。暂停时显示 59 秒，结束显示 120 秒。新上下文仅一条 2 分钟记录。未等待真实后台时长。

**1417 跨年**　[日历边界](../../CuePhysTests/HistoryViewModelTests.swift#L394)固定上海时区。选择 2026 年末最后一秒只见该日记录，切到下月后按倒序见 2027 元旦零点后一秒及零点。上一年同月同日未混入，月历仅选中一格。未验证系统跨年运行。

**1417 同一场训练的三页**　[界面断言](../../CuePhysUITests/CueLanguageUITests.swift#L5078-L5166)在模拟 Pro 第 1 课暂停，定杆第一组录入 4/15，不触发组间休息，直接结束。总结与历史整体、统计基础分类均显示 3%，范围含半台 0/50 和定杆 4/105，合计 4/155。定杆单项三处都为 4%。历史当天仅一条。没有重跑 1412 的保存失败和改分流程。

**1417 暂停中读精讲**　[界面断言](../../CuePhysUITests/V54ScheduleUITests.swift#L1605-L1680)输入 2/15、收起键盘但不确认，打开定杆停点精讲，核到技术原理段落。返回前后仍为第 1/7 杆、0/7 组、2/105 球，单元格 2 与 15，计时按钮为「继续计时」。未验证非首组、整页滚动距离或后台杀进程。

[七项执行结果](../../output/product-handbook/tech12/rates/cases.json)　·　[原图](../../output/product-handbook/tech12/rates/index.html)　·　[原始日志](../../output/product-handbook/tech12/rates/remote-rates/evidence/tests.log)。各项均在限定条件内通过，只覆盖此次选择器。未触及真实服务、商店、真机与最终候选签收。
