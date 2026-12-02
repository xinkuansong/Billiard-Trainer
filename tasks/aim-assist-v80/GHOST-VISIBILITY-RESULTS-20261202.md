# 3D 假想球提亮实施与验证

后续用户反馈与选择已由[D版较白修订](GHOST-WHITER-20261202.md)接续；下文为C版历史实施证据。

2026-12-02，北京时间。用户已授权实施，代码、B0–B3模拟器验证及图审完成；真机观感和用户验收待确认。

## 最终改动

共享 `GhostBallAppearance` 采用方案 C。基色由 `(0.90, 0.96, 1.0)` 调整为 `(0.98, 0.99, 1.0)`，阴影侧明度由 `0.20 + 0.67 * diffuse` 调整为 `0.32 + 0.55 * diffuse`，基础 alpha 由 0.43 调整为 0.50。保留边缘、高光、渐变接触阴影及现有深度合成。生产代码集中于 [AngleDynamicAssistOverlay.swift](../../CuePhys/Features/AngleTraining/ViewModels/AngleDynamicAssistOverlay.swift)。

同类低机位下 C 比 A/B 更容易辨认球面边界，4 号球与台布仍可透出，8 号球邻接下仍保留体积感。画面对比来自真实 SceneKit 原生渲染。球形及相机为固定诊断夹具，不是用户截图坐标的精确复刻。

## 合成校准与候选

原生 SCNRenderer 在黑底单球场景中输出三组已知颜色。`opaque-half` 与 `premult-half` 的中心 sRGB 值一致，约为 0.7844；`straight-half` 接近 1。由此确认当前管线使用预乘输出，现有 `RGB * alpha` 保留。数值含当前渲染及色彩转换，不能直接解释为屏幕亮度或透光率百分比。

[校准数值](../../output/ghost-visibility-20261202/baseline/calibration.txt) · [原始结果包](../../output/ghost-visibility-20261202/baseline/tests.xcresult) · [初始 A/B/C 对照](../../output/ghost-visibility-20261202/baseline/comparison.png)

初始比较包含 4、8、13 号球与低机位／第三人称／侧面，共 27 张。首张低机位 A 的个别非球体像素与后续帧有差异，因此该组不宣称全图域外零差。最终诊断补充预热后同条件对照，18组A→B/C比较的非零差异均在假想球投影框内，域外逐像素一致。原始轮次保留。

[最终原生对照](../../output/ghost-visibility-20261202/native-r5/comparison.png) · [像素范围核查](../../output/ghost-visibility-20261202/native-r5/pixel-audit.json)

## 构建与证据身份

工作副本由受管运行 `cd0effa939814a3a8af8e66d831a7d28` 创建。复制前后完整输入清单双重校验，生产候选只替换共享材质源文件。临时 XCTest 诊断追加在独占副本，未进入 App 源码及正式测试文件。

- [原始输入清单](../../output/local-test-runs/cd0effa939814a3a8af8e66d831a7d28/evidence/baseline-manifest.json)
- [候选源码哈希](../../output/ghost-visibility-20261202/standard-ui/source-sha256.json)
- [定向回归命令](../../output/ghost-visibility-20261202/regression/command.json)
- [定向回归实际结果](../../output/ghost-visibility-20261202/regression/summary.json)

冻结代码、工程及脚本已归档为[源码包](../../output/ghost-visibility-20261202/frozen-source-code.tar.gz)，[清单](../../output/ghost-visibility-20261202/frozen-source-code.json)含1640个文件及压缩包哈希；资源身份留在完整输入清单。

候选与原始输入的差异为一个生产文件及追加诊断的测试文件。后续附加诊断另以每轮 `source-sha256.json` 记录。最终[生产文件身份核对](../../output/ghost-visibility-20261202/production-identity.json)确认全部候选轮次和工作区该文件一致。其他会话同期修改的轨迹代码不在此冻结版本验收结论内。

## 验证结果

|轮次|设备／内容|实际结果|
|---|---|---|
|baseline|iPhone 17 Pro / iOS 26.3.1，透明合成及 A/B/C|2/2 通过，原生候选图已生成|
|regression|同设备，共享样式、物理首碰、几何、答题、空间、临时层与导出|34/34 通过，0 跳过|
|standard-ui|19 个功能页身份对应真实入口及设置、答题与模式动作|16/17 通过，三球转屏 AX 异常|
|standard-retry|相同源码复验三球，并补详情内嵌场景|2/2 通过|
|native-final|首轮附加诊断|4/7 通过，夹具失败保留|
|native-r5|有效求解、序列、空间、酒红台布、临时层及预热比较|7/8 通过，多球规划另行复验|
|native-r10|修正坐标域和类型转换后的多球规划有效态|1/1 通过；r5其余7项方法未变|
|compact-current-r3|SE3 / iOS26.3.1，样式／视图／重启|1/1 通过，启动完成后同源复验|
|compact-ios17|SE3 / iOS17.0，样式／视图／重启|1/1 通过|
|ipad|iPad Pro 11 M4 / iOS26.3.1，横竖屏 × 2D/3D|1/1 通过|

普通物理、求解、教学、答题及空间的已有资格门控分别按原有测试验证。菜单选择成功不能替代球体可见态图审，待算／无解、独立答题、下一题等隐藏态与有效参考态分别登记。

## 图审结论

- 固定4/8/13号球及低机位、第三人称、侧面候选比较：C版更易辨认暗侧和球面边缘，保持半透明层次；预热比较域外像素不变。
- 标准机15个真实UI可见态，加4个正式VM/控制器有效态补充，19身份均有球体图证。蛇彩、自定义球形、规划、教学序列、几何、角度允许辅助及空间状态分别核对。
- 酒红台布、管道叠加、正式2D及临时俯视均使用同一球体外观；空间离台时球体保留真实高度，参考圈和投影留在台呢。
- SE当前系统与iOS17的仅球／双开清楚可辨，关闭无残留；[四态原图联系表](../../output/ghost-visibility-20261202/review/compact-current.png)，[iOS17图审](../../output/ghost-visibility-20261202/review/compact-ios17.png)。

- iPad横竖屏、2D/3D四态均保持球体可见，双样式偏好不丢失；[原图联系表](../../output/ghost-visibility-20261202/review/ipad.png)。

## 本轮 TP 适用性

沿用 v80 完整页面盘点，局部复核本次影响项。

|条款|判定|本次证据与边界|
|---|---|---|
|TP19 设置|继承|三选项、默认 2D、按页偏好，现有单元与 UI 回归|
|TP22 线与辅助|按业务调整|共享立体球外观提亮，各页首碰／几何／空间身份继承|
|TP23 特写|继承|特写只支持平面圈，现有求解与显示回归|
|TP27 偏好隔离|继承|页面隔离、跨视图及重启恢复，单元及 UI 分别验证|
|TP29 场景与物理事实|继承|预测身份、首碰顺序与无命中行为，34项回归覆盖相关方法|
|TP30 入口与恢复|继承|按页面原入口与偏好恢复检查|
|TP35 验收门槛|继承|标准机逐页，紧凑机与平板定向验证|
|TP36 维护与回写|继承|原生截图、xcresult、源码清单、未验边界独立登记|

## 失败轮次与修正

- 标准 UI 首轮三球页在自动转屏时抛出 `Activation point invalid`，尚未操作假想球开关。同冻结源、同测试流程单独复验通过，未据此修改生产页面，原始失败结果保留。
- 补充诊断首轮使用了错误的自定义球实例键；规划夹具重载球形后未重选当前目标；规划夹具另有越界球位，后续已按正式转换增加边界和球间分离断言；空间夹具遗漏正式宿主设置 `scene.ghostBallStyle` 的步骤。分别按实际消费者修正，保持可见资格断言。失败夹具的空球图不作视觉通过证据。
- native-r2 已编译但 App 启动 Busy，0 项实际执行。native-r3/r4 被受管设备占用检查拒绝，0 项实际执行。随后按冻结副本现有生命周期管理器核对设备占用；真正的原生测试等待释放，不占设备的generic build-for-testing不阻塞。未调整占用护栏或操作其他任务设备。

- native-r6/r7/r8规划诊断失败、native-r9类型转换编译错误均保留，修正仅涉及诊断夹具。最终r10通过，未放宽首碰或完整预测要求，详见FL-320。
- compact-current与r2的test runner启动Busy，均未执行App测试方法（xcresult记Runner错误）；原件保留。设备清单为Shutdown，随后持租约执行bootstatus -b确认系统启动完成，再同源复验。

## 逐页可见态证据

15个身份有实际UI球体可见截图。P04/P06/P07/P10的真实入口与菜单已有UI动作证据，可见球体采用正式控制器／VM有效状态的SceneKit原生补充图，不冒充完整UI流程截图。P06检查连续三杆；P24同时核验落台与离台首碰。

|身份|页面|证据类型|原图|
|---|---|---|---|
|P01|每日清台|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/50159CB5-E347-4071-8DE1-43B92D9BBF53.png)|
|P02|分离角与走位|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/93692A63-CA75-4FCE-8C70-63D5FB8D393D.png)|
|P03|蛇彩|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/F8D0F5CE-12F8-461B-80D7-97E18E2966E9.png)|
|P04|多球练习（规划）|正式控制器有效态原生渲染|[PNG](../../output/ghost-visibility-20261202/native-r10/images/366FBF4D-6D9A-4C13-9B1B-A528A967D4ED.png)|
|P05|自定义球形练习|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/14840AF0-A908-428D-A67D-3464DD5BABBA.png)|
|P06|动作试练（序列）|实际UI入口＋正式VM有效态原生渲染|[PNG](../../output/ghost-visibility-20261202/native-r5/images/69ED8D2D-72C8-4159-8547-B00751DBB6A5.png)|
|P07|思路|实际UI入口＋正式VM有效态原生渲染|[PNG](../../output/ghost-visibility-20261202/native-r5/images/62F6153D-AE68-4C87-A867-92AC9D93024A.png)|
|P08|连续三杆|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/4F775FB9-C043-4E7C-B9C6-4AEBDB603227.png)|
|P09|翻袋|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/9D5F738A-2DF1-49FC-8A70-B4F43B696A9B.png)|
|P10|颗星解球|实际UI入口＋正式VM有效态原生渲染|[PNG](../../output/ghost-visibility-20261202/native-r5/images/9F23A011-9B1A-41F6-AA4B-B241113DD49D.png)|
|P11|角度与瞄准|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/56A3CBE3-9765-494A-9182-D6DBEA9232DC.png)|
|P12|分离角图集|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/4C3070B4-6635-4BC0-A000-FC1B1DE3EE38.png)|
|P13|加塞回弹图集|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/338C948B-A3FC-4C6A-B29D-9A8A00C33FC0.png)|
|P14|分离角练习|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/7D732B38-0E34-4CCC-BA32-EB682BDB75CB.png)|
|P15|两球练习|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/000D1EE9-C329-472C-A186-EEC32671771D.png)|
|P16|三球练习|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-retry/images/C81EE688-3981-4AC1-9A03-2600C52969AB.png)|
|P17|K球练习|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/70060360-8998-4614-B0B2-C3CCE8089190.png)|
|P18|角度答题允许辅助阶段|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/EC6D4E71-0D30-454F-B83B-6E4667B1910D.png)|
|P24|扎杆跳球自由桌|真实UI可见态|[PNG](../../output/ghost-visibility-20261202/standard-ui/images/B1037FEC-E447-4A52-9661-800F1A2E408C.png)|

未扩大覆盖至禁止辅助的考核、模板编辑或独立图解；角度独立答题和下一题隐藏态、详情内嵌及导出分别保留原合同。

## 工程门禁与资源收尾

`make -f scripts/Makefile verify-gate`通过，含文案与v47 UI基线门禁；生产变更仅共享球体材质，文档和夹具另列。[门禁日志](../../output/ghost-visibility-20261202/verify-gate-final.log)。

受管工作目录已实际回收，状态为reclaimed，文件系统可用空间实测增加约1.72GiB；[回收回执](../../output/ghost-visibility-20261202/work-cleanup-final.json)。原始xcresult、截图、日志、输入清单及冻结代码归档均保留。三个本轮DTServiceHub在测试结束后仍持有源码cwd，逐一核实可执行文件与独占目录后关闭，未操作其他任务进程；[记录](../../output/ghost-visibility-20261202/helper-cleanup.json)。核心模拟器释放测试租约并保留设备与数据。

## 用户体验边界

本轮模拟器原生验证不能替代实际手机屏幕上的观感确认。真机、用户对白度的最终认可及发布仍未完成。其他工作区改动保留，当前修改未提交。
