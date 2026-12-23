# I01 · 第二代 · 独立静态盘点（待主控接收）

实际命令 `python3 -IB scripts/handbook/surfaces.py --inventory I01` 退出 0，原始结构化输出见 inventory.json，stderr.log 为空。输入 563 个文件摘要。551 个 Swift 文件、428 个声明，原 v47 有 101 项，扩展到 104 项，24 片每片最多 10 项。96 已映射、8 待核。70 路由全部静态映射，14 导航线索、183 展示调用、839 标识线索、9 Profile 分支。未登记声明 324 个，按 44 片列明，尚未人工判成页面或子组件。原登记源文件缺失 0，未匹配 launch 0。55 个签名对照含 22 同、30 改、2 增、1 移除，见原始结果；变化尚未据此确认功能。

## 原件专项交叉核对

- `docs/design/v47/route-coverage.csv#L81` 仍标球房 debug-only；`CuePhys/Features/Profile/Views/SettingsView.swift#L240-L255` 当前装备区直接打开球房、球桌、台呢、球贴纸、球杆。球房登记冲突，球杆为新增登记候选，候选真机复核归 R01/R03。
- `docs/design/v47/route-coverage.csv#L60` 旧击球模拟虽 production 前缀，完整注释说明退役。`CuePhys/App/MainTabView.swift#L318-L328` 旧 shotSimulation 和 positionPlayComposer 指向编排台，freePlay 显示退役提示。每日清台独立路由还须查 `MainTabView.swift#L195-L196`。
- `CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L65-L78` snakePractice 需会员；单课 `CuePhys/Resources/Drills/positioning/drill_c042.json#L15` false，而 `CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L76-L79` 依据课程字段和会员状态锁定。两种入口权益不能互相外推。
- `CuePhys/Features/Profile/Views/SubscriptionView.swift#L179` 和 `CuePhys/Features/Profile/Views/SubscriptionStatusView.swift#L55` 同一 ProOffer，status 分别 false/true，均传 subscriptionManager.isPremium；显示共享与交易真实验收分别立证。

## 尚待覆盖

8 个待核项见 views.tsv，324 未登记声明见 unindexed.tsv。原表、代码声明、调用条件及旧截图属于不同线索，尚未逐页确认身份、设备、语言、暗色、方向、间接/动态入口和运行可达性。44 片未登记待人工判别。无 App、模拟器或签名包验收。主控按 I01 分片接续，冲突注明范围；静态采集通过不构成最终盘点完结。

## B02 合同检查

独立调用 surfaces.entries 时本域返回 104 张卡，已有非空 claims 的卡 0 张。采集器作者须补齐或确认新代实现，主控收件前须复验状态及跨域关联。INPUT.tsv 的全量摘要重读无漂移（见 selftest.log）。
