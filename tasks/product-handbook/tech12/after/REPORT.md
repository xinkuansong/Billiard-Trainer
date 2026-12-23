# 修后定向复验 · 2026-12-21

Mac mini 受管队列 1396，[7 项全部通过](../../../../output/product-handbook/tech12/after/cases.json)，未跳过。[测试原件](../../../../output/product-handbook/tech12/after/remote-after/evidence/tests.xcresult) · [测试日志](../../../../output/product-handbook/tech12/after/remote-after/evidence/tests.log) · [原图浏览](../../../../output/product-handbook/tech12/after/index.html) · [附件索引与 SHA-256](../../../../output/product-handbook/tech12/after/review-after/frames.json)。Xcode 26.2 (17C52)，arm64 iPhone 16 模拟器、iOS 26.2 (23C54)，简体中文、竖屏。1395 无失败需重测。依指示不补接打或其他已通过项目。

## 4 个修后单测

- 迁移中断恢复。V2 测试库升级字段后重开，剂量为 6、3、1，待处理文件清除。模拟已写入但未清除日志，再次重开仍为 6、3、1，未重复折算。
- 迁移冲突。异常值 8 时整批保留 6、6、8，未决日志隔离且字节不变。各行单独看合法但整批混合的 6、6、1 也原样保留，累计隔离两份。均为临时测试库。
- 训练周。上海时区、系统周首日分别设周日和周一，2027 年 1 月 1–3 日各有训练。周日 3 日两种设置均为 3/4，周一 4 日均归零。
- 整课计时。注入单调时钟，29.75 秒显示 29，连续两次暂停，推进到 40 秒再开始，继续 30.75 秒显示 60。传入极早和极晚墙钟时间均不影响结果。未实际修改设备时间。

## 3 个界面用例与目视结果

1. 游客。启动参数带独立 firstRun.fixture，未传进度已完成的覆盖项。日志实录 onboarding.skip 一次、firstRun.skip 四次，再点 login.anonymous。依次进入训练、动作库、练习、记录、我的。记录以 history.dayReady 确认加载完成，图见 12 月 21 日选中及无记录。我的显示点击登录、游客记录在本机的提示。回训练后终止并以相同参数重开，仍在训练页，未出现引导和游客入口。使用内存库，未验证真机新装、实际游客数据的跨次持久化或登录后合并。
2. 训练目标。离线模拟普通账号和内存样本，画面为本周 1 / 4、本月 12%，1 至 7 天均可见，4 天选中，提醒未开启。断言本周进度、4 天选中及 7 天标签，未操作提醒、改目标或验证月达成率算法。
3. 整课计时。使用原有 V51 活跃训练宿主、内存库、模拟 Pro、预置 360006 秒。运行图显示 100:00:15，暂停图 100:00:16 且按钮改为继续，更多菜单跳过后显示已跳过及恢复。长计时单行，未与暂停、休息、更多重叠，三控件命中框均至少 44 × 44 点。未实等百小时，未验证后台提醒或系统计时服务。

## 快照和签收

[提交](../../../../output/product-handbook/tech12/after/submit.log)以当地 10:44 的本机工作区为准，基准提交 7087780f4fd396ed6fbf933cbb62e55e5f3a9647。[清单](../../../../output/product-handbook/tech12/after/manifest-after.json) 5,238 项，快照 19d4bbf72090d47aaa16f6cf7bdbcac5c1be7b03a6e085f92b8f28d85560a415。仅在隔离的 V29W2aHistoryDetailUITests.swift [追加两类界面测试](../../../../output/product-handbook/tech12/after/V29W2aHistoryDetailUITests.swift.diff)。App 与四个单测原样入包，无生产代码改动。[结束时复核](../../../../output/product-handbook/tech12/after/check-final.log)工作区相对[冻结前原件](../../../../output/product-handbook/tech12/after/current-files.json)仅有全书的 surfaces.py 和 test_surfaces.py 两处变化。未连接真实账号、购买、发布或真机。

[原队列签收](../../../../output/product-handbook/tech12/after/remote-after/cleanup-receipt.json) 121 文件，含摘要清单。[独立核对](../../../../output/product-handbook/tech12/after/receipt.log)清单内 120 项、7 个 selector、构建安装命令、设备、结果与附件。[安装前及测试后](../../../../output/product-handbook/tech12/after/bundle-fingerprints.jsonl) App 和扩展共 2,940 项指纹相同。10 张 PNG 和 7 份控件树均来自已验摘要的原件，整课三图无配对树。[临时设备](../../../../output/product-handbook/tech12/after/remote-after/evidence/lease-after.json)已释放，[本任务临时工作目录](../../../../output/product-handbook/tech12/after/cleanup.log)归还，证据保留。本机容量处于警戒区，未本机构建或主动清理。全书收尾由主控执行。

## 原图与控件树

- [guest-roots-training](../../../../output/product-handbook/tech12/after/review-after/all/1521DF14-FAE0-47E1-9C97-5E377215F903.png) · [控件树](../../../../output/product-handbook/tech12/after/review-after/all/13EBDB0C-EF59-45C6-9412-6C29CE74BD9E.txt)
- [guest-roots-library](../../../../output/product-handbook/tech12/after/review-after/all/58B83C89-82C0-41C5-9BF2-9FDA0C10BA4B.png) · [控件树](../../../../output/product-handbook/tech12/after/review-after/all/11580863-3BFB-4B33-9C36-398C6FEA9CD9.txt)
- [guest-roots-practice](../../../../output/product-handbook/tech12/after/review-after/all/B4F0B671-D7EF-4675-B2D6-E616F7382D8D.png) · [控件树](../../../../output/product-handbook/tech12/after/review-after/all/DF3336ED-A018-43CD-A933-B8BD16999391.txt)
- [guest-roots-history](../../../../output/product-handbook/tech12/after/review-after/all/29487D31-17C9-478B-88AB-C906E882CE63.png) · [控件树](../../../../output/product-handbook/tech12/after/review-after/all/3FA03329-5BA9-4BAC-8139-9497C7487E07.txt)
- [guest-roots-guest](../../../../output/product-handbook/tech12/after/review-after/all/902D4B87-117D-4DC1-AEFC-50F138DC7E72.png) · [控件树](../../../../output/product-handbook/tech12/after/review-after/all/2F58D4F1-B674-4DCD-8298-4E64DED6477A.txt)
- [guest-roots-relaunch](../../../../output/product-handbook/tech12/after/review-after/all/F8D9E803-A18D-4A88-8992-705C1AEC54A0.png) · [控件树](../../../../output/product-handbook/tech12/after/review-after/all/7A096855-14DB-4352-AFC1-C16738334A4E.txt)
- [training-goal](../../../../output/product-handbook/tech12/after/review-after/all/666DDCF2-7764-41D0-82F2-DC082DB6C47A.png) · [控件树](../../../../output/product-handbook/tech12/after/review-after/all/7066A422-DE2C-4950-817D-0BDDED4A31E9.txt)
- [active-training-long-timer](../../../../output/product-handbook/tech12/after/review-after/all/2A42CF34-21A9-4219-AA91-C6C491A58203.png)
- [active-training-paused](../../../../output/product-handbook/tech12/after/review-after/all/68B553DE-5A1F-4EA8-A1BA-DFC1ED75F974.png)
- [active-training-skipped](../../../../output/product-handbook/tech12/after/review-after/all/7A06FD79-0E11-4E9A-B4BA-6D2860BBD813.png)
