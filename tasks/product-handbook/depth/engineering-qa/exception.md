# 多球自由练习的例外

补充意见成立。建议把 engineering.access.quota 的「每轮」限定为「常规练习每轮」。多球走位的常规练习每天免费 1 局，常规一轮 5 局。自由练习需 Pro，第 5 局后不会因局数自动结束。**恢复盘面不等于获得继续击球的权限。**

- 项目定义见 CuePhys/Core/Training/TrainingProject.swift#L6-L10。CuePhys/Features/AngleTraining/AngleUsageLimiter.swift#L39-L45 与 CuePhys/Features/MultiBallPractice/MultiBallPracticeController.swift#L239-L240 表明多球默认共用同一计数器。CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L798 接入实际会员状态，#L1888-L1889 与 #L2825 分别连接下一局和击球。以下行号均指 MultiBallPracticeController.swift。
- 新会话在 #L131-L145 刷新当天额度，非会员选自由练习或剩余为零时提示升级。#L548-L551、#L562-L596 实际装载时再次检查，非会员自由练习提示升级，常规额度用完提示每日限制。新局预留后写入含收据的检查点，保存失败释放预留，成功后对账。计次发生在激活新局，不等到击球或清台。
- 当前局在 #L144-L145、#L273、#L293-L306、#L598-L615、#L673 分别检查授权与操作条件。常规局不会仅因当天额度已用完而禁止继续击球或重摆。自由练习若失去 Pro，击球、摆母球、重摆和撤回仍受限。#L537-L539、#L782-L816 恢复已有检查点并核对收据，不另抽新局。切换所有者另按 #L833-L840 清空当前局。
- 下一局在 #L617-L623 先排除播放中。已结束的会话仍显示结束。仅常规练习在请求下一局时判断局号是否至少 5，命中即结轮；其余重新走 loadRack 检查当前权益与额度。自由模式不因局号结轮，也不保证无条件继续。

与 accepted.json 对照，engineering.access.clearance、engineering.pro.catalogue、engineering.pro.purchase、engineering.pro.restore 四个原始条目指纹仍一致。每日清台按首次开球计次，ProOffer 的工具目录按路由过滤，购买与恢复处理账号、商品及交易。多球模式在控制器内单独判断，未改变上述四项断言或适用条件。仅核静态源码，未做设备或交易实测。
