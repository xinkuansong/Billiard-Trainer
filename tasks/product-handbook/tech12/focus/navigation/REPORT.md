# R01 · 13 个导航宿主的历史实测与缺口

核对工作版 d35c9f362537b3aa0f1c 的 inventory.releasecheck.r01 和 [13 宿主](../../qa/hosts.tsv)。只读本地归档，范围截止 1412，排除 1413。表中数字对应[逐批清单](results.tsv)的 tests.log 行号。清单首列 manifest-代号.json 同目录下查 remote-代号/evidence/tests.log 与 review-代号/frames.json，后者按 fn 对应 all/ 下原件，旧格式按 file 查同目录。1395、1396、1397、1411、1412 依次对应 v03、after、guest、plus、edge。其余代号见清单的 wave 或 w572 路径。

[只读核对程序](check.py)按全文件 SHA-256 对比 14 份冻结清单，复核已索引的 895 份 PNG、867 份 TXT，含跨批重复，不作逐图视觉验收。1395 至 1397 各有 7、8、9 个宿主同当前，1411、1412 均 13/13。1412 已列 CuePhys 目录内 Swift 文件另查到 AngleSceneView、AngleTrainingScene、BakedTrainingRoom、CameraRig、StoreKitService 五处异动。宿主相同不保证依赖或整包相同。下表“旧版”表示该次宿主与当前整文件不一致，静态范围见[候审](../../../resolution/routecheck/candidate.tsv)。

|宿主|已有原件支持的状态|仍缺或限制|
|---|---|---|
|RootView|旧版 wave13/b 1706，模拟登录选仅本机后终身商品保持选中、同价且本地零交易。shipped-b/CuePhysUITests/OnboardingProUITests.swift 877–914 与 manifest-b 同哈希。f 323 另有登录同意与返回图。旧版 1395 1917 走恢复按钮再关回我的。|1395 没断言价格或交易。当前购买承接与真实认证另核。|
|ProfileView|1411 218、407，从我的分别进购买、已购，两次返回 profile.subscription，目录消失。1397 341 游客五页及重启。|iPad 全屏及分屏返回。|
|SubscriptionView|1411 218，offer-plans、drills、tools 均开、滚动、关闭，购买按钮仍在，最后 offer-profile。|已补三面板返回。商品为空，不能证明实购。|
|SubscriptionStatusView|1411 407 同三面板返回，未见购买按钮。旧版 wave14/zdbx 396、750 年月付三语打开终身升级并关闭回状态；zdit 5937 本地终身无升级。|升级路径与终身排除仅旧版 StoreKit，当前服务有变化。|
|StatisticsView|旧版 zdiv 973–1563、zdiw 352–976 三语分组选旧再回最新。output/stats-insights-20261221/mini5/evidence/tests.log 495 简中分组专项。1412 9008 改分后统计。|1412 7926 等 premiumLock.unlock 即失败，未点击，录像见 plus/edge/focus.html。补开订阅取消回锁、分组取消。|
|TrainingHelpView|1395 2576 英文五目的页逐一返回，含计划、数据设置及游客同步提示，另进关于返回。wave14/zdal 1362、1756、2129 补简繁及登录夹具。|未直接比较进退前后 owner ID。|
|TrainingNotesView|1395 2881 三语无匹配、命中一日仍列两条，核顺序。|未点入单条后删除最后记录并关闭，搜索空态不能代替。|
|TrainingDetailView|1412 9008 历史详情进 trainingDetail.editData，非法值被拒、纠正并返回。1411 9258 旧败保留。|缺从笔记页进入手工记录、同归属同日期修改再回笔记。|
|GeometricAngleQuizView|1395 223 英文双链接进练习，旧版 wave14/zddg 900 大字进瞄准原理。1412 angle-small-deviation、angle-small-practice 小偏差仅练习并到设置。|1412 9203 返回找不到练习链接，保留失败。|
|DrillRecordView|1396 380 计时、暂停与跳过。1411 4787 休息最小化、后台回来重新展开。|独立大字时长选择器、训练中打开精讲后返回未证。|
|DrillTutorialView|1395 361 动作库详情到精讲。1412 5710–6759 六课十球形图集从第 1 页至第 2 页，关闭回文章，多球形保持选择。|edge/CueLanguageUITests.swift.diff 354–408 从动作库进入，缺训练入口、逐图内容身份和返回训练。|
|PersonalInfoView|旧版 wave12/b 1811 三语超长昵称提示关闭保留草稿。1397 341 游客空白、单选中八、再选不到一年、返回摘要。另见 guest/profile.html。|1396 漏验摘要。未证生日面板期间提示隐藏、关闭后恢复再清除。|
|TrainingHomeView|旧版 zdiv 1640 英文界面保留中文个人模板与详情来源。1396 115 目标和当周。1411 4713 激活走位Ⅱ返回同 plan_positioning2 卡显示进行中。|旧快照缺标识回退、同名官方与自定义实际条目区分。|

1395 等旧批已过方法无需因本表重复执行。此次未改登记、基线、应用或签收，导航仍待状态补齐和人工复核，未重跑门禁。
