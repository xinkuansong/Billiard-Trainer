# Phone r5 原图与诊断证据复核

状态：**P36 未解决，继续阻断 A1a 视觉验收。** 候选第 2 轮第一人称的三张图均重现特写圆盘左下移，不能因两侧诊断同样失败或另外八个阶段相同而放行。本次没有生产修复；未修改主树或 d05 测试，仅交付 `/tmp` 中的 R6 测试诊断修订，后由主控统一集成、排队。

## 实际覆盖与冻结身份

- 使用当前会话模型，按已读 `57-ui-reviewer`、设计系统及球桌规范相关项复核特写可见性、遮挡、球/线内容、控件布局、相机背景与释放行为证据边界。
- 实际打开 before 27 张、after 27 张 PNG 原图；重新并排打开第 2 轮第一人称 sample0。逐项读取两侧共 18 个 timeline JSON。机器清单见 [UI-PHONE-R5-PAIRS.json](UI-PHONE-R5-PAIRS.json)，含每张图路径、SHA、尺寸、实际查看状态和每次采样的时间区间。54 张编码尺寸均为 1206×2622、EXIF orientation=8，按元数据呈现为 2622×1206 横屏。
- 两侧均为 iPhone 17 Pro / iOS Simulator 26.2 (23C54) / arm64；不同隔离模拟器 UUID 已留清单，不是用户真机。before snapshot `5086ade478d56c3e6aa739ff3537b10080873850b2ab3e8dd276daddeb083a80`；after snapshot `0b3ec871d769da0790649f88dcf829d88e02cbf0d8c2b7c33b1ed5318f3942aa`。
- 两侧冻结的 V52 测试 SHA 相同：`a2d68a47725b2700675f60419d4a61921349c3bfe3050205656c431b8f1d2a9c`。同一 fixture0、3 次新启动、2D→第三人称→第一人称、同一调方向手势与 5 秒 hold 协议。
- 两侧 summary 均为 **3 项：2 passed / 1 failed / 0 skipped**；两个菜单测试通过，P36 唯一失败原因是九阶段均不满足“至少两个完整、可见 HUD、按住窗口内样本”。本报告不对未逐张打开的菜单图片追加视觉结论，也不将 UI 测试时长或截图 FPS 当性能收益。

## P36 重现事实

坐标为 AX screen points，顺序为 `[x, y, width, height]`；三张采样内每阶段位置均保持稳定。

| 视角与轮次 | before | after | 结论 |
|---|---|---|---|
| 2D，三轮各 sample0/1 | HUD 不存在 | HUD 不存在 | 原图也没有圆盘，方向调整提示可见 |
| 2D，三轮各 sample2 | `[399.083333,78.75,128.5,128.5]` | 相同 | 原图圆盘出现，方向调整提示消失 |
| 第三人称，三轮全部 samples | `[326.416667,102.083333,128.5,128.5]` | 相同 | 位置、尺寸、内容和可见构图一致 |
| 第一人称，第 1/3 轮全部 samples | `[372.75,102.083333,128.5,128.5]` | 相同 | 位置、尺寸、内容和可见构图一致 |
| **第一人称，第 2 轮全部 samples** | `[372.75,102.083333,128.5,128.5]` | **`[326.416667,125.416667,128.5,128.5]`** | **向左 46.333333 pt、向下 23.333333 pt（约 139×70 px）** |

因此是 9 阶段中 8 阶段的 HUD 数组一致，27 对图中 24 对未见新增 HUD 几何差异，另 3 对构成同一重现事件。候选第 2 轮第一人称圆盘的球号、虚实线形态、尺寸和材质未见随位移改变；可见墙面海报、球桌、母球/目标球与控件构图亦未见对应平移。屏幕时间/FPS 及母球红点纹理朝向存在差别，未作为放行或性能依据。

代表原图：[before r2-first sample0](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r5-attachments/934FC0CA-CD6B-469D-AF23-47BCFF808A16.png) ／ [after r2-first sample0](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-after-r5-attachments/743A0519-73D8-4096-B3E9-EC8AB3296143.png)。该方向与 r2 原始 P36 图中的左下位移一致，形成新的独立复现证据；不能解释成仅一次旧截图偶然差异。

## 采样缺口与可读取的线索

两侧共 54 个 `table.scene.rawValue` 和 54 个 `dailyLayout.controlsProbe.rawValue` 都恰为 **512 字符**。54 个场景字符串均不是完整 JSON；controls 尾部也在字段中间截断。`dailyLayout.spaceProbe` 的 170 字符值完整。不能补右括号、忽略 parse 失败或把截断前缀当作完整输入等价证据。

2D 三轮在两侧都是前两张无 HUD、第三张有 HUD：before 第三张实际截图窗口依次为约 **3.557–3.778 / 3.593–3.798 / 3.584–3.797 秒**，after 为 **3.543–3.757 / 3.581–3.798 / 3.507–3.728 秒**（相对本阶段 gesture request）。这些是离散截图区间，不能据此给出真实首显时刻、延迟差或帧率结论。第三次完整顺序读取 before 至约 **5.115–5.119 秒**、after 至约 **5.050–5.116 秒**才结束，均超出原协议 4.5 秒结束界限。所以只修 scene 值读取，2D 仍不能满足两个有效样本。

两侧 3D 前两次完整顺序读取约在 2.36–2.49 秒与 3.90–4.04 秒结束，HUD 均存在；第三次约 5.44–5.57 秒结束，全部超出 4.5 秒界限，其中有的还晚于 gesture call return。旧记录保持 `late_missing_or_unverified`，不改判有效。

可读线索只缩小后续采集目标：第 2 轮第一人称两侧 controls 的**完整前缀字段**相同（除每次启动的 sequenceID），包括 `aimX=0.46416488`、`aimZ=-0.88574880`、`velocity=2.0`、`spinX/Y=0`、`showAimCloseup=true`、`stageHeight=342.056` 等；space 完整字符串也相同。对全部 27 对样本的前缀字段比较亦无其它不同，但截断尾部未知。候选移位阶段前缀里分别能读到完整 `verticalFOV=27.485248565673828`、`grabCount=0`、`temporaryTopDownActive=false`、`displayedCloth`/`displayedTable` 等；这些值与其他正常第一人称样本中可读字段一致。**异常阶段没有完整 camera、ball/projection 与 placement obstacles/previous 状态，仍不足以作因果归因。**

`CuePhys/Core/Geometry/AimCloseupPlacement.swift:534–583` 的 `protectedPlacement` 会保留仍合法的 previous（547 行），否则按实际焦点、障碍和候选搜索决定位置。此文件两侧 SHA 均为 `000a7568208522ed9d22b9d0f9f69d0d7066b2641e69105962cabf7772779ea0`。这是需查首次输入/生命周期的机制依据，不是已证明的“缓存导致偏移”；不据此修改产品。

## 已交付 R6 与下一步

仅测试修订已交主控：`/tmp/P36PhoneDiagnosticR6.swift`（SHA `9effcb4381107d6997f893fb4b85376a30f0e0b599936ae22975996bc959f248`）、`/tmp/P36PhoneDiagnosticR6.patch`（SHA `43313d174c1e0129e1a099d5b3022fa0f7d7cd18fbcab99221e99ecb8704885d`）。本代理只做 syntax parse，exit 0。改用已有同类消费者（`DailyAdaptivePanelUITests.swift:1978–1988`）使用的 `XCUIElement.value` 并记录读取区间、完整字数；完整读取是否成功仍待中央 R6 结果。保留 0.8/2.1/3.5 秒采样，新增 6.0/8.5 秒采样，固定 hold 12 秒、窗口 0.5…11.5 秒。完整 scene、unique/nonzero HUD、layout、至少两个有效样本、采集完成、释放消失断言均保留。**新诊断协议不等同原 3.5 秒截图；原 `testShotAlignedCloseupAcrossCameraModes` 逐字不变。**

主控已提交两侧相同 R6 快照。先检查完整值与窗口，再比较复现时的相机/投影/布局；若仍缺首次 placement 输入及生命周期，再设计最小 task-only 诊断。当前不批准 A1a 视觉等价，不放宽断言、删除 2D 或撤销样本要求。已停止本轮文件写入，等待后续明确派发。
