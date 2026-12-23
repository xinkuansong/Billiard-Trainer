# 后续补证清单

内部工作版 `b339636a25c1d0a3bc75`，2026-12-21。本页列出本轮尚未关闭的条目。同一份回执可以服务多个条目，每项分别看证据和适用条件。新会话用 `python3 -IB scripts/handbook/kb.py todo --limit 80` 查实时结果。

50 条待核包括 19 项发布检查、15 项候选测试和 16 条专题。另有两处冲突。可先在下方找到负责方，点编号看该代的逐行依据。需实际交易、用户决定或发行回执的项目等待相应材料。商店仍暂停。

[核实报告](RESULT.md) · [完整 726 条前后对照](control/coverage.tsv) · [补证步骤](WORKFLOW.md)

## 先处理两处冲突

- [drill_c042](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/drill_c042)　当前课程资源标为免费课程（isPremium=false）。详情锁要求课程为 Pro 且用户无会员。旧任务 T-P18-29 要求改为收费，首发决定仍待 R03 核实。 由产品确认单课首发权限，再由 R03 核对动作库、计划和专项的不同门槛。
- [view.RoomStyleSelectionView](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/view.RoomStyleSelectionView)　v47 标注 debug-only，但通用设置的球房入口已在当前源码中直接出现。 由 R01、R03 对照正式候选的通用设置入口与页面登记表，再处理旧标注。

## 按证据复用的 16 条专题

| 条目 | 已能确认的部分 | 仍需补证 | 负责方 |
|---|---|---|---|
| [engineering.pro.restore](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/engineering.pro.restore)<br>恢复购买、验证与未确认交易 | 恢复先发起一次系统同步，再按账号标识重读权益。若终身交易仍待核，等待一秒再读。已撤销、他人归属与未发现交易分开处理。追加开发包原机手动同步五次，均未检出可验证的当前终身交易。 | 原机同步完成仍无可验证终身交易，需原购买环境下的归属和恢复回执。 | 支付测试 |
| [fps](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/fps)<br>球桌帧率与高刷取舍 | 低电量把上限收至 60，严重到 critical 才限 30。旧机固定两杆的 119.98 Hz 与连续前 21 杆的 109.02 Hz 取样窗口不同。首发调整后的九项模拟器测试覆盖策略、播放和设置，未测整机节电量。 | 缺首发调整同机同输入的持续实显、热态与整机耗电对照。 | 性能测试 |
| [guide.V03](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/guide.V03)<br>记录能不能点开，先看日期和记录类型 | 普通用户从当地今天往前数五十九天，连今天共六十个日期。先分清摘要行和可点行，再查日期限制及详情类型。12 月 20 日模拟器记录显示，改分后重开英文和繁中详情，首组 4/15、总计 4/105 与笔记一致。 | 旧图名无法证明当前显示，缺同版日历、两种详情、锁定及只读行原图。 | 界面审查 |
| [guide.V04](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/guide.V04)<br>初级蛇彩怎么练，为什么同名入口有锁 | c042 单课当前免费，练习栏蛇彩另受会员限制。第一组八种首杆要比较给二号留下的机会，第二组才连打五杆。12 月 19 日抽取的 74 份动作文件中，44 份免费、30 份收费，不能据此推算各入口实际可用数。 | 缺单课最终定价决定、普通和会员三入口复核及两组图序与留位的教练确认。 | 产品与教学 |
| [guide.V08](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/guide.V08)<br>换机后少了一条训练，沿着记录查到哪里 | 新设备缺一场训练时先查游客合并选择，再查账号和分类游标。注销后还要核旧备份重放能否再次删除相应数据。异机已补拉并核验两份密文。另一次本地试验重新写入合成数据并执行两轮补删，另一账号同编号记录仍在。两次试验没有解密真实归档。 | 缺异机备份隔离恢复、注销重放及被删账号与关联记录不再出现的对账。 | 数据运维 |
| [guide.V09](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/guide.V09)<br>已买终身 Pro，为什么还看到购买页 | 付款前先查是否已拥有，恢复同步后再查当前归属。模拟撤销只能证明给定输入下的重新判断，不能据此推断实际到账。旧商品本地模拟退款后关闭了 Pro。新开发包原机两种登录均完成，五次手动同步仍未找到可验证交易。 | 缺真实交易购买、换机恢复、退款撤销以及练习准入变化的同账号记录。 | 支付测试 |
| [guide.V10](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/guide.V10)<br>官网能选英文，应用打开后会用哪种语言 | 官网可用英文，正式应用当前只启用简中。仅偏好法语的设备在三语调试包会回退英语，在当前正式配置会回退简中。小屏模拟器核过注入语言的引导、资料和报价，未覆盖商店新装时的系统选择。 | 缺正式候选新装、切语重启、系统跟随和六组商店素材的逐项验收。 | 本地化 |
| [guide.V11](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/guide.V11)<br>怎样证明一次修复真的解决了问题 | 三个用例都在等待独立取消行时中断，未进入扎杆与跳球历史。统计长标题即使控件树完整也可能截字。138 张修前原图中英文 73 张、简中 35 张、繁中 30 张，统计菜单要复拍展开及选中态。 | 缺原设备条件下十二项定向复测和修正后的三语原图。 | 界面测试 |
| [guide.V12](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/guide.V12)<br>官网已更新，哪些地区能下载和获得支持 | R5 官网切换只证明网站发布。地区表的六地建议暂缓、二十一地依据不足和其余一百四十八地待确认互不重叠。地区工作表将乌兹别克斯坦的数据类别单列复查，卢旺达和赞比亚还要分别确认监护人同意。 | 缺各市场批准、当地网络与匿名支持实测、后端部署和商店放行回执。 | 发行总控 |
| [inventory.evidence.gate](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.evidence.gate)<br>2026-12-19 门禁失败与本地测试范围 | 当次精讲和双端结构子项通过，总门禁仍在导航签名处退出 2。后端 54 项与身份脚本 5 项只覆盖本机。后续隔离时钟测试记录了本机后端 68/68，不能替代同版部署复验。 | 缺同一候选归档的签名检查、生产版本核对与沙盒交易回执。 | 发布工程 |
| [inventory.evidence.visual](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.evidence.visual)<br>跨尺寸视觉、运动与原机验收 | 旧失败需回原机复验。新装与备份升级分开记录，动效和交互需同时观察开始及结束状态。三语模拟器留存 138 张修前原图，英文统计菜单截断与首启箭头语义均需复验。 | 缺候选三语、深浅、辅助功能、小屏键盘与平板分屏的结果和原图。 | 测试工程 |
| [inventory.language.store](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.language.store)<br>商店主要语言、宣传页及首启 | 六组本地素材按三种语言和两类设备组合，每组十张海报与三条视频及封面。商店默认语言和首次启动语言要分开验证。暂停时仅记录手机五张、平板四张候选截图及一张内购审核图，英文曾复用旧图。 | 恢复授权后读回主要语言、截图继承和视频回退，逐店比对候选新装。 | 商店运营 |
| [inventory.service.privacy](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.service.privacy)<br>上海账号服务与生产整改边界 | 即使用户拒绝训练云同步，登录后仍有账号和头像处理。上海服务和本地整改记录只反映当时范围。本机合成身份验证了私有缓存策略，九类日志请求使用本地响应器。两轮合成补删也未覆盖真实归档。 | 缺生产缓存与日志验证、轮转记录、供应商合同、快照和恢复后补删验证。 | 后端与隐私 |
| [pro.recheck](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/pro.recheck)<br>原机重登成功后，为何仍未恢复终身权益 | 追加包已验证两种登录。五次同步结束后仍缺可验证交易，不能据此判断退款或要求重购。本机隔离回归保留 iOS 三项日期断言失败，macOS 日期测试 3/3 通过，拆分后的 iOS 组仍待重跑。 | 在原购买环境补交易来源、账号归属、重启权益和防重购实测。 | 支付与账号 |
| [release](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/release)<br>1.0 发布身份与候选验收 | 工程版本与旧商店版本记录不同，运行页取包内字段。仅靠版本名无法区分同号开发包与已分发制品。12 月原机开发包虽有主程序和扩展签名检查，仍缺同一分发归档的制品与安装证据。 | 补同次签名归档、制品摘要、渠道安装和发售回执，绑定同包候选实测。 | 发布工程 |
| [sync.coverage](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/sync.coverage)<br>数据升级前，双端结构检查能证明什么 | 对齐检查只覆盖训练与角度两对模型。客户端单方面多写字段会阻断，服务端多字段和一般类型差异列警告，数组缺子结构可触发阻断。旧模拟器与本地数据库逐条比对的是训练。B6 原机覆盖安装核过旧行，意外新增的工具记录不能作为受控同步结果。 | 补旧库迁移、线上版本、传输重试与双端去重对账，另核未登记模型。 | 同步工程 |

## 15 项候选测试

| 条目 | 已能确认的部分 | 仍需补证 | 负责方 |
|---|---|---|---|
| [inventory.testcase.t01](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t01)<br>T01 测试 | 首次离线跳过资料和完整引导要各走一遍，游客应能进入训练。旧模拟器曾跳过引导到达训练首页。三语首启另查过 18 屏，英文继续箭头仍需修后复测。 | 缺空、少量与正常数据下五入口及离线冷启结果。 | 测试工程 |
| [inventory.testcase.t02](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t02)<br>T02 测试 | 从收藏返回后应能对上原课、逐杆图和历史记录。模拟器已区分保存前后的历史按钮，改分后重开详情与笔记相符。 | 缺免费与 Pro 至少五课的顺序、恢复位置和只写一次的对账。 | 内容测试 |
| [inventory.testcase.t03](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t03)<br>T03 测试 | 非法分数修正后还要经过后台切回和保存重试。模拟器改分记录中首组从 2/15 变为 4/15，总分从 2/105 变为 4/105，重开后仍可读。 | 补键盘遮挡检查及组序、成绩、有效时长与历史统计的比对。 | 训练测试 |
| [inventory.testcase.t04](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t04)<br>T04 球桌 | 拖瞄的最后一次输入要对应当前解，切换视图仍是同一题。模拟器分离角切语后保留 2D 和首杆 33.3，扎杆与跳球用例在清空弹窗中断。 | 缺各模式代表球形的观察恢复、回放、撤销、跨页隔离和帧表现记录。 | 球桌测试 |
| [inventory.testcase.t05](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t05)<br>T05 账号 | 跳过年龄、未满与已满十四岁分测。取消授权不得误建账号。追加开发包原机微信与 Apple 均完成重登。早期微信自动回跳未提供人工取消机会。 | 缺有无微信设备的真实回跳、中断、冷启、原动作承接与迁移选择记录。 | 账号测试 |
| [inventory.testcase.t06](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t06)<br>T06 账号 | 离线编辑后重复同步要收敛，退出一端不能影响另一端。本地隔离库中，拒绝合并只上传 A 的一条，随后同意时新增两条。另一次生产服务双模拟器合成会话中，A 退出后 B 仍在线。 | 补拒绝与接受两路数据、待办变化、旧请求返回后 B 账号隔离对账。 | 同步测试 |
| [inventory.testcase.t07](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t07)<br>T07 账号 | 两种登录方式应指向同一身份，注销重注册须检查旧历史是否复活。本地模拟换码后双向绑定可读同一份训练。另一次模拟 Apple 撤销失败返回 202，重试后主库移除。 | 补隔离重装、注销取消及确认、头像处理、旧凭据和 Apple 撤销重试结果。 | 账号测试 |
| [inventory.testcase.t08](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t08)<br>T08 会员 | 同项两视图共享额度。还要单列每日清台、记录期限、计划和精讲。小屏隔离测试可见三语对比表及报价，12 月 19 日复核指出英文短表可能混淆大类与单项。 | 缺游客到登录、受限到购买以及已购页的逐项权益和轮长记录。 | 会员测试 |
| [inventory.testcase.t09](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t09)<br>T09 交易 | 取消交易后再买，需验证只产生一笔交易，并进入实际付费课。旧商品本地关闭付款弹窗后成交数为零，再购买并重启恢复后仍为一笔。 | 缺真实沙盒商品与币种、取消和成功回执、离线冷启及联网复验。 | 支付测试 |
| [inventory.testcase.t10](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t10)<br>T10 交易 | 交叉换训练账号和商店账号，分别看恢复、重复付款风险及撤销。旧商品本地 A 购买后 B 被拒，A 换渠道可恢复。新开发包原机五次同步均未检出当前终身交易。 | 补异机恢复、错账号拒绝、退款后重启以及无归属交易支持路径。 | 支付测试 |
| [inventory.testcase.t11](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t11)<br>T11 交易 | 延迟批准和购买中换号都可能晚到交易事件，未验证时不得解锁。12 月 11 日隔离环境曾在初始化时失败，换 iOS 17 后原十一项均执行通过，含批准、拒绝和并发购买。 | 按故障注入和沙盒分列空商品、断网、连点、批准与拒绝的恢复结果。 | 支付测试 |
| [inventory.testcase.t12](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t12)<br>T12 系统 | 选图取消、保存权限和分享返回分别核。计时结束要查旧通知是否重复。旧模拟器分别核过取消选图、相册拒绝与允许、加三十秒和桌面到点通知。 | 补真机前后台、锁屏和灵动岛声震、加时及跳过结果，无需实发朋友圈。 | 系统测试 |
| [inventory.testcase.t13](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t13)<br>T13 时间 | 用隔离数据跨过年末两分钟，分开看全活动与训练统计。旧日历计算核过六个时区共 10,950 个时点，含半小时夏令时变化，未在设备上切换时区。 | 缺换时区重启后的日期、时长、去重及额度对照，避免改个人设备时钟。 | 统计测试 |
| [inventory.testcase.t14](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t14)<br>T14 海外 | 海外无微信环境从首次启动走到注销，店区与实际网络分别记。R5 公网记录含微信网页回退和 API 健康，不能证明各目标市场在当地网络下可登录、交易或恢复。 | 补当地 Apple 登录、同步、购买恢复、币种、时延及支持入口的结果。 | 地区测试 |
| [inventory.testcase.t15](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.testcase.t15)<br>T15 审核 | 从空安装只凭拟填的中英文备注操作，不能依赖内部设备。现有审核方案区分游客练习、年龄确认和新账号创建，未取得审核方对访问安排的确认。 | 补独立复现游客、账号、会员、恢复和删除流程的记录及审核访问材料。 | 审核协调 |

## 19 项发布检查

| 条目 | 已能确认的部分 | 仍需补证 | 负责方 |
|---|---|---|---|
| [inventory.releasecheck.r01](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r01)<br>R01 工程与发布 | 导航签名失败，工作区还有文件增减和测试附件变化。12 月 19 日共有文件中 30 份导航签名改变，另有已购页退出、ProOffer 加入。两个测试改用 XCTAttachment。 | 逐项归因并人工复审覆盖清单，补干净候选的总门禁、文档大小和差异检查结果。 | 发布工程 |
| [inventory.releasecheck.r02](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r02)<br>R02 语言与客户端 | 非调试包的语言范围影响教学图、通知和活动扩展，旧手选偏好要保留。小屏四项测试注入语言和身份，六页引导另有 18 屏文本检查，不能证明正式包系统回退。 | 用正式候选核可选语言、系统回退和调试入口隔离，关联 T01–04、08、12、14。 | 本地化 |
| [inventory.releasecheck.r03](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r03)<br>R03 产品与视觉 | 会员两页要同时核权益，独立预览无法反映实际入口权限。旧模拟器留有 18 张三语会员与恢复画面，价格来自测试商店。 | 语言改动串行合并后补最终截图、c042 免费与专项限制实测和产品确认。 | 产品设计 |
| [inventory.releasecheck.r04](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r04)<br>R04 后端与运维 | 本地部分通过，部署后还要确认日志轮转和多会话行为。12 月 11 日双模拟器用合成身份访问生产服务，A 退出后 B 仍能读资料。后续九类日志请求只用本机响应器验证。 | 补同版备份与部署记录、拒绝和健康响应、轮转及登录到退出的复验。 | 后端运维 |
| [inventory.releasecheck.r05](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r05)<br>R05 数据可靠性 | 恢复后要检查已删除数据是否重新出现，恢复演练限隔离环境。12 月 18 日异机两份密文和回执相符，未解密。另在临时数据库重写合成账号后两次补删，另一账号记录仍在。 | 补异机下一周期业务和注销对账、恢复点与耗时、告警实收、有限并发结果及回退人。 | 数据运维 |
| [inventory.releasecheck.r06](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r06)<br>R06 隐私与合规 | 隐私文案需逐项对应账号、照片、支付、日志和备份的实际处理。暂停时九类数据问卷仅存草稿。R5 切换时三份法律原文仍为简中，译稿未上传。 | 缺三语定稿、生效页面、匿名及应用内访问结果和最终申报比对。 | 隐私负责人 |
| [inventory.releasecheck.r07](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r07)<br>R07 发行与法律 | 地区问题可以单独暂缓，应用、内购与未来新增市场要分别看。175 地区均在评估范围内，六地建议暂缓、21 地待补证、148 地待确认，无获批清单。 | 补逐地区依据、审核人及日期、国内办理结论、原表校验和获批范围。 | 发行与法务 |
| [inventory.releasecheck.r08](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r08)<br>R08 身份与审核 | 当前保留游客、Apple 和微信。审核员仍需能走完全部账号和会员流程。用户已撤回新增专用密码的建议，审核访问安排尚未取得 Apple 确认。 | 补 T15 复现和可用演示凭据或获认可的替代方案。 | 审核协调 |
| [inventory.releasecheck.r09](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r09)<br>R09 发布工程 | 锁版依赖工程、语言及视觉收口，应用和活动扩展都涉及签名。11 月 23 日成功的归档未签名且指向临时校验地址。12 月 20 日主程序和扩展签名检查针对开发包。 | 补签名归档、二进制与符号 UUID 对照、安装和分发体积及回退包记录。 | 发布工程 |
| [inventory.releasecheck.r10](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r10)<br>R10 测试与内容 | 五个主入口之外还要测弱网、空数据和跨年，跳过项要保留。三语模拟器首轮 26 项通过 23 项，三项在同一确认框中断，修后十二项尚待复测。 | 补同版受管测试、关键界面矩阵及原图，逐一关闭真实 P0 和 P1。 | 测试工程 |
| [inventory.releasecheck.r11](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r11)<br>R11 性能与体验 | 旧版长局数据仅能用作参照。手机和平板应在相同条件下比较 30 与 60 帧。首发调整后九项模拟器测试覆盖偏好、播放和设置。旧版两端 59.99 Hz 仅指 60 档长局普通滚球段。 | 补候选冷进桌、回放、后台、内存、整机、热态和实际帧间隔及声震读屏记录。 | 性能测试 |
| [inventory.releasecheck.r12](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r12)<br>R12 商店与 TestFlight | 上传前须确认分发类型，仅供内部测试的包会影响后续正式提交。暂停快照明确未上传发布构建。工程审查时 upload 目标只打印说明。 | 待明确恢复及授权，核 R04、R09 后留处理结果、安装身份和可选版本。 | 发布工程 |
| [inventory.releasecheck.r13](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r13)<br>R13 账号与同步 | 模拟身份与真实授权分别留证，退出一端后仍要观察另一端的数据。B6 覆盖安装后原有 83 条会话、87 条读取记录逐字段一致。多出一条来源待核的工具记录，未计入受控计时结果。 | 补 B6 新增、重复和跨年脱敏对账，双端实测绑定、离线、重装与注销隔离。 | 账号与同步 |
| [inventory.releasecheck.r14](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r14)<br>R14 会员与支付 | 同一商店账号切换训练身份，或付款中途换号，都要核交易归属。12 月 11 日 iOS 17 本地交易组覆盖批准、拒绝和撤销。后续原机开发包完成五次同步仍未恢复 Pro。 | 缺 TestFlight 沙盒购买、异机恢复、退款撤销、币种和账号隔离回执。 | 支付测试 |
| [inventory.releasecheck.r15](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r15)<br>R15 商店资料与权益 | 宣传页需匹配实际可购权益。改过的页面换图，沿用的图片保留比对依据。暂停快照中永久商品按中国大陆 ¥198 配置，英文截图曾复用。三语六组是本地候选。 | 定稿并获准后补默认语言、店区回退、真实价格、媒体及审核资料核对。 | 商店运营 |
| [inventory.releasecheck.r16](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r16)<br>R16 提审与复审 | 应用与首个永久商品各有审核状态。受理、进入审核和审核通过分开记录。暂停时应用和内购均未提交审核，主体手续单列。 | 缺前置签收、手动发布设置核对、提交授权和两项受理状态。 | 发布总控 |
| [inventory.releasecheck.r17](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r17)<br>R17 运营和应急 | 买后未开通与无法登录需要不同支持路径，并提前指定值守渠道。官网对旧版本仅做回滚预检，登录服务原有回滚分支也未实际触发。 | 补停发、暂停宣传与回退演练，脱敏工单、联系人和地区截止日期。 | 运营值守 |
| [inventory.releasecheck.r18](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r18)<br>R18 放行和观察 | 最终放行由用户决定。开放地区还要区分能下载与能付款。暂停时商店配置含 175 地区及未来新增地区，地区工作表尚未批准任何市场。 | 缺 R16、17、19 复核、放行授权、代表店区端到端结果及观察记录。 | 发布总控 |
| [inventory.releasecheck.r19](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/inventory.releasecheck.r19)<br>R19 官网与下载 | 原表将审核站与正式下载分开。站点切换要保留登录回跳与三家验证文件。R5 公网记录核验了微信网页回退、API 健康及 36 个视频的分段响应，旧站仅做回退预检。 | 结合 R5 另核正式政策、分享二维码、真实商店落地及下载后回退。 | 官网运营 |
