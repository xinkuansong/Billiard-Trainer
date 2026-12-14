# P36 球面朝向差异：只读预飞

2026-12-09；D05，同会话模型。仅核源码、冻结副本和既有证据，不修改生产、测试、探针或快照，不构建、不操作设备/远端。沿用 [Phone r6 配对审阅](UI-PHONE-R6-PAIRED.md) 的逐图事实：母球红点朝向有差异，P36 的 HUD 位移仍未决；本报告不撤销任何旧失败或视觉阻断。

**结论：现有 lifecycle-r2 已能记录球根节点的 presentation 世界矩阵，不能再概括为“完全没有球朝向信息”。但它没有显式球键、model/home 姿态、子几何/材质绑定，也没有与红点原图同步采集。应先消费这轮已有矩阵，只有无法可靠对应球或仍不能解释差异时，才补最小只读字段。源码确认 closeup0 实际恢复链会重新生成母球朝向；这只是已存在的输入机制，尚不是本次红点差异的实测归因。**

## 1. 已核源码事实

### 相同球位夹具不等于相同母球姿态

实际调用链（当前行号）：

1. `DailyClearanceController.start` 331–346 先安装 UI 夹具，再读取草稿；`closeup0` 668–684 写入 `.playing` 和六颗球的位置，774 保存。`makeDraft(seed: 52)` 并未把这个种子传给母球朝向生成器。
2. `restore` 442–446 → `loadDailyClearanceBoard` 21–24 → `PositionPlayViewModel.loadBoard` 1212–1249。外部载入的 `alreadyOnTable` 为 false，执行 `applyBoard(snapshot, cuePose: .reseat)`。
3. VM `applyBoard` 3857–3865 → `place` 1515–1523 → `AngleTrainingScene.showBall` 809–820 → `applyPosePolicy` 872–887。
4. 母球 `.reseat` 调用 `reseatCueBallHome` 867–870；`BallSpinIntegrator.randomOrientation()` 80–83 创建 `SystemRandomNumberGenerator`，63–77 生成单位四元数并存入本局 home。目标球在 `.home/.reseat` 下走 `resetPose`，而 `.unchanged` 对所有球提前返回。不能把“母球重新随机朝向”推广为“目标球号也随机”。
5. 回放另有 `BallSpinIntegrator.advance` 40–46、`captureBallPoses/restoreBallPoses` 830–844。姿态本来就是可恢复状态，不能为了 A/B 图一致而固定朝向或删除这条语义。

以上入口、pose policy、随机生成器在 c9a、冻结原版、冻结候选及当前源码相同。VM 文件因 A1a 变化，但 `loadBoard`、`place`、`applyBoard` 三段逐字对照相同。**源码没有提供本次每轮实际抽取的四元数，故不能说“已证明红点差异就是随机数”。**

### 模型、纹理与图内圆盘是不同层

- `TableModelLoader.loadTable` 130–147 返回球原型的独立节点，`instance` 175–178 克隆并复制可变 geometry/material 容器；资源字节和纹理 backing 可以共享。`extractBallNodes` 342–390 把 `_0/BaiQiu` 映射为 `cueBall`，清除提取 anchor 的 transform，再挂到带实际比例的新球根节点。它不证明所有下层几何变换都是单位矩阵；呈现朝向还取决于根和子节点链。
- `AngleTrainingScene.setupTable` 605–651 的普通/复用桌面两路均安装本次球节点并增强材质；复用桌面不等于复用上一局活球姿态。
- 母球红点来自模型 diffuse 内容：`MaterialFactory.applyCueBallBaseColor` 61–107 在原尺寸图像上调整中性底色，并保留源 `UIImage.scale/imageOrientation`，缓存变暖后的图像；112–127 从实际 diffuse 图片/本地归档 URL 字节区间读取。这里不写球姿态或 UV。归档目录确有 `textures/BaiQiu.png`，但本次未解析 USDC 材质绑定，也未读取运行时 diffuse URL，不能仅凭文件名断言实际绑定已验证。
- 号码球另走 `BallStickerAppearance.apply` 36–65，只处理 `PositionPlayBall.number` 有值的球，使用 `BallStickers/BallSticker_<style>_<number>.png`；`BallStickerUVFrames.json` 的 front/up 参与球号对应的球面 UV，缓存键包含模型、源几何、frame 与 `BallStickerUV.v2`，不共享活姿态。`BallStickerStyle.selected` 29–32 默认 modern，但实际偏好仍需运行态确认，不能由默认值代证。
- 瞄准特写圆盘中的球是 `BTAimCloseupHUD` 91–104、145–148 的 `BTFigureBall`，并非主桌球纹理的像素截取。本问题的主桌红点/号码朝向、圆盘内示意朝向、圆盘位置必须分开结论。
- R1b `MobileReferenceLighting` 相对 c9a 的完整 diff 仅增加每材质 `selectedClothAlbedo` 提交去重及 DEBUG 计数，shader 安装时强制重写；没有 node transform/orientation、贴图源或 UV 写入变更。A1a 的 VM diff 改的是完成预测派生的保存/复用及消费，未改上述摆球姿态链。**无直接姿态写入变更不等于已排除运行时顺序/呈现差异，也不替代实测。**

## 2. 冻结 lifecycle-r2 实际字段覆盖

实际读取两侧 `source/` 下的代码，不以诊断说明代替实现。冻结身份见 `output/performance-wave1-20261209/p36-lifecycle-r2-FREEZE.json`：before `28c8c2718fd3113777a9f474b0fe1fc97c636da3db8476c30fbfa43e3a2e69a7`，after `455571d5e40d0d58b34f11f90d818ddaae028fcb3e4ed60a0cbf8a870b579a9a`。

| 需要的事实 | 已有字段与真实边界 |
|---|---|
| 球根节点呈现朝向 | `AimCloseupCoords` 125–145 的 `projection.connected/revision.inputs.nodes[].presentationWorldTransformColumns`，完整四列。`NodeInput` 158–167 读取 `node.presentation.simdWorldTransform`，旋转、尺度、平移都在矩阵中；并非只有球心。 |
| 节点对应哪颗球 | 212–218 的列表为 pocket nodes → `allBallNodes.sorted(key)` → 可选 cueStick → 可选 ghost。输出仅 `ObjectIdentifier`、hidden、opacity、model position、bounds，没有 ballKey/name/type，也没有 pocket 数量。不可跨进程比较 ID 或盲认固定数组索引；只能在实际记录中，以唯一位置、可见性、边界和完整顺序互证，无法唯一对应就保留未知。 |
| model 与 presentation 是否不同 | 球只输出 model position，没有 model orientation/worldTransform，也没有 home；因此不能直接对照模型目标姿态与插值呈现姿态。 |
| 相机与投影 | `inputs.cameraPresentationWorldTransformColumns/existingProjectPointBasis`；placement 的 viewport 另有 model/presentation camera world matrix、projectionTransform、FOV、orthographicScale、near/far。已足以分析相机/投影这一维，但与球姿态、首次选位仍分列。 |
| 材质/球模型/子节点 | 没有运行时 diffuse 绑定、纹理 style/version、contentsTransform、UV source、geometry 子节点变换；归档文件 SHA 相同不能代替实际绑定记录。 |
| 采样时机 | observer connect 初始记录及 inputs 真变化后的 revision，保护每日视线时才包含 nodes；该读取在现有 `SCNTransaction.lock` 内。不是每一渲染帧，也不是与截图原子同步；placement 记录自己已注明矩阵是 solver 返回后的顺序读取。 |

`V52...testCloseupFixture0LifecycleNonvisualDiagnostics` 3355–3433：每侧三次新启动，按 2D→第三→第一人称，12 秒按住；动作中不做测试主动 AX/截图，松手且 sticky 消失后导出完整 trace。原有断言验证 sink/placement、无 overflow、序列前进，**没有“至少一个带有效球矩阵的 revision”断言**。即便该方法 Passed，也须实际查 nodes 是否存在、矩阵是否有限、能否唯一识别母球、时间是否属于目标 stage。此轮无原图，不能拿新一轮矩阵倒填 r6 原图缺失的姿态。

本次只读预飞未消费 lifecycle-r2 运行附件；不声明它已采到哪些四元数或已解释差异。Phone r6 的普通 scene probe `AngleSceneView` 2319–2334 确实只记录 ball position/投影/大小等，不能由位置相同推出红点朝向相同。

## 3. 最小后续与停止条件

**先用已排定 lifecycle-r2，无需先改探针或新增设备。** 对每次启动，保留 stage/seq/uptime/observer/viewport；从首次 connected 和相关 revision 核母球及可见目标球的呈现矩阵。坐标契约为 SceneKit X–Z 台面、Y 上，长度单位米；矩阵按代码四列保存，node position 是根节点相对父节点的坐标，不能直接混同 AX 窗口点。球位对应使用真实 `normalizedToScene` 的 Float 转换并保留精度，不用肉眼背景判断相机等价。

- 若存在可唯一映射的矩阵，先分别比较同一启动内三姿态、原版各启动、候选各启动、对应双侧；将平移、比例、旋转和 camera model/presentation 分开。必要的旋转分解须验证无剪切/负尺度，不能把矩阵任意元素或 Euler 跳变直接算成朝向差。若使用四元数对照，`q` 与 `-q` 表示同一旋转。
- 若母球呈现旋转确实不同，只能先写“本轮球面姿态输入不同，与既有 reseat 机制相容”；不能据此认定旧 r6 每张图的原因，也不能关闭与球面纹理不同层的 HUD 位置问题。目标球若旋转不同须独立追踪，不能用母球随机逻辑解释。
- 若现有数据无法唯一识别球，或旋转相同但红点/球号仍不同，才申请**任务隔离副本、双侧相同**的最小补证：在真实 loadBoard 完成后及目标第一人称有效观察时刻，记录 `ballKey + root ID + cue home + root model/presentation local/world transform`，并一次记录实际 geometry 子节点路径/变换、模型身份、球皮 style/纹理名、diffuse 内容类别/源身份、`diffuse.contentsTransform/mappingChannel/wrap`、UV 版本。不得每帧编码图片或重新算 UV/SHA；运行态 UIImage 的尺寸不能冒充内容身份。
- 仅在需要把数值与可见红点对应时，同一目标 stage 补一小组原图和采样时间区间。截图与节点读取顺序、间隔必须保留，不能声称严格同一 renderer frame。无需扩展全 App、全设备、全球皮矩阵，不强行设定 home 以制造相同画面。
- 如果姿态、相机、实际纹理/UV 及子节点链仍不能解释图像，继续保留未决；此时才定位材质/呈现链。不得先改生产、放宽对照条件或以“随机”结案。

TP23（圆盘几何与外部定位）、TP29（外观不改球位/姿态、实际资源身份）继承；TP35 的代码、原生图、交互证据分开记录。本报告是局部诊断预飞，其他 TP 不重新验收，也不以未测写为不适用。

## 4. 可回查源码身份

表中“相同”指 c9a Git 正文、lifecycle-r2 before/after 源副本、当前工作区四者逐字相同；基线为 `c9a35029451b7648a63532272dfed29173fceeea`。锚点使用上述正文行号，探针行号明确来自冻结副本。

| 文件 | SHA-256 / 对照 |
|---|---|
| `Core/Scene/AngleTrainingScene.swift` | `a179ae1acc3e3fc7acde119e72dccd10b5bf26301135d3ef49be0cae05dfee3d`，相同 |
| `Core/Physics/TrajectoryPlayback.swift` | `e59625d0cfd62b9a9be9266a8b1f47b4e74639c4259dbef78a4bd46a19421fee`，相同 |
| `Core/Scene/TableModelLoader.swift` | `3a2f04403d9540dd825c3c5b909ef0f905db4a6d18609d5475eabbddc4451739`，相同 |
| `Core/Scene/MaterialFactory.swift` | `7799a1147b58fa831f2ced3740491f37c9147b98b9a9634cf3d060a7ef97bd4f`，相同 |
| `Core/Scene/BallStickerAppearance.swift` | `8a05db73b1e8ae3039c7d8042e6b0c7533389f3a410bcc9a3c7d0ad21a28d8a2`，相同 |
| `Data/Services/BallStickerStyle.swift` | `6a0fbe82da733a325c2af19ab833c333924eca8a7f454ad10ec0125bf211ed72`，相同 |
| `Core/Scene/ModelAssetTrial.swift` | `3ba99bde92f9a02dd4d9749f55ca6b02e424f19d771f5c3f16ae38fcd52f86c8`，相同 |
| `Features/PositionPlay/ViewModels/DailyClearanceController.swift` | `f4faa45fb51d91f53706d25c5a06223017c9eadedddc21f3a0d53f2cad347c29`，相同 |
| `Features/PositionPlay/ViewModels/PositionPlayViewModel.swift` | before `eb2aebd5446d5dd7f6ff3a0415f34bd857b4603374bec92f82e96cb0f47417bc`；after/current `45f10ef4834e4221ba19fec49deb5cf7e73419611d53ca4d8601dee6000cb1d1`；上述三个入口片段相同 |
| `Core/Scene/MobileReferenceLighting.swift` | before `1eabe842ab0a1a0034d7c80e50dec9fb837734ef5e461a890792058ad53ee1ab`；after/current `49fe3110f9909741249e743e611819033dd05b4ab855286b4c902b26a3e11499`；已读完整 diff |
| `Core/Scene/AngleSceneView.swift` | `878e1bab35b8d3f12074ca70282a3b6f11e3bcd16d7199d3d557a82208214a5d`，相同 |
| 冻结 `Core/Geometry/AimCloseupCoords.swift` | 双侧 `dc63205cebcdf693a6d0465697c3ebc4f89608c76742cf2bcf779f9a60db43e3` |
| 冻结 `Core/Components/BTAimCloseupHUD.swift` | 双侧 `82c79ac6fe5f77db5be723b210558e10f43a54f0378c3efdfd23c42e656fd948` |
| 冻结 `Features/PositionPlay/Views/FreePlayView.swift` | 双侧 `cceb2ae91425d99577d5badbc8eb48e3864553e835493da097bccc00bb32bd0c` |
| 冻结 `CuePhysUITests/V52DailyClearanceUITests.swift` | 双侧 `e15b92cb5ac66c7e5f6e29fed5b747d205cda083ffc180aae65a2538cb51dd50` |

上表除 UITests 外均相对 `CuePhys/`。资源另核：`Resources/ModelTrial20261010_TaiQiuZhuo.usdz` 实体 119,558,458 字节，SHA `73e43df002f07637656b767fdc105033d10f0d764f6d91aa7a5276cf1c885fb6`，双侧与当前相同且匹配 c9a LFS pointer 的 oid/size；没有把 134 字节 pointer 的 SHA 当模型 SHA。`BallStickers/BallStickerUVFrames.json` SHA `f27177e947265d5b435a2af4e9ec0ba089f3d295e39dafd0dbdde4b2dd49fd1a`；抽查 `BallSticker_modern_1.png` SHA `84931071983220ab5b60f8412f07977c191346918fa7f39ae9c4677a907e8d5e`，四者相同。该抽查不冒称所有球皮或运行时绑定已核。

**交接状态：源码预飞完成；实际朝向/绑定归因待采样，P36 与 Pad P40 原未决维持。没有生产修复或新验证通过声明。**
