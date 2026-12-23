# 导航、首启、审核与同步补证

qa.focusfnav.1222 对照 WORK 8add8be8455e373846dc 与 66bf0cc587c9d497062a。限 findings.json 所列 4 项。读取两代清单、数据和新代审计账本，核得 7 条断言原文、输入、来源相同，旧回执有效，故 review.json 保留空数组。旧代 4 份补证签名均有效，现登记与指定代一致。复算 39 文件和 81 个不同引用，原有片段未改。四项均需重签且结果仍为 pending，仅认可补证范围。

R01、T01、T15 新增 tasks/test-plans/CuePhys-1.0-rates-20261222.md 第 33 行。依据 ../../age/REPORT.md 复用本次已核的七份登录源码、图与日志。再次比对 output/age-exit-1222/verified/evidence 下 1,416 个命名摘要，独立 1415 共 3 单元、8 界面。tests.log 第 857–887 行已选 25–34 后从游客进入模拟登录，无第二次年龄点击。第 959–1008 行跳过四题后有年龄点击，开启同步后选不合并。第 231–277 行为查看更正方式、关闭、重开仍受限。未触发真实授权或发信。

R01 的 ../../navigation/routes.tsv 并集 57 份文件与 rates 送测清单一致。登记 53、当前 55，共 30 变、4 入、2 出。首登已有进入训练页的样本，但 RootView.swift 185–201、ProfileView.swift 129–135 和 SubscriptionView.swift 213–219 三入口返回条件不同。仍需补首登其余返回状态、购买页原选择、统计关闭和同名计划。T01 缺正式包离线空安装和冷启分档。T15 缺独立测试者按双语备注使用同包实走账号、会员、恢复与删除。

1417 另核 output/product-handbook/tech12/rates/remote-rates/evidence 下 1,368 个命名摘要。tests.log 第 37、39、44、49、54、372、539 行分别为五项单元与两项 UI。review-rates/frames.json 的七对图树摘要吻合，rates-guide-before 和 rates-guide-return 的树第 207、211、222 行均为继续计时、第 1/7 杆、0/7 组、2/105 球，文章树第 366 行有关闭。仅证明暂停中精讲往返，不能扩大到登录或同步。两批 5,282 路径中四个文件不同。

sync.coverage 的补证正文未变，所引同一测试计划第 19 行未变，因文件整体变动而需重签。旧 output/i18n-20261213/wave14/remote-zcm/evidence/tests.log 第 45、52 行通过。CuePhysTests/V53AccountDataCoordinatorTests.swift 第 162–278 行确认损坏项首次阻止上传和拉取、保留两待办，修复再同意后上传两条、拉取两次、待办清零。不能据此认定部署索引、真实回执或异机读回通过。

未运行测试、同步或签收。
