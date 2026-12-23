# 游客跳过资料修复与复验

2026-12-21，受管任务 1397。iPhone 16 模拟器、iOS 26.2、简中竖屏。输入 `7e1c82d558531ea391c14db3c301652505a752aa1cdda64b952be6fa33d22a58`。9 项单元测试和 1 项界面测试全部通过，0 失败、0 跳过。核对[方法清单](../../output/product-handbook/tech12/guest/selectors-guest)、[结果](../../output/product-handbook/tech12/guest/cases.json)与[回传记录](../product-handbook/tech12/guest/STATUS.md)。仅隔离测试副本[追加界面断言](../../output/product-handbook/tech12/guest/V29W2aHistoryDetailUITests.swift.diff)。

1. [1396 原图](CuePhys-1.0-recovery-20261221.md#L7)显示未作答却有「中八 · 球龄 不到 1 年」。1397 再跳过介绍、四步资料，选游客，依次到训练、动作库、练习、记录和我的。个人信息行现在只有标题。进入详情，两项都没选。只选中八，球龄仍未选。再选不到 1 年，返回才有完整摘要。[前后图](../../output/product-handbook/tech12/guest/profile.html)和[界面树](../../output/product-handbook/tech12/guest/compare.log)一致。
2. 回训练页后终止进程再启动，进入训练，未重现介绍或身份选择。核对[全程十张原图](../../output/product-handbook/tech12/guest/index.html)和[十份界面树](../../output/product-handbook/tech12/guest/review-guest/frames.json)。重开断言只核目的页。
3. 单测核实空资料改周目标后两项键仍不存在，重建读取对象后主动选择的值可以保留。只选球龄不推断球种，核对简中、繁中和英语摘要。另核旧资料、不同身份和保存失败。旧版已写的合法默认值不能判断来源，保留原值。
4. 使用独立首启标识、内存库和非会员测试配置。未操作真实账号、用户数据库或商店。T01 保留正式包飞行模式空安装与冷启、空和两档非空数据的五入口及定稿媒体检查。R10 仍需干净的同版候选。
