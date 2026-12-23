# guide.V03 记录页同版实测 · 2026-12-21

队列 1395 的 [36 个方法](../../../../output/product-handbook/tech12/history/cases.json) 均通过，14 个单测、22 个 UI 测试，0 失败、0 跳过。[全部 93 张截图](../../../../output/product-handbook/tech12/history/index.html)及[图文索引](../../../../output/product-handbook/tech12/history/review-v03/frames.json)可按方法回查。历史页为同一 Debug 模拟器构建，iPhone 16、iOS 26.2（23C54）、Xcode 26.2、简中、竖屏、浅色，订阅页按自身主题显示深色。当地时间 Asia/Shanghai，今天 2026-12-21。

## 结论及限制

- 普通身份的今天及 10 月 23 日（往前 59 天，训练记录恰为当地 00:00）可打开训练与普通认知详情，训练为直线练习 6/10、7 分钟，认知为 30° 与 31°、平均误差 1°。训练关闭键和认知「完成」均返回原选日期。
- 10 月 22 日（往前 60 天）普通身份的两行均有锁定标记，逐行点击均打开订阅页，无训练或认知详情。关闭后日期未变。相同日期的模拟 Pro 可打开两种详情。
- 普通身份今天的工具行没有详情。模拟 Pro 在同一日期分别点 scene2D、scene3D、aimPoint2D、aimPoint3D、工具、模拟准度共 6 行。均无对应按钮，点击后仍能命中当天原行，训练、题目明细和订阅弹层均未出现。四个认知摘要使用同一测试名称，须结合 AX 标识和[测试日志](../../../../output/product-handbook/tech12/history/remote-v03/evidence/tests.log)区分，未验真实训练标题。工具为 3 分钟，准度为模拟 1 题、进球 0。
- [工作区输入](../../../../output/product-handbook/tech12/history/current-files.json)基于 7087780f4fd396ed6fbf933cbb62e55e5f3a9647 当时的磁盘内容，重复读回一致。[受测清单](../../../../output/product-handbook/tech12/history/manifest-v03.json) 5,238 个文件，快照 c548bf7b524acea01d731df6bfa9c316cabad774c0ed011dbad5217b0c86e30e。主树未改。隔离包追加 [XCUITest](../../../../output/product-handbook/tech12/history/V29W2aHistoryDetailUITests.swift.diff)、[内存种子](../../../../output/product-handbook/tech12/history/TrainingReadPreview.swift.diff)和[空商品替身](../../../../output/product-handbook/tech12/history/StoreKitService.swift.diff)。历史页以离线模拟账号、强制普通和强制会员启动；日历、读模型、行、权限判断、详情和订阅页代码不改。订阅页显示重新加载商品符合本包条件。无真实账号、购买、恢复、云同步、真机或商店验收。未测第二页滚动位置、删除、已删来源、改分重算和其他机型。
- 同包蛇彩两种身份的课程、收藏、计划入口各三项通过，普通账号点击计划出现订阅，模拟 Pro 到激活确认后取消。另有蛇彩练习权限、每日清台两项、V51、小屏首启两项、英语帮助、三语心得搜索、预判双链接、动作库精讲、模拟会员登录返回。已查看同包截图缩览，V51 休息弹层图含系统通知权限框，不证明通知授权或送达。未包含冻结后提出的接打引擎测试和另外 3 个追加单测。游客根页另见修后批次。

## 签收

[原始结果](../../../../output/product-handbook/tech12/history/remote-v03/evidence/tests.xcresult)与[验证记录](../../../../output/product-handbook/tech12/history/results.log)已回传，首次 SSH 中断后仅续传缺失文件。原队列完整校验并[签收](../../../../output/product-handbook/tech12/history/remote-v03/cleanup-receipt.json)，独立逐文件核对 1,762 项清单摘要、36 个方法、构建和安装目标、[安装前与测试后 2,940 文件指纹](../../../../output/product-handbook/tech12/history/bundle-fingerprints.jsonl)一致。[设备与工作目录](../../../../output/product-handbook/tech12/history/cleanup.log)已归还。旧 W572 附加语言校验器写死 4,237，报 Wrong language product。[本版独立核验](../../../../output/product-handbook/tech12/history/resources.log)英文、繁中键集一致，均为 4,238，App、扩展与冻结原件摘要一致；旧校验器未改。全书由主控统一收尾。

## 历史页原图

在 26 张历史页图中，21 张为业务画面。另 5 张因 tearDown 时 hasSucceeded 尚无最终态，名称含 V03-failure，保留为冗余收尾证据。判定以 xcresult 为准。以下按界面列出 21 组原件。

- [V03-ordinary-calendar](../../../../output/product-handbook/tech12/history/review-v03/all/C9B1850D-42B6-4265-9C6B-20320FE25986.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/D8FC1715-0F72-4145-9674-D5265C2A0F3C.txt)
- [V03-ordinary-day59-list](../../../../output/product-handbook/tech12/history/review-v03/all/A3539FC5-A980-4740-B109-BC2E3B8B039A.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/1260D06D-E223-4975-80E9-369ACE37A8F1.txt)
- [V03-ordinary-day59-quiz](../../../../output/product-handbook/tech12/history/review-v03/all/F19B1890-422D-4125-920D-752057273C6D.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/67B2A8ED-C566-4538-A64C-B5C78351E8C5.txt)
- [V03-ordinary-day59-training](../../../../output/product-handbook/tech12/history/review-v03/all/7A32EBDE-6535-4743-A617-3D2109301001.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/2694B428-5A43-425D-8CEE-58C80E07E4C6.txt)
- [V03-ordinary-day60-quiz](../../../../output/product-handbook/tech12/history/review-v03/all/019F6133-04CC-471C-AFB4-E0F2C1439722.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/F23C7A3D-6569-49D6-9592-A475E8A17F65.txt)
- [V03-ordinary-day60-quiz-offer](../../../../output/product-handbook/tech12/history/review-v03/all/A9ACEF4C-A26B-4D61-BEC6-2F7E61526331.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/5CB204E1-DE50-4DCE-BF1D-B0214A7781A9.txt)
- [V03-ordinary-day60-training](../../../../output/product-handbook/tech12/history/review-v03/all/CFD55680-6221-4888-86FB-B0082DCDA6B9.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/AB3439A1-C379-419A-BA02-0C0C0E931BFA.txt)
- [V03-ordinary-day60-training-offer](../../../../output/product-handbook/tech12/history/review-v03/all/07A0CEE2-75B1-49AA-83F8-52195AFCE744.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/E60D5883-9BCB-40AD-A65D-596D6B31FD20.txt)
- [V03-ordinary-today-list](../../../../output/product-handbook/tech12/history/review-v03/all/F3C79177-0E33-4110-9D55-AAED5A54AD02.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/D6999BA0-59C2-44B5-8C70-16AB6EC30BB5.txt)
- [V03-ordinary-today-quiz](../../../../output/product-handbook/tech12/history/review-v03/all/DB884F50-8872-4A7C-A8B2-471C4D6FB177.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/62992D6D-7A17-41F8-BFB1-4EDD58B35265.txt)
- [V03-ordinary-today-training](../../../../output/product-handbook/tech12/history/review-v03/all/2E317D06-AAA8-408A-9000-1AD71C0D596F.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/882946E9-4BCC-4E87-8B50-5710B99F1D7C.txt)
- [V03-ordinary-tool](../../../../output/product-handbook/tech12/history/review-v03/all/696DB380-4A8F-4766-81B4-357C5CA1E936.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/49B2DFCB-DBAE-464B-9829-235696547495.txt)
- [V03-premium-accuracy](../../../../output/product-handbook/tech12/history/review-v03/all/36DA2349-454E-4E58-B4B0-040242136076.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/39B4724E-4502-4819-A879-A9412B32F9D8.txt)
- [V03-premium-aimPoint2D](../../../../output/product-handbook/tech12/history/review-v03/all/B2841004-BD07-4C04-97E3-7519BEAA19DF.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/A774B854-FF5D-4DC0-A530-222FCC788442.txt)
- [V03-premium-aimPoint3D](../../../../output/product-handbook/tech12/history/review-v03/all/CE597B6B-E7B2-48EA-93E6-0CD2A6F2C969.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/1E4AD8EE-66BF-40B0-A9ED-32A192F1F8A4.txt)
- [V03-premium-day60-list](../../../../output/product-handbook/tech12/history/review-v03/all/EBA7806D-8B77-48C6-82EA-2A6960325989.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/0EF213E6-D1C0-422A-8F22-C9FBEFDB3859.txt)
- [V03-premium-day60-quiz](../../../../output/product-handbook/tech12/history/review-v03/all/5E796DEA-3419-4792-8E4C-CA1385B60884.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/9B4488B1-1D97-42CC-AA6E-B0BB31FD660B.txt)
- [V03-premium-day60-training](../../../../output/product-handbook/tech12/history/review-v03/all/3B77F8F6-469A-4885-A868-66A01B1CCF32.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/77DE8C64-8103-40E2-A533-B19A13E53734.txt)
- [V03-premium-scene2D](../../../../output/product-handbook/tech12/history/review-v03/all/B2450E10-5185-4F69-BB16-BB914EA8EA62.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/D5E81A54-D309-41E3-B4BD-0C1CB5FC0F4E.txt)
- [V03-premium-scene3D](../../../../output/product-handbook/tech12/history/review-v03/all/22112F36-7201-45A6-A9FD-2927FB7C17BD.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/5431449C-0D23-4F52-ACCC-021B2CC2DAAB.txt)
- [V03-premium-tool](../../../../output/product-handbook/tech12/history/review-v03/all/CEDB48B3-EF9F-4B7F-91D6-4CF5A84E357C.png) · [控件树](../../../../output/product-handbook/tech12/history/review-v03/all/D36B4EFA-0E2E-4E8A-83CD-759517D4CAC1.txt)
