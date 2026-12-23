# T01 · 首启跳过后游客个人信息 · 2026-12-21

**1397 的 9 个指定单测和 1 个 UI 用例均通过，无跳过。** [修前修后原图对照](../../../../output/product-handbook/tech12/guest/profile.html) · [五页和重开全部原图](../../../../output/product-handbook/tech12/guest/index.html) · [逐项结果](../../../../output/product-handbook/tech12/guest/cases.json) · [UI 操作和控件核对](../../../../output/product-handbook/tech12/guest/compare.log)

## 问题与结论

1396 的游客用例检查了引导、五页和重开，漏掉个人信息摘要。回查 1396 原图和控件树，同一路径下未选任何球种和球龄时已有「中八 · 球龄 不到 1 年」。两批在同一机型和系统上各用独立的游客首启环境。1397 点击 onboarding.skip 一次、firstRun.skip 四次、login.anonymous 一次。逐张核图，并以可访问性树复核标记，结果如下。

| 界面与动作 | 画面和控件结果 | 原始证据 |
|---|---|---|
| 1396 跳过后进入我的 | 个人信息行已有中八和球龄 | [原图](../../../../output/product-handbook/tech12/after/review-after/all/902D4B87-117D-4DC1-AEFC-50F138DC7E72.png) · [控件树](../../../../output/product-handbook/tech12/after/review-after/all/2F58D4F1-B674-4DCD-8298-4E64DED6477A.txt) |
| 1397 跳过后进入我的 | 个人信息行只读出「个人信息」，右侧空白 | [原图](../../../../output/product-handbook/tech12/guest/review-guest/all/7166EFE3-C0A3-4028-BA83-8FAE4700610F.png) · [控件树](../../../../output/product-handbook/tech12/guest/review-guest/all/5BBDDE46-8201-4110-AAF6-8321AFCADBEE.txt) |
| 进入个人信息 | 中八未高亮，不到 1 年未勾选，两个按钮均无 Selected | [原图](../../../../output/product-handbook/tech12/guest/review-guest/all/C16775B6-A512-49D2-80DF-84F659D1E6EF.png) · [控件树](../../../../output/product-handbook/tech12/guest/review-guest/all/B06DDC20-E90A-4C3C-8CA1-E3B62D442253.txt) |
| 仅点中八 | 中八高亮且有 Selected，球龄仍为空 | [原图](../../../../output/product-handbook/tech12/guest/review-guest/all/4396BCF5-5CCA-4686-88D0-7977FEB9CC57.png) · [控件树](../../../../output/product-handbook/tech12/guest/review-guest/all/FA34B790-BCFF-4DFE-919C-089AB93016C8.txt) |
| 再点不到 1 年 | 两项均有 Selected，高亮和勾选同时可见 | [原图](../../../../output/product-handbook/tech12/guest/review-guest/all/C6C84C73-2173-4C84-AE7D-FB18CDD75D58.png) · [控件树](../../../../output/product-handbook/tech12/guest/review-guest/all/DD7293C6-9E88-4105-9EEC-26895ADA27D7.txt) |
| 返回我的 | 个人信息行出现「中八 · 球龄 不到 1 年」 | [原图](../../../../output/product-handbook/tech12/guest/review-guest/all/454365B1-B2A0-40EA-BBED-6E396ACE559A.png) · [控件树](../../../../output/product-handbook/tech12/guest/review-guest/all/7EEE503E-31B6-479A-BC6B-2A19678B301F.txt) |
| 切换至训练并终止后重开 | 回到训练页，无引导跳过或游客入口 | [原图](../../../../output/product-handbook/tech12/guest/review-guest/all/CBF0DD88-AC1D-41B3-94DC-9FD3307AA468.png) · [控件树](../../../../output/product-handbook/tech12/guest/review-guest/all/32E2A098-50BC-4429-AEC0-EF1FED8629FB.txt) |

五页依次为训练、动作库、练习、记录和我的。重开后只检查回到训练，不以此证明重开个人信息页。单测另以新建 OwnerProfileStore 读取隔离偏好，确认主动选择可恢复，且只填球龄不会推断球种。其他单测覆盖空草稿、非法昵称原子性、未选字段、保留既有设置、默认玩法同步、模拟请求失败、旧资料迁移和身份隔离。

## 边界与签收

- Xcode 26.2，arm64 iPhone 16 模拟器，iOS 26.2 (23C54)，简中、竖屏。使用 firstRun.fixture、内存库、模拟普通游客，账户测试使用替身。未接触真机、真实账号、商店或生产服务。游客页头保留 8 号球图案，训练目标显示每周 3 天。本次仅判断球种和球龄的摘要与选中状态，不判断其他默认值。
- [快照](../../../../output/product-handbook/tech12/guest/manifest-guest.json) 7e1c82d558531ea391c14db3c301652505a752aa1cdda64b952be6fa33d22a58，基于 11:02 的工作区 5,238 项。相对 1396 的[工作区变化](../../../../output/product-handbook/tech12/guest/comparison-1396.json)为 OwnerProfileStore.swift、PersonalInfoView.swift、V53ProfilePreferencesTests.swift 和两个全书脚本。仅在隔离包中[追加游客 UI 测试](../../../../output/product-handbook/tech12/guest/V29W2aHistoryDetailUITests.swift.diff)。[结束时](../../../../output/product-handbook/tech12/guest/check-final.log)相对入包前工作区仅全书 engineering.py 更新。未改主项目和原两批证据。
- [原始执行日志](../../../../output/product-handbook/tech12/guest/remote-guest/evidence/tests.log) · [原始 xcresult](../../../../output/product-handbook/tech12/guest/remote-guest/evidence/tests.xcresult) · [签收单](../../../../output/product-handbook/tech12/guest/remote-guest/cleanup-receipt.json) · [独立校验](../../../../output/product-handbook/tech12/guest/receipt.log)。133 份文件含摘要清单，逐项复核 132 个摘要、10 个指定方法、10 组原图和控件树。[安装前与测试后](../../../../output/product-handbook/tech12/guest/bundle-fingerprints.jsonl) App 和扩展 2,940 项指纹一致。[临时设备已释放](../../../../output/product-handbook/tech12/guest/remote-guest/evidence/lease-after.json)，[队列已归还本批工作目录](../../../../output/product-handbook/tech12/guest/cleanup.log)，保留证据。本机空间警戒，未本机构建或额外清理。全书由主控统一维护。
