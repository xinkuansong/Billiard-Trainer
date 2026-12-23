# W572 · ZDIV 定向回归（2026-12-21）

产品全书 guide.V11，开工代 0e5dbcfd2eefaa534793。[原任务](../../../i18n-20261213/current/WAVE572.md)的 12 项在 Mac mini 受管队列 1393 实跑一次，12 通过、0 失败、0 跳过。ZDIV 选中态截图被遮挡，后续 ZDIW 仅补拍分组三项，3/3 通过，已目视核对展开及选中态。范围止于冻结输入，未测当前全工作区、其他设备或真机读屏。

## ZDIW 最终结果（09:52）

[三语展开和选中对照](../../../../output/product-handbook/resolution/w572/zdiw/groups.png)上排为长项选中后，下排为展开时。三语标题完整。英文以两行显示至 Assistance unknown，简中显示至“辅助状态未知”，繁中显示至“未記錄是否使用輔助”。[树与证据核对](../../../../output/product-handbook/resolution/w572/zdiw/audit.log)确认选中控件 y=636–680 pt，底栏起点 769 pt，净空 89 pt。断言选中值、重开时选中标志及切回最新分组通过。此次只改变测试截图前的滚动和断言，验证滚动后可见性，不保证收起瞬间自动露出。

- [18 张原图](../../../../output/product-handbook/resolution/w572/zdiw/index.html)、[18 对图树](../../../../output/product-handbook/resolution/w572/zdiw/review-zdiw/all/)、[测试日志](../../../../output/product-handbook/resolution/w572/zdiw/remote-zdiw/evidence/tests.log)、[原始结果](../../../../output/product-handbook/resolution/w572/zdiw/remote-zdiw/evidence/tests.xcresult)。iPhone 16 / iOS 26.2，3 通过、0 失败、0 跳过。共 140 项清单哈希复核，安装前后 2,940 文件[指纹](../../../../output/product-handbook/resolution/w572/zdiw/bundle-fingerprints.jsonl)一致。[原验证器](../../../../output/product-handbook/resolution/w572/zdiw/verified-zdiw.json)通过。其余 9 项沿用 ZDIV，未重复执行。
- [本轮收尾](../../../../output/product-handbook/resolution/w572/zdiw/complete.log)归还 build、source 和无引用源码快照。[远端回读](../../../../output/product-handbook/resolution/w572/zdiw/cleanup.log)确认 reclaimed，临时模拟器已删除，旧两组 reviews 均在。远端余 14,381,436 KiB，本机余 10.77 GB，未另行清理。

## ZDIV 执行和证据

- iPhone 16 模拟器，iOS 26.2 (23C54)，Xcode 26.2 (17C52)。开跑前 12.875 GiB，未发现同快照任务。原 574D 提交工具只重定向控制连接与匹配清单位置。冻结快照 cc9f3bddbe283da443abb6c53ab562fe4ae0d0ccca1ed34a7e133da6573b329d，5,192 文件。核对[入队记录](../../../../output/product-handbook/resolution/w572/submit.log)、[选择器](../../../../output/product-handbook/resolution/w572/selectors-zdiv)和[验证结果](../../../../output/product-handbook/resolution/w572/verified-zdiv.json)。安装前与测试后 2,940 文件指纹一致，App 与扩展、语言资源通过原 verify_candidate。
- [XCTest 日志](../../../../output/product-handbook/resolution/w572/remote-zdiv/evidence/tests.log)、[结果包](../../../../output/product-handbook/resolution/w572/remote-zdiv/evidence/tests.xcresult)、[摘要](../../../../output/product-handbook/resolution/w572/remote-zdiv/evidence/test-summary.json)。[首次回传](../../../../output/product-handbook/resolution/w572/fetch-zdiv.log)在 1,544 文件处停滞，断开本任务旧连接，换连接后仅将 fetch 的新建目录步骤替换为已有目录与远端 job.json 字节一致检查，同一 rsync 续传。原队列验签收件，另[逐文件复核](../../../../output/product-handbook/resolution/w572/audit.log) 1,944 项 SHA-256。未重跑。
- [按名称查看原图](../../../../output/product-handbook/resolution/w572/index.html) · [原图及树](../../../../output/product-handbook/resolution/w572/review-zdiv/all/) · [方法与哈希](../../../../output/product-handbook/resolution/w572/review-zdiv/frames.json)。132 个 PNG 附件、138 个文本附件，126 个不同 PNG 哈希，按原索引名称和方法匹配 126 对。下列为重点目视范围。

## 复核结果

1. [清空确认](../../../../output/product-handbook/resolution/w572/clears.jpg)的英、简、繁均无单独取消行。三次均点 PopoverDismissRegion，弹窗消失、击球可用、在桌球数不变。未执行清空。三语均继续至[扎杆与跳球历史](../../../../output/product-handbook/resolution/w572/hists.jpg)，每项 1 题、成功 1 题，标题与成绩可见。
2. [分组对照](../../../../output/product-handbook/resolution/w572/group.jpg)下排展开态英、简、繁完整，英文换两行显示至 Assistance unknown。上排三张 language-cohort-selected 均被底栏遮挡，无法证明收起后长项完整可读。三语均断言选中值、重开选中标志、切回最新分组通过。控件树 y=761、高 44，详见[树摘录](../../../../output/product-handbook/resolution/w572/detail.log)。ZDIV 本批无等效选中态原图，见下方 ZDIW 补拍。
3. [首启](../../../../output/product-handbook/resolution/w572/tour.jpg)三语各 6 屏均显示装饰箭头。18 份继续按钮标签只有文案，没有箭头。未验证实机发音。
4. 今日安排、同名个人模板、简繁分享预览返回、切语后保存失败重试通过。[课程历史](../../../../output/product-handbook/resolution/w572/lessons.jpg)三条均显示两项练习记录。未实际对外发布或发送分享。

## 资源与补拍

[临时设备](../../../../output/product-handbook/resolution/w572/remote-zdiv/evidence/lease-after.json)已释放并删除，远端复查无该 UDID。[complete](../../../../output/product-handbook/resolution/w572/complete.log)已归还本轮 build、source 和无引用快照，[回读](../../../../output/product-handbook/resolution/w572/cleanup.log)为 reclaimed。保留回传和远端证据。本机未构建，按原轻量回传路径执行，空间管理器未发票据。

仅需补拍 testAngleStatisticsEnglish、Simplified、Traditional。复用 ZDIV 冻结层，只替换主控通知完成的 CueLanguageUITests.swift，原文件 SHA-256 为 0f1568e8505d22bbfa85dec4f96b25569761817f7f8b8c0e40135d40cdd5d96c。09:27 [远端实测](../../../../output/product-handbook/resolution/w572/capacity.log) 10.67 GiB，距 12 GiB 差 1.33 GiB，原启动脚本还要求超过 12,720,000 KiB 且满足增量包余量。ZDIT、ZDIU、ZDIV 均已归还，无本批可释放工作。此时尚未提交下一轮。

### ZDIW 补拍预检

已收到主控就绪通知。[新清单](../../../../output/product-handbook/resolution/w572/zdiw/manifest-zdiw.json)的快照为 fb746dc4f2c0e4110e759aaa8552c81d421fad1480ac47013d1eaa3ad1746ca4。[逐项复核](../../../../output/product-handbook/resolution/w572/zdiw/freeze.log)与 ZDIV 相同 5,191 项，只换测试文件 651d23a00f91b52b355a9e8cd676c568fe0ead1a3e5d1be23dc62475893638c9，选中后 revealRow 再断言值。已冻结[三个方法](../../../../output/product-handbook/resolution/w572/zdiw/selectors-zdiw)。

09:28:47 [匹配预检](../../../../output/product-handbook/resolution/w572/zdiw/size.log)远端可复用 5,094 项，增量 98 项共 32,651,029 字节。可用 10.672 GiB，距启动脚本要求仍差 1,529,913 KiB。无本批暂存，相关任务均 reclaimed，测试证据保留。ZDIW 未上传、未排队、0/3 执行。待远端可用超过 12,720,000 KiB 后重取匹配清单，按原队列复核余量，只跑上述三项并检查收起态标题是否完全露出底栏。原 12 项结论仅适用于 ZDIV。

### 09:32 授权范围内的历史工作核查

仅允许逐个归还已经结束、成功、完整证据已回传、无保护或占用的临时构建和源码，容量达标即停。[14 项清单](../../../../output/product-handbook/resolution/w572/zdiw/candidates.log)中 12 项失败，含已登记 complete 的失败任务，均排除。另两项成功，无 hold、complete 或 fetch-receipt，未见 build/source 被占用。未对其他会话执行补传。

|任务|build KiB|source KiB|远端证据清单|本机审阅目录 KiB|
|---|---:|---:|---:|---:|
|ball-move-20261019-r9|724272|611012|2752 项，1143352005 字节|4808|
|ball-move-20261019-r9-pad|723612|611012|1718 项，830442160 字节|1736|

[历史记录](../../../BALL-MOVE-AUDIT-20261019.md#L124-L127)明确记录选择性回传。检索 output 内 job 和签收记录只找到两份审阅目录。[远端](../../../../output/product-handbook/resolution/w572/zdiw/r9-state.log)与[本地](../../../../output/product-handbook/resolution/w572/zdiw/local-review.log) job.json 各自逐字一致，但两份本地目录均被原队列 make_receipt 拒绝，原因是 Missing execution evidence。远端原始证据见[计数](../../../../output/product-handbook/resolution/w572/zdiw/r9.log)。可归还 0 项，实际回收 0 字节，没有触碰失败现场、设备或旧证据。可用 11,199,088 KiB，距离原启动线还差 1,520,913 KiB。ZDIW 仍为 0/3，待容量自然恢复或另获准先完整回传两项再核对收尾。

### 09:36 补充授权后的实际归还

主控后续明确允许先完整回传上述两组成功任务，再核对收据并逐个归还。前段“0 项”为补充授权前的检查结果。[原验收](../../../BALL-MOVE-AUDIT-20261019.md#L35-L48)确认手机 38/38、平板 7/7。[11 月记录](../../../MAC-MINI-CLEANUP-20261115.md#L16)的保留限定在该轮。未发现继续复验、占用或 hold。原有本地快照包含归档去重链接，不可直接作为新版队列输入，逐件读取后 2,635 项内容 SHA 全部与清单相符。两端清单 SHA 相同。完整证据分别归档到本专项输出，不覆盖原 review。

|次序|完整收据含清单|预演与实际归还|归还后复查|
|---|---|---|---|
|r9-pad|[1,719 项](../../../../output/product-handbook/resolution/w572/zdiw/ball-move-20261019-r9-pad/cleanup-receipt.json)|[预演](../../../../output/product-handbook/resolution/w572/zdiw/ball-move-20261019-r9-pad-preview.json)与[执行](../../../../output/product-handbook/resolution/w572/zdiw/ball-move-20261019-r9-pad-apply.json)均为 build、source|[摘要一致](../../../../output/product-handbook/resolution/w572/zdiw/ball-move-20261019-r9-pad-after.log)，可用 12,535,452 KiB，低于开跑线|
|r9|[2,753 项](../../../../output/product-handbook/resolution/w572/zdiw/ball-move-20261019-r9/cleanup-receipt.json)|[预演](../../../../output/product-handbook/resolution/w572/zdiw/ball-move-20261019-r9-preview.json)为 build、source，[执行](../../../../output/product-handbook/resolution/w572/zdiw/ball-move-20261019-r9-apply.json)另自动归还失去最后引用的同源临时源码快照|[摘要一致](../../../../output/product-handbook/resolution/w572/zdiw/ball-move-20261019-r9-after.log)，可用 14,485,928 KiB，停止回收|

使用 fetch、逐文件校验、complete --defer-cleanup、指定 job 的 remote-cleanup 预演及 apply。第二份预演时最后引用尚未归还，快照栏为空，已先核对快照仅含 source、manifest.json 和[两组引用](../../../../output/product-handbook/resolution/w572/zdiw/r9-preflight.log)。两组远端 evidence、worker.log、job.json 和 reviews 均保留。未删除失败现场、历史证据或设备。本机空间紧张，管理器未签发票据，串行接收，每轮事前复测并保留 10 GB 以上余量，无本机构建。

以 13.814 GiB 可用空间提交[队列 1394](../../../../output/product-handbook/resolution/w572/zdiw/submit.log)。只用被冻结的 3 项及一处文件替换。
