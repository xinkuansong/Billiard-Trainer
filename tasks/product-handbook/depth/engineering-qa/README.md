# 工程条目独立复核

范围为 engineering.entries(kb.ROOT) 返回的原始卡片。逐段读取 claims 的全部行号范围，核对正文、条件和例外。下表按 engineering. 后的 ID 对照，证据取卡内对应 key，补读行号另列。accepted.json 只绑定复核时原始卡片的摘要。此处仅确认工作树静态逻辑与专项记录的陈述，未构建、运行应用、实测网络或交易，也未批准产品或发行。

| ID | 逐项结论及限制 |
|---|---|
| build.client | targets 的 iOS 17、两个依赖、共享本地化和独立资源均见 XcodeGen。sdk 的 zip、隐私资源及四框架三库与 Package 一致。widget 入口确有 RestTimerLiveActivity。checks 对照 pre/post 脚本，未推出实际签名或打包结果。 |
| store.schema | entities 核得 V6 十一实体加 V7 一个派生实体。migration 的六段均为 lightweight，磁盘容器打开后才做条件剂量迁移、未分配所有者及 V54 归一。customdose 按历史球形数整除、下限 1，另核 QiuJiSchemaV3.swift 260–270 的列判据和实际循环。 |
| sync.transport | session、angle 两组字段与模型逐字段相符，前者有 by-client 删除，后者解码缺题型和误差分别补 table2D、0。page 是 cursor 优先，after 可空，带预期账号。gate 仅两组，另核 verify_sync_schema_alignment.py 280–344 的阻断与退出路径。 |
| sync.coordinator | pipeline 在当前会话、同意修订及操作有效时先上传再拉取再同步模板，失败退避上限 300 秒，成功后查残余。queue 按账号和创建时间遍历，两类失败均保留。anchors 按账号及类别区分，缺时间不推进，所有者监听以传入上下文为前提，另有同步变更及会话失效通知。 |
| sync.formations | routes 用 UUID 路径 PUT 或 DELETE，读取必带 after，首轮无 through，后续带前页上界。sync 对缺记录保留修改，全量从零开始，比较 next、through 和 hasMore，游标不倒退，残余项也报未完成。 |
| store.deletion | backend 核实 requested、标记、清理顺序及 Apple 撤销异常 pending。无授权材料可走 manual，completed 不能证明 Apple 已撤销。local 在写入准入内把记录和模板转游客，丢源队列，两步成功才移除登记。 |
| store.profile | persist 游客写本地，正式登录后核响应账号与 ownerKey，错误及切号返回提示。并发保存会提前返回。cache 为分所有者的七个字段，昵称有写入条件，清理仅限账号前缀。 |
| store.clearance | keys 核实四个独立键以及可选首次开球时间。day 对非今日草稿删除，判断时已使用日、已开始草稿、同日结算任一成立即可。clearDraft 只移除草稿，控制器 340–345 另有恢复补记。result 复制结算字段后尝试写入再清草稿，编码失败仅记日志。 |
| time.accuracy | active 仅在所有者匹配且活动条件满足的四个阶段运行时钟，有基线且正增量才累加。commit 核得旧分钟加整分钟，非空作答加待办，失败逆序撤回。legacy 需匹配现存载荷 ID、所有者、版本及时间范围。 |
| store.history | commit 支持读模型时按 128 键分批，统一保存，失败仅撤回派生修改，有变更才发布。scan 前后各扩一天再按时区过滤，待处理或不可读会报错。page 月标记按优先级、日期、ID，日查询 1–128 默认 64，日期降序、ID 升序，多留一条判断后页。 |
| access.identity | entry 年龄继续、未达、取消和未绑定创建按钮均有接线。exchange 两种授权入口、世代、取消、年龄、凭据主体均有检查，任一 Keychain 写入失败即清理。local 进入匿名态及退出后的世代复核成立，另核 AuthState.swift 561–576。 |
| access.consent | choice 首次提示还需 offerChoice，关闭撤销迁移并发通知。merge 需同意、允许导入、允许询问并有记录或模板，确认后二次检查，成功才全量同步。decline 保留游客数据和队列，前台受未决选择约束。 |
| access.quota | policy 核实四种结果。route 八项为真，登录与 Pro 才拦截，checking 仍进路由。limits 普通 5 题每日、每轮 15 题，多球 1 局每日、每轮 5 局，按项目选计数器。dedupe 旧分支按当日和 UUID，配额分支按收据日期、是否收费及 seen 去重，另核 TrainingQuotaLedger.swift 87–117。 |
| access.clearance | gate 无草稿返回 false，已开始放行，首次通过授权时按当前日期记使用日。restart 取消保留盘面，购买后仅有 pendingGame 才重新准备手动摆球，不自动击球。 |
| pro.catalogue | presentation 的 iPad 全屏及其他 sheet 分支成立，候选工具经 requiresPremium 筛选。hosts 购买页传价格、法律和购买按钮，状态页传状态和操作且顶栏底栏槽为空，恢复结果有 noticeKey 才显示提示。 |
| pro.purchase | products 旧 ID 映射、仅请求终身、限制非消耗、按用户生成稳定 UUID 均相符。admission 按用户 ID 和刷新后状态判断，已有终身才直接解锁，离线账号可提供 ID。outcomes 付款前 confirming 直接返回，处理付款结果且世代匹配时仅 pending 和 confirming 记等待商品。 |
| pro.restore | read 核实系统同步、当前交易和 unfinished，排除撤销。ownership 核实在线、离线账号及归属过滤，历史线索不能单独解锁。result 仍待核才延时一秒后二次判断并按需重读，取消单列。device 原件限定追加开发包，双登录完成、五次同步完成仍无终身交易，不能判定退款或原购买环境。 |
