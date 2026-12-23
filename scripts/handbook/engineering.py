"""I05/I06 source-bound architecture and user-path inventory."""
from pathlib import Path

S = "CuePhys/Data/Services/"
M = "CuePhys/Data/Models/"
P = "CuePhys/Features/Profile/Views/"
A = "CuePhys/Features/AngleTraining/"
D = "CuePhys/Features/PositionPlay/ViewModels/"


def claim(key, value, sources, conditions, exceptions=(), kind="实现"):
    return dict(key=key, value=value, sources=list(sources), conditions=conditions,
                kind=kind, exceptions=list(exceptions))


def card(domain, volume, title, aliases, body, claims, related=()):
    return dict(id="engineering." + domain, volume=volume, title=title,
                aliases=aliases, summary=claims[0]["value"], body=body,
                sources=sorted({s for c in claims for s in c["sources"]}),
                claims=claims, related=["engineering." + r for r in related],
                state="待核")


def data_entries():
    yield card("build.client", "V07", "客户端、扩展与微信依赖", ["XcodeGen", "CuePhysWeChat", "Live Activity", "构建依赖"],
        "从 project.yml 进入应用目标及扩展，再查本地 Swift Package 与 WidgetBundle。配置反映工作树的构建意图，实际签名及包内容另需候选包证据。",
        [
            claim("build.targets", "iOS 最低 17；主应用依赖 Live Activity 扩展和本地 CuePhysWeChat 包；扩展共享 Localization 并包含独立资源。",
                  ["project.yml#L13-L15", "project.yml#L246-L268", "project.yml#L339-L341"], "XcodeGen 声明"),
            claim("build.sdk", "微信包用本地二进制 XCFramework zip，包装目标复制 PrivacyInfo 并链接 Security、UIKit、CoreGraphics、WebKit、z、sqlite3 和 c++。",
                  ["Packages/CuePhysWeChat/Package.swift#L1-L17"], "包声明"),
            claim("build.widget", "WidgetBundle 入口提供 RestTimerLiveActivity。",
                  ["CuePhysLiveActivity/CuePhysLiveActivityBundle.swift#L8-L15"], "扩展声明"),
            claim("build.checks", "主目标构建前生成 API plist 并验证题库与袋口管道表，构建后核模型打包。",
                  ["project.yml#L45-L71"], "构建脚本配置", ["未执行构建。"])
        ])
    yield card("store.schema", "V07", "SwiftData 持久化实体与迁移", ["ModelContainerFactory", "QiuJiSchemaV7", "MigrationPlan"],
        "正式入口打开磁盘容器，迁移计划完成后再做剂量、未分配所有者及 V54 归一。V7 的读模型属于派生实体，维修时从容器工厂查初始化。",
        [
            claim("store.entities", "V7 在 V6 十一个实体上增加 TrainingReadRecord；V6 包含训练会话、动作明细与组、角度结果、活动计划、收藏、同步待办、自定义计划及动作、今日日程及项目。",
                  [M+"QiuJiSchemaV6.swift#L3-L11", M+"QiuJiSchemaV7.swift#L3-L9"], "当前模型集"),
            claim("store.migration", "V1 至 V7 的六个相邻阶段声明轻量迁移；打开正式容器后按判据进行剂量折算、游客归属归一及 V54 迁移。",
                  [M+"QiuJiSchemaV3.swift#L195-L220", M+"ModelContainerFactory.swift#L53-L73"], "持久化容器打开", ["实际升级旧库的成功率需运行迁移测试。"]),
            claim("store.customdose", "旧计划按迁移前的组数和历史球形数整除，至少一轮。新版本提前留存原值，中断后核对同库、同一批记录，再按原值恢复。无凭据的现库不倒推。",
                  [M+"QiuJiSchemaV3.swift#L212-L225", M+"QiuJiSchemaV3.swift#L253-L293", M+"QiuJiSchemaV3.swift#L329-L361"], "旧库剂量转换规则")
        ])
    yield card("sync.transport", "V08", "训练与角度记录同步接口", ["TrainingSessionDTO", "AngleTestDTO", "BackendSyncService", "同步门禁"],
        "客户端用 UUID 对应 clientId，训练及角度成绩两条链分别读写；下行使用服务端更新时间作为增量锚点。检查模型字段时从 DTO 到对应 Mongoose 模型逐对核对。",
        [
            claim("sync.session", "训练 DTO 含 clientId、日期、球种、分钟、备注、计划与日程引用、来源快照与版本、进度、课程、kind 和动作明细；上传 POST training-sessions，删除请求按 clientId 走 by-client。",
                  [S+"BackendSyncService.swift#L6-L26", S+"BackendSyncService.swift#L332-L344", S+"SyncQueueManager.swift#L265-L270", "backend/src/models/TrainingSession.js#L42-L74"], "训练会话接口"),
            claim("sync.angle", "角度 DTO 含实际/作答角、袋型、题型、毫米误差、会话关联和训练元数据；旧回包缺 quizType 时回退 table2D、缺误差按零；上传 POST angle-tests。",
                  [S+"BackendSyncService.swift#L181-L220", S+"BackendSyncService.swift#L400-L411", "backend/src/models/AngleTest.js#L3-L23"], "角度成绩接口"),
            claim("sync.page", "两种记录的 GET 分页带预期账号；有 cursor 时传 cursor，否则有日期才传 after，全量首页可不带两者。",
                  [S+"BackendSyncService.swift#L346-L369", S+"BackendSyncService.swift#L389-L392"], "下行分页"),
            claim("sync.gate", "字段对齐脚本登记训练会话、角度成绩两对模型；D0/D1 阻断，D2/D3 警告。",
                  ["scripts/verify_sync_schema_alignment.py#L76-L89", "scripts/verify_sync_schema_alignment.py#L312-L317"], "静态工具覆盖", ["自定义球形、资料、订阅、真实部署不在此两对门禁内。"])
        ], ["store.schema"])
    yield card("sync.coordinator", "V08", "同步编排、增量锚点和失败重试", ["SyncRestoreService", "SyncQueueManager", "AccountDataCoordinator", "同步恢复"],
        "登录及前台激活由 AccountDataCoordinator 编排，先处理上传队列再下行记录，最后同步自定义球形。自动同步失败只更新状态并安排重试。只有点「立即同步」的当轮失败才弹窗。更改账号或同步选择会使旧恢复失效。",
        [
            claim("sync.pipeline", "按上传待办、拉取、球形同步的顺序执行，持续核对会话、同步选择和开关。仅「立即同步」当轮失败弹窗，自动重试保持静默。失败重试间隔倍增至 300 秒，其他步骤成功且还有待办时一秒后续传。",
                  ["CuePhys/Features/Profile/Views/SettingsView.swift#L551-L567", S+"AccountDataCoordinator.swift#L93-L101", S+"AccountDataCoordinator.swift#L234-L272", S+"AccountDataCoordinator.swift#L283-L322"], "已授权的当前账号同步"),
            claim("sync.queue", "上传队列仅取当前账号 ownerKey，按创建时间排序；检查同意、身份和世代，成功加入已完成集合。失败保留待办。准备上传时事务占用或版本变化也保留待办，交给续传处理。",
                  [S+"SyncQueueManager.swift#L107-L157", S+"SyncQueueManager.swift#L225-L256"], "队列遍历"),
            claim("sync.anchors", "训练与角度分别以账号区分锚点；存在无服务端时间记录时不推进锚点；恢复以 owner lease 约束，账号或同意变化触发取消。",
                  [S+"SyncRestoreService.swift#L97-L145"], "全量或增量恢复")
        ], ["sync.transport"])
    yield card("sync.formations", "V08", "自定义球形同步与冲突", ["CustomFormationSyncService", "球形同步", "变更游标"],
        "球形同步单独使用变更序列和所有者仓库，在训练记录同步之后运行。先提交 dirty 模板，再分页拉取，冲突由仓库合并并可能产生后续待办。",
        [
            claim("formations.routes", "模板变更用 PUT 或 DELETE custom-formations/clientId，读取时绑定预期账号并带 after，首页不带 through，取得上界后才传 through。",
                  [S+"CustomFormationSyncService.swift#L19-L30", S+"CustomFormationSyncService.swift#L62-L76"], "模板 REST 接口"),
            claim("formations.sync", "先上传 dirty 项并确认服务器应答；缺记录保留本机修改。全量从零回放而不提前擦游标，严格校验分页进度和上界；剩余待办或失败标同步未完成。",
                  [S+"CustomFormationSyncService.swift#L39-L91"], "球形同步循环")
        ], ["sync.coordinator"])
    yield card("store.deletion", "V08", "注销及本地数据归还", ["accountDeletion", "OwnerTransferService", "注销", "本地清理"],
        "服务器注销和客户端保留训练是两条边界。服务器先标记删除并清各类数据，再尝试完成 Apple 撤销及删除账号；本机可转存原所有者记录至游客。",
        [
            claim("deletion.backend", "服务端先记请求、标记删除并清会话凭据和资料，删除头像、球形及变更、训练和角度成绩；Apple 撤销失败返回 pending，完成后记录 completed。",
                  ["backend/src/services/accountDeletion.js#L9-L31", "backend/src/services/accountDeletion.js#L34-L78"], "工作树服务端实现", ["未核实当前生产部署、删除台账保留策略或 Apple 真实撤销。"]),
            claim("deletion.local", "客户端登记待清理账号，经写入准入将训练所有权转到本机游客并丢弃源同步队列，同时转移球形，最后移除待处理登记。",
                  [S+"AccountDataCoordinator.swift#L111-L137"], "本地保留注销数据路径")
        ], ["sync.coordinator"])
    yield card("store.profile", "V08", "个人资料的本机缓存与服务端更新", ["OwnerProfileStore", "个人资料", "账号缓存"],
        "游客资料编辑直接写当前本机所有者的偏好；登录后编辑调用服务端并核响应所属账号，资料缓存按所有者分键。",
        [
            claim("profile.persist", "游客本地更新，登录账号在服务端更新后核当前账号与 ownerKey 才将响应写入状态；失败返回资料保存提示。",
                  [S+"OwnerProfileStore.swift#L309-L346"], "资料编辑保存"),
            claim("profile.guest", "游客的个人信息摘要与选择标记按已保存的球种和球龄显示。跳过的字段不因修改其他资料而自动写入。",
                  [S+"OwnerProfileStore.swift#L134-L156", S+"OwnerProfileStore.swift#L321-L329", S+"OwnerProfileStore.swift#L348-L363",
                   S+"FirstRunProfileFlow.swift#L147-L164"], "设备游客", ["旧记录中已有的有效值继续保留，无法区分是否由旧版自动填写。"]),
            claim("profile.cache", "性别、生日、昵称、球种、水平、球龄、周目标使用 ownerProfile 所有者键；账号资料清理仅移除该账号键。",
                  [S+"OwnerProfileStore.swift#L348-L374"], "资料缓存", ["字段保留不代表当前界面仍允许编辑所有字段。"])
        ], ["store.deletion"])
    yield card("store.clearance", "V08", "每日清台草稿、结算与配额存储", ["DailyClearanceStore", "每日清台续局", "每日清台存储"],
        "草稿、最近完成结果、已使用日及偏好球种分键。读取草稿会丢弃跨日数据，清草稿不删除独立计次标记或同日完成记录。恢复已开始的草稿时还会按首次开球时间或开始时间尝试补记当天使用。完成结果保留规则版本及访问次数等，而历史记录接线需由每日清台专项继续核实。",
        [
            claim("clearancestore.keys", "四个键各自存储草稿、最近完成、已计次挑战日和偏好球种；草稿包含盘面、规则状态、时间及首次开球。",
                  [S+"DailyClearanceStore.swift#L11-L48"], "本地数据模型"),
            claim("clearancestore.day", "加载历史日草稿时删除草稿；今天已有使用日、已开始草稿或完成记录均认定计次；clearDraft 仅删草稿。",
                  [S+"DailyClearanceStore.swift#L98-L138", D+"DailyClearanceController.swift#L340-L345"], "基于当前日判断"),
            claim("clearancestore.result", "结算从草稿复制杆数、犯规、活动秒数、访问次数、完成种类、规则版本和评分汇总，先保存完成再清草稿。",
                  [S+"DailyClearanceStore.swift#L140-L182"], "complete 调用", ["编码失败记录日志，未证明两个默认值写入具备事务性。"])
        ])
    yield card("time.accuracy", "V08", "准度练习有效计时与历史写入", ["AccuracyPracticeViewModel", "LocalAccuracyPracticeRepository", "训练时长"],
        "准度练习按活动秒数积累，仓储将分钟、来源载荷、派生摘要与上传意图共同保存。旧记录由既存会话分钟还原基线，历史统计需按记录种类追查。",
        [
            claim("time.active", "页面可见且应用活跃，未编辑布局、未回放，记录 active 且处于瞄准/计算/播放/结果阶段才计时。",
                  ["CuePhys/Features/AccuracyPractice/AccuracyPracticeViewModel.swift#L874-L887"], "准度练习 checkpointTime"),
            claim("time.commit", "分钟为旧分钟基线加活动秒数整除 60；有作答的记录写同步待办，来源、投影与待办共享一次持久提交，失败撤回。",
                  ["CuePhys/Data/Repositories/Local/LocalAccuracyPracticeRepository.swift#L55-L86"], "准度保存"),
            claim("time.legacy", "旧载荷缺秒数时需读既存对应记录，保留历史分钟或上一次转换结果；非有限、负数或溢出时间拒绝。",
                  ["CuePhys/Data/Repositories/Local/LocalAccuracyPracticeRepository.swift#L89-L105"], "旧载荷恢复")
        ], ["store.schema", "sync.transport"])
    yield card("store.history", "V08", "记录日历、派生缓存与分页", ["TrainingHistoryRead", "历史记录", "TrainingReadStore"],
        "日历走派生读模型。月份只保留每天优先标记，详情按时间与 ID 稳定排序；遇见待读或不可读项拒绝把旧缓存当成正确结果。",
        [
            claim("history.commit", "派生维护与来源经容器事务执行；待处理模型按每批 128 个受影响键更新摘要后 persist，失败撤回派生更改，成功后发布变化。",
                  [S+"TrainingReadCommit.swift#L175-L189", S+"TrainingReadCommit.swift#L223-L244"], "派生读模型提交"),
            claim("history.scan", "读取每页 128 条；扩大候选范围一天后按日历时区精确过滤，存在待处理或不可读键时抛 staleRevision。",
                  [S+"TrainingHistoryRead.swift#L68-L92"], "历史读扫描"),
            claim("history.page", "月标记依优先级、日期、ID 决胜；日分页限制 1 至 128，默认 64，按日期倒序与 ID 升序排序，最多保留 limit+1。",
                  [S+"TrainingHistoryRead.swift#L94-L133"], "历史日与月查询")
        ], ["time.accuracy", "store.schema"])


def access_entries():
    yield card("access.identity", "V08", "游客、Apple 与微信登录身份", ["LoginView", "AuthService", "微信登录", "Apple 登录", "退出游客模式", "年龄信息有误"],
        "登录年龄选项先决定是否可以授权，Apple 与微信分别获取平台授权再交换会话。已登录身份和商店身份分别处理；登录成功也需要后续同步选择。",
        [
            claim("identity.entry", "首次引导可以跳过。选了年龄段后需核对再保存。从「我的」底部直接退出后回到正常登录页，可选择 Apple 或可用的微信。「暂不登录，先体验」回到原游客。手选未满后，退出再点登录即可重选年龄。已知生日未满时继续限制登录。暂不回答年龄问题时继续游客训练，不写入年龄限制。",
                  [P+"FirstRunProfileView.swift#L36-L37", P+"FirstRunProfileView.swift#L65-L74", P+"FirstRunProfileView.swift#L86-L105", P+"FirstRunProfileView.swift#L168-L172",
                   P+"ProfileView.swift#L218-L250", P+"ProfileView.swift#L442-L463", P+"LoginView.swift#L24-L62",
                   P+"LoginView.swift#L72-L130", P+"LoginView.swift#L211-L231", S+"AuthService.swift#L12-L26", S+"AuthState.swift#L572-L621",
                   P+"LoginView.swift#L283-L316", P+"LoginView.swift#L329-L357"], "引导与登录 UI"),
            claim("identity.exchange", "微信取得授权码，Apple 从前台窗口发起授权；交换前核年龄、会话世代与取消状态，返回后核账号与凭据归属，两项 Keychain 写入中任一项失败则清理。",
                  [S+"AuthService.swift#L57-L79", S+"AuthService.swift#L90-L133"], "真实登录分支", ["DEBUG 模拟器有身份夹具。"]),
            claim("identity.local", "手选未满 14 周岁按北京日期限制当日登录。退出游客后可重新确认年龄，确认已满并登录成功才更正原手选限制。已知生日或当日账号生日核验未满仍受限。登录限制解除后，受保护的游客资料和记录仍留在本机。",
                  [S+"AuthState.swift#L189-L261", S+"AuthState.swift#L622-L670"], "本地年龄路径和退出、失效")
        ])
    yield card("access.consent", "V08", "登录后同步选择与游客迁移", ["同步同意", "游客数据合并", "cloudSyncEnabled"],
        "本地数据和云同步按账号选择隔离。打开同步后，存在可导入的游客数据才提出合并确认；拒绝合并仍可同步账号自身记录。",
        [
            claim("consent.choice", "账号同步选择保存在按用户区分的默认值；首次无选择时可提示，关闭时取消待迁移并发通知。",
                  [S+"AuthState.swift#L265-L283"], "登录账号选择"),
            claim("consent.merge", "登录完成后需同步开启才检查游客记录或球形；满足条件只提出确认；确认时再校验当前账号和同意，转移训练和球形后全量同步。",
                  [S+"AccountDataCoordinator.swift#L158-L223"], "游客迁移路径"),
            claim("consent.decline", "拒绝合并保留游客数据与队列、继续账号全量同步；待迁移选择未完成时前台激活不能绕过。",
                  [S+"AccountDataCoordinator.swift#L226-L246"], "拒绝及前台恢复")
        ], ["access.identity", "sync.coordinator"])
    yield card("access.quota", "V09", "会员门禁与专项练习的免费额度", ["ProAccessPolicy", "AngleUsageLimiter", "每日免费题数"],
        "会员功能通过权益状态决定是否进入，普通专项练习另有每日额度和持久化计次。具体路由是否收费需核 requiresPremium；额度不能用宣传页代替执行判断。",
        [
            claim("access.policy", "非会员要求功能直接允许；要求会员时无会话需登录，有权益允许，尚未解析时等待，解析后无权益需 Pro。",
                  [S+"StoreKitService.swift#L69-L91"], "ProAccessPolicy"),
            claim("access.route", "练习主页明确列出八项会员工具；入口在需登录或需 Pro 时弹订阅，其余决策进入路由，包含权益仍待核分支。",
                  [A+"Views/AngleHomeView.swift#L65-L78", A+"Views/AngleHomeView.swift#L674-L682"], "练习主页 open", ["目标页面的执行校验需继续核查。"]),
            claim("access.limits", "普通专项每天免费 5 题，多球走位每天免费 1 局。常规练习每轮分别为 15 题和 5 局。计数器按项目共用，匹配同一前缀的 2D 和 3D 入口共用额度。未匹配时回落到 angleTraining，会员不受 isLimitReached 阻断。",
                  ["CuePhys/Core/Training/TrainingProject.swift#L6-L10", A+"AngleUsageLimiter.swift#L19-L55", A+"AngleUsageLimiter.swift#L66-L87", "CuePhys/Features/MultiBallPractice/MultiBallPracticeController.swift#L563-L595", "CuePhys/Features/MultiBallPractice/MultiBallPracticeController.swift#L617-L623"], "已列明训练项目", ["多球自由练习需要 Pro，不因第 5 局而自动结束。其他训练的具体计次点需查对应 ViewModel。"]),
            claim("access.dedupe", "旧日尝试不占今日额度，重复 UUID 回调不应重复计次；带 quota 的分支使用 reconcile，接受前可调用 reserve。",
                  [A+"AngleUsageLimiter.swift#L142-L165", A+"AngleUsageLimiter.swift#L174-L180", "CuePhys/Core/Training/TrainingQuotaLedger.swift#L87-L118"], "按尝试 ID 计次")
        ], ["access.identity"])
    yield card("access.clearance", "V09", "每日清台首次开球、续局与重开权益", ["每日清台免费次数", "authorizeFirstBreak", "DailyClearanceController"],
        "新挑战及首次开球检查当天使用状态。摆好球未开杆与已开始挑战不同；解锁后准备摆球，由用户实际开杆。",
        [
            claim("clearanceaccess.gate", "非 Pro 且当日已计次时新挑战受限；已开始的草稿继续开球可通过；首次开球确认以实际击球日期写入计次并保存草稿。",
                  [D+"DailyClearanceController.swift#L81-L111"], "首次开球"),
            claim("clearanceaccess.restart", "订阅取消保留原盘面或结算；购买后有待选球种则重置为手动摆球；申请新挑战受限时展示升级。",
                  [D+"DailyClearanceController.swift#L92-L117"], "升级弹窗与新挑战")
        ], ["store.clearance", "access.quota"])
    yield card("pro.catalogue", "V09", "购买与已开通页共享权益展示", ["ProOffer", "SubscriptionView", "SubscriptionStatusView", "MembershipPresentation"],
        "购买页、状态页共享 ProOffer；各自传入账号卡、底栏、状态及标题。工具权益目录从已列路由筛选 requiresPremium；改比较表或工具权益时必须反查两个宿主。",
        [
            claim("pro.presentation", "会员弹窗 iPad 用全屏，其余用 sheet；ProOffer 是购买与状态共用目录，工具公开列表依据 route.requiresPremium 筛选。",
                  [P+"ProOffer.swift#L3-L29", P+"ProOffer.swift#L48-L60"], "共享组件"),
            claim("pro.hosts", "购买页传 status false 并提供价格、法律与购买按钮；已开通页传 status true，提供状态及操作；两个宿主都通过 restoreResult 展示恢复结果。",
                  [P+"SubscriptionView.swift#L179-L191", P+"SubscriptionView.swift#L568-L572", P+"SubscriptionStatusView.swift#L54-L63", P+"SubscriptionStatusView.swift#L195-L201"], "两入口", ["展示的权益仍须逐项查执行路径。"])
        ], ["access.quota"])
    yield card("pro.purchase", "V09", "终身 Pro 商品与购买状态机", ["StoreKitService", "SubscriptionManager", "终身会员", "appAccountToken"],
        "首发商品加载仅请求终身 ID；历史月年商品仍被识别。购买提交前核当前账号与权益，付款后再确认交付；等待确认有独立防重复付款状态。",
        [
            claim("purchase.products", "旧商品 ID 可映射现行 ID；加载只请求终身，购买只接受终身非消耗商品，按 CuePhys 用户稳定生成 UUID 归属。",
                  [S+"StoreKitService.swift#L128-L168"], "StoreKit 商品和交易"),
            claim("purchase.admission", "拒绝并发交易，准入要求有账号 ID，离线保留身份也能提供这个 ID。付款前刷新权益，已经拥有直接解锁，归属异常、待确认与待购买状态阻止再付。",
                  [S+"SubscriptionManager.swift#L199-L234", S+"SubscriptionManager.swift#L637-L646", S+"SubscriptionManager.swift#L661-L685"], "购买入口"),
            claim("purchase.outcomes", "购买异常返回也会复核当前账号权益，不自动付款或同步。结果区分解锁、待确认、取消、待批准、切号和失败；付款前已有待核终身权益时直接返回 confirming。只有进入付款结果处理且会话仍匹配时，待确认或待批准才写 awaitingProductID。",
                  [S+"SubscriptionManager.swift#L671-L734"], "购买结果")
        ], ["pro.catalogue", "access.identity"])
    yield card("pro.restore", "V09", "恢复购买、验证与未确认交易", ["恢复购买", "AppStore.sync", "Transaction.currentEntitlements", "撤销"],
        "用户主动恢复调用系统同步；同步完成仍需验证当前权益。当前交易未取得时，不能把旧归属提示当作有效会员。原机与本地 StoreKitTest 的条件分别追查。",
        [
            claim("restore.read", "恢复调用 AppStore.sync，权益从 currentEntitlements 读取，交付重扫 unfinished；撤销交易不能进入当前有效权益，宽限期由 StoreKit 当前权益判定。",
                  [S+"StoreKitService.swift#L85-L91", S+"StoreKitService.swift#L171-L207"], "StoreKit 查询与恢复"),
            claim("restore.ownership", "在线账号和离线本地账号都可关联会员会话；当前权益筛选同一归属 UUID，明确区分他人或未归属、撤销、历史或未验证；只有当前匹配权益设为会员。",
                  [S+"SubscriptionManager.swift#L177-L210", S+"SubscriptionManager.swift#L535-L579"], "权益状态发布", ["DEBUG 显式夹具有独立入口。"]),
            claim("restore.result", "恢复需要允许会员的账号会话，并发拒绝；系统同步后复查，待核终身时等待一秒再读；权益仍无则区分归属、未确认及找不到，取消单列。",
                  [S+"SubscriptionManager.swift#L756-L828"], "主动恢复"),
            claim("restore.hint", "主动同步成功后，同一在线账号两轮独立复查及交易历史都无终身交易线索，才能清除单独残留的本机提示。仅恢复普通购买资格，仍需用户主动购买。已验证待交付交易按账号单独保护。",
                  [S+"SubscriptionManager.swift#L687-L700", S+"SubscriptionManager.swift#L776-L800", S+"SubscriptionManager.swift#L828-L842", S+"StoreKitService.swift#L211-L239"], "旧提示且未确认权益"),
            claim("restore.device", "原机两种登录和手动同步均完成。后续冷启动核到 Xcode 本地交易，Apple 沙盒首次确认报错，随后普通购买完成交付并在冷启动自动识别。",
                  ["tasks/PRO-1220.md#L9-L14", "tasks/PRO-1220.md#L123-L133", "tasks/PRO-1220.md#L139-L140"], "专项记录所列开发包及原机环境", ["不能据此推断退款或沙盒固定过期。"], kind="原件")
        ], ["pro.purchase", "pro.catalogue"])


def entries(root: Path):
    yield from data_entries()
    yield from access_entries()
