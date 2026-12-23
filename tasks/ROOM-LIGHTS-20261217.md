# 球房主灯与三套陈设 · 2026-12-17

[原方案](../output/room-refinement-20261217/lights/index.html) · [SceneKit 四面对照](../output/room-live-20261217/index.html) · [资源清单](../output/room-live-20261217/asset-manifest.json)

<a id="both-ends"></a>
## 三房两端的沙发和杆架 · 2026-12-22

[四面与近景对照](../output/room-opposite-1222/index.html) · [网格回读](../output/room-opposite-1222/check.log) · [iPad 启动核对](../output/room-opposite-1222/launch.log)

上次只更新了 +X 边几侧。三房的 −X 端仍有旧沙发 2,714 面和原杆架、球杆 1,808 面。本次替换这两组，沿用 +X 端对应材质和贴图坐标，反转三角形顶点顺序并变换法线。边几和屏幕仍只有一套。赛事、木质、东方每端沙发与杆架分别合计 12,072、14,196、11,412 面。三份显示外壳合计增加 1,624,215 字节，六张开关灯贴图、地板、反射源和四片灯均未动。

TP17、29、30、35 继承。用 Blender 4.5.6 运行本地工作目录 `output/room-opposite-1222` 中的 `pair.py` 和 `check.py`。按三角面差集确认新增面逐一对应原款，保留未引用顶点和 3.6 米层高。Mac SceneKit 三房两种灯态，四面及两端近景共 72 张前后图。边几侧、该侧近景及球柜面图像文件相同，入口一侧能看见更新的沙发侧面。真机 Debug 包签名、三份模型字节及六张贴图解码核对通过。已覆盖安装 iPad（A16）并启动每日清台，原偏好为 3D，进程路径与安装回执匹配。未采集真机画面、重测性能或重跑上一版的模拟器套件。

<a id="lounge-1221"></a>
## 三房设备版与平面四片灯 · 2026-12-21

[模拟器前后对照](../output/room-lounge-app-1221/index.html) · [四片灯接入记录](table-page-adaptation/ROOM-PENDANT-20261221.md) · [资源变更](../output/room-lounge-app-1221/production.log)

按选定稿更新沙发、抱枕、边几、台灯、杯碟、球杆与杆架。极简赛事的 iPad 展示每日清台 3D，温润木质的竖屏手机展示训练首页，当代东方的横屏手机展示走位求解。设备屏幕沿用选定稿截图，开关灯分别烘焙亮度，玻璃高光固定。与样稿相比，移动模型简化了细缝、接口和小倒角。球桌上方原有四片灯继续由共享场景按需挂载。

**TP29、TP30 继承。** 每房只换一份显示外壳与两张 2048 × 2048 周边贴图，合计增加 3,938,837 字节。每次仍使用当前房间与当前灯态。家具没有新增运行时节点、材质、纹理槽、屏幕刷新或实时灯光。地板与反射校准资产保持不变。保留花木、海报、三角架及其余墙面。[独立回读](../output/room-lounge-app-1221/verify-.log)逐三角面对照非替换区位置、法线与 UV，并检查贴图三像素边距。赛事、木质、东方的显示外壳分别由 33,689、35,096、34,654 面变为 42,234、45,806、46,834 面。

**TP17、TP35 继承。** 同一 iPhone 17 Pro 模拟器（iOS 26.3）用独立 Debug 包、固定镜头和每日清台渲染配置。两轮都带四片灯。[基线](../output/room-lounge-app-1221/sim-before/results.log)与[最终验证](../output/room-lounge-app-1221/sim-after/results.log)各 12 项通过，包括 9 项现有用例和 3 项仅在测试副本中追加的采样。首版只保留有面引用的顶点，赛事和木质房间高度读成 3.5956104 米，[首轮记录](../output/room-lounge-app-1221/sim-first/results.log)保留。修正后只移除旧家具独占的顶点，完整保留各房间原有未引用顶点，包括各 16 个顶高点。三房层高 3.6 米，测试断言不变。

[RGBA 对拍](../output/room-lounge-app-1221/comparison.log)中，赛事房固定俯视、旋转俯视、临时俯视及穿越灯高的照片完全相同。临时俯视下层透视、侧看和高机位有房间像素变化，台面中心样区无差异，退出临时俯视后恢复原侧看画面。三套房间主灯开关的 6 组球桌近景逐像素一致，环境各有变化。画廊取 7 个机位 × 3 款 × 2 灯态 × 2 版本，[模拟 DOM 验证](../output/room-lounge-app-1221/controls.log)覆盖 84 个路径、按住及松手、快捷键和切房。

[打包检查](../output/room-lounge-app-1221/bundle.log)通过，3 个模型与工作区逐字节一致，[6 张贴图](../output/room-lounge-app-1221/sim-after/pixels.log)解码一致。9 份文件在模拟器包内合计增加 5,730,461 字节。赛事房关灯，在同一进程内重复创建场景、切入透视、新建渲染器并生成第一张 960 × 614 离屏图，每版取首次之后的 12 次。总时长中位数从 284.51 变为 292.37 毫秒。首次分别为 5031.03 和 2084.73 毫秒，启动和缓存状态影响较大。数据不代表真机帧率或实际进场耗时。模拟器沿用台呢浮点过滤回退。真机首帧、连续切镜、后台恢复及全页面巡检未覆盖。

**离线复现。** 本地工作目录 `output/room-lounge-app-1221`。基线为 `before` 中九份花木版原件，母稿为 `../room-lounge-screens/<style>/<style>.blend`。用 Blender 4.5.6 后台运行 `mobile.py -- <style> 128 on off`，分别输出单网格 USDZ、遮罩与两套光照。使用独立 UV 区域过滤噪点，座垫和靠背以高密度母稿烘焙。再运行 `paint.swift`，参数为工作目录、房间名和 `on off`，由 `verify.py` 在 Blender 中重新打开核验。复现或回退必须成套匹配同名外壳与两张贴图，勿覆盖后续版本。

## 桌面设备与纸笔对照 · 2026-12-21（接入前样稿）

[交互预览](../output/room-lounge-screens/index.html) · [极简赛事](../output/room-lounge-screens/tournament/screen-on-tea.png) · [温润木质](../output/room-lounge-screens/walnut/screen-on-tea.png) · [当代东方](../output/room-lounge-screens/eastern/screen-on-tea.png) · [来源及复现](../output/room-lounge-screens/README.md)

在上一轮陈设样稿上仅替换纸笔。赛事用保护套倾斜支撑横屏 iPad，显示每日清台 3D。木质用竖屏手机显示训练首页，东方用横屏手机显示走位求解。屏幕使用项目原始截图，三套均保留杯碟、灯、沙发和杆架。主灯关闭时降低屏幕自发光，玻璃反射随视角变化。仅供离线审阅，未接入 App，未调整球桌上方灯具。

[图片核验](../output/room-lounge-screens/audit.log)覆盖三房、四机位、两个主灯状态和两套桌面，共 48 张。原生截图、上一版同机位对照与 37 份正式球房文件的哈希比对通过。[切换测试](../output/room-lounge-screens/controls.log)使用模拟 DOM，浏览器交互和真机未实测。

## 三套休息区同机位样稿 · 2026-12-21

[三房同机位对比](../output/room-lounge-trio/index.html) · [当代东方](../output/room-lounge-trio/eastern/new-on-wall.png) · [极简赛事](../output/room-lounge-trio/tournament/new-on-wall.png) · [温润木质](../output/room-lounge-trio/walnut/new-on-wall.png)

温润木质沿用已选的 B 浅拉扣沙发、B 窄边木架和 1 号亚麻灯。新增两套待审样稿。东方用双宽坐垫、弧形实木扶手、青瓷台灯和微翘木横梁。赛事用三座深灰皮面、金属底架、短臂台灯和窄边钢架。仅休息区陈设，未涉及球桌上方灯具、App 接入或设备性能验收。

离线样稿存放在 `output/room-lounge-trio`。用 `shell.py` 分离场景副本中的旧家具，`review.swift` 通过 macOS SceneKit 生成原版和底图，沿用原墙地阴影。`studio.py` 复用木质样稿的软包和球杆细节，在 Blender 4.5.6 Cycles Metal 下以 40 采样上限渲染东方与赛事，保留可编辑模型。每房含整墙、沙发、台灯、杆架、握把五个机位，双灯态和前后对照。[60 张文件核验](../output/room-lounge-trio/audit.log)与[预览脚本事件测试](../output/room-lounge-trio/controls.log)通过。37 份 TrainingRoom 原文件哈希未变，网页使用模拟 DOM 验证，未做浏览器实测。

## 温润木质休息区独立样板 · 2026-12-21

**杆架选 B 窄边木架，台灯选 1 号亚麻罩。** 固定 B 版沙发，三款杆架各配三盏台灯。[九种搭配](../output/room-walnut-joinery/index.html) · [木质选定搭配](../output/room-walnut-joinery/opal_linen-on-wall.png) · [核验记录](../output/room-walnut-joinery/audit.log)。在场景副本中另移除旧杆架与球杆 1,808 面，保留 26,876 面。SceneKit 底图沿用原有墙地阴影，Blender Cycles 离线渲染新陈设。两种主灯状态共 18 张整墙、24 张局部与 10 张上一稿对照，尺寸、文件完整性和 11 份正式资源哈希已核对。网页脚本语法通过，交互未实测，未接入 App 或验收真机。

**沙发方向选 B 浅拉扣。** 保留写实稿的空房底图、机位、灯光和边几组，重做软包轮廓、压痕、滚边、皮纹和抱枕。[三稿同机位对照](../output/room-walnut-upholstery/index.html) · [A 素面缝线](../output/room-walnut-upholstery/plain-on-seat.png) · [B 同色浅拉扣](../output/room-walnut-upholstery/pull-on-seat.png) · [B 关灯远景](../output/room-walnut-upholstery/pull-off-room.png)。四机位、两种主灯，含上一稿 24 张，文件及尺寸核对通过。每版靠垫下沿抽查 27 处，建模接触估值 −1.6 至 +0.1 mm。网页脚本语法通过，交互未实测。

本地 `output/room-walnut-upholstery/natural.py` 是最终生成脚本，Blender 4.5.6 Cycles Metal 后台运行，参数 `-- 56 plain on-sofa on-seat off-seat on-room off-room off-sofa on-wall off-wall`，另一版将 plain 改为 pull。复用前两稿的基础轮廓和空房图，保留两份 blend。11 份正式木质资源哈希一致。本次仅离线审图，未更新 App 的模型或光照贴图。

**写实稿待审。** 上一稿亮边过重，用户反馈偏卡通。[现版、上一稿与写实稿](../output/room-walnut-natural/index.html)沿用五机位和双灯态。用 SceneKit 装载换花后移出该组家具的外壳和原始地面作底，Blender Cycles 金属加速渲染新软包、布枕、胡桃木、茶具与台灯，48 采样上限。皮面使用几何压痕与同色线迹，金属、玻璃和织物按各自材质反光。文件在 `output/room-walnut-natural`，`natural.py` 复用上一稿 `atelier.py` 的尺寸和车削轮廓。[全景](../output/room-walnut-natural/natural-on-room.png) · [近景](../output/room-walnut-natural/natural-on-sofa.png) · [台灯](../output/room-walnut-natural/natural-off-tea.png)。此稿仅为离线视觉目标，未烘焙到移动模型、未接入或实机验收。下方模型面数和回读结果仅属于上一稿。

[三档同机位对比](../output/room-walnut-fine/index.html) · [开灯](../output/room-walnut-fine/mobile-on-seat.png) · [关灯](../output/room-walnut-fine/mobile-off-seat.png) · [回读记录](../output/room-walnut-fine/verify.log)

仅供审阅。以换花后的工作区为底，按独立连通部件取出木质休息区 6,412 面。另置带滚边皮沙发、墨绿靠枕、边几、绿罩灯、瓷杯和练习笔记。保留外壳全部原始顶点及其余 28,684 面的位置、法线与 UV。原地板阴影、花木、海报、球桌和反射资源未改。开工前后 11 份木质相关资源 SHA-256 一致。

本地工作目录 `output/room-walnut-fine`。Blender 4.5.6 后台运行 `atelier.py`，调用 `shell.py` 和由 `shade.cpp` 编译的 `shade.dylib` 离线计算表面遮蔽、光照及材质，保存 `walnut.blend`。母版 55,896 面、2048²，手机候选 20,136 面、1024²，各有开关灯贴图。手机候选比现版多 13,724 面、一个独立网格和材质。USDZ 由 `verify.py` 回读，首轮笔记封面一处极小收口重合已修正。以 `review.swift` 在 macOS SceneKit 装载，五机位两灯态共 30 张图。网页脚本语法和文件尺寸已查，内置浏览器限制本地文件访问，交互未测。未接入 App，待审图及后续设备成本核验。

## 入口花木 · 2026-12-21

三种球房沿用第三版方案。入口的花盆、六根主枝与 66 根侧枝留在原位。叶片由 330 片改为 406 片，调整弯曲和朝向，在 9 处枝梢添 21 朵暖白花。花叶随主灯变暗。设置预览和训练场景沿用同一套显示资源。海报、球桌、地板和反射校准资源不变。

- [导出与回读记录](../output/room-plant-1221/check.log) · [近景](../output/room-plant-1221/shots/tournament-on-detail.png) · [开灯](../output/room-plant-1221/shots/tournament-on-wide.png) · [关灯](../output/room-plant-1221/shots/tournament-off-wide.png)
- 本地工作目录为 `output/room-plant-1221`。重建时使用本页三角架下移后的九份原件（`before` 与 `before.sha256`），保留 `preview.py` 的枝梢排序与随机种子。用 Blender 4.5.6 后台运行 `export.py`，再从项目根目录运行 `xcrun swift output/room-plant-1221/paint.swift output/room-plant-1221`。另开 Blender 进程运行 `verify.py`，通过后成套取 `after` 中三个 shell 和六张带 on/off 的 perimeter 图。恢复旧版也须成套恢复这九份文件。
- 每套仍为一个外壳网格。花叶正反两面共 12,684 个三角面，替换原叶片的 1,320 面，赛事、木质、东方外壳现为 33,689、35,096、34,654 面。九份源资源合计增加 2,193,333 字节。保留部分逐面核对位置、法线和 UV。每款在原 2048² 贴图空白处使用十个色带，六图分配区外像素差异均为零。未增加实时灯光、材质或贴图数量。真机性能未测。

- iPhone 17 Pro 模拟器（iOS 26.2）[初测](../output/room-plant-1221/results/evidence/tests.log)共 4 项，画面、灯光切换、反射通过。房间尺寸一项有两处失败。首版只保留面引用的顶点，导致赛事和木质房间的顶点表高度从 3.6 米缩到 3.5956104 米。原始未被面引用的顶点也参与 SceneKit 尺寸计算。[修正后](../output/room-plant-1221/height-final.log)只移除旧叶片独占顶点，完整保留原房间三轴极值。与首版逐个三角面核对位置、法线和 UV，全部一致。新增截图测试只在隔离副本运行。

- [修正版复测](../output/room-plant-1221/original-results/evidence/test-summary.json)仅三份 shell 改变，尺寸与画面 2/2 通过，沿用初测的灯光和反射结果。Debug 模拟器包的三个模型与工作区字节一致，六张贴图[解码差异](../output/room-plant-1221/pixels-final.log)均为零。训练场景的三款开关灯各拍近景和全景，修正前后 12 张 PNG 逐张一致。未在真机安装或采样。

| 模拟器训练场景 | 开灯 | 关灯 |
|---|---|---|
| 极简赛事 | [全景](../output/room-plant-1221/ios-final/tournament-on-wide.png) · [近景](../output/room-plant-1221/ios-final/tournament-on-detail.png) | [全景](../output/room-plant-1221/ios-final/tournament-off-wide.png) · [近景](../output/room-plant-1221/ios-final/tournament-off-detail.png) |
| 温润木质 | [全景](../output/room-plant-1221/ios-final/walnut-on-wide.png) · [近景](../output/room-plant-1221/ios-final/walnut-on-detail.png) | [全景](../output/room-plant-1221/ios-final/walnut-off-wide.png) · [近景](../output/room-plant-1221/ios-final/walnut-off-detail.png) |
| 当代东方 | [全景](../output/room-plant-1221/ios-final/eastern-on-wide.png) · [近景](../output/room-plant-1221/ios-final/eastern-on-detail.png) | [全景](../output/room-plant-1221/ios-final/eastern-off-wide.png) · [近景](../output/room-plant-1221/ios-final/eastern-off-detail.png) |

## 接入范围

- 设置 → 球房与装备 → 球房风格，现有预览下方增加主灯分段选择。沿用现有滚动容器、640 pt 最大内容宽度及随宽度变化的预览。提示换行，开灯、关灯均可直接点选。仅球房概览改为朝向练习角，训练相机和球桌、台呢预览机位保持原样。
- 独立偏好 `roomMainLight.v1` 取 `on` 或 `off`。未设置或非法值回到开灯，保留原来的明亮入口。三种风格共用这一项，本机保存。既有房间、球桌、台呢、球杆、语言等偏好键不变。
- 保留 8 × 6 × 3.6 m 房间、地毯纹理、八幅动态海报与多语言标题。落款和细线印在纸面纹理上。入口墙、练习角、球柜墙与休息区沿用确认方案。练习角保留笔记、铅笔和茶杯，东方用褶罩灯和圆几，木质用绿罩灯和双层几，赛事用线灯和方几。关灯时仍有壁灯、画灯和台灯。
- 只切换场景里的房间。墙面和地面用烘焙贴图，海报与顶面同步调整明度。保持 `.constant`，没有新增实时灯光、阴影、逐帧计算或相机曝光改动。2D 独立的屏幕地毯、击球物理与教学图保持原行为。
- 设置和训练场景共享当前解码贴图，逐场景隔离材质。复用原房间节点、几何、球、台、相机和当前反射。主灯不参与反射缓存键。原房间模型和原亮度贴图只参与反射生成。冷缓存时需额外读取原模型和两张原贴图，异步入口在反射队列完成，原同步入口仍同步。未测真机首次进入的耗时、内存及发热。

## 新球房与蓝皮头封面接入 · 12 月 17 日晚

用户确认后，23:30 已用当前工作区 Debug 包覆盖安装至 iPhone 16 Pro Max 模拟器，沿用 com.youbilliards.cuephys。构建成功，安装前匹配 2/87，安装后匹配 87/87，主程序和资源目录哈希均与构建包相同。首次脚本在安装后因数据容器路径变化退出。复查原有数据库与偏好文件时间均早于安装，未逐条核验训练记录。已在 DeviceHub 打开训练首页，未装真机。[现场截图](../output/room-final-1217/install/training.png) · [安装核对](../output/room-final-1217/install/installed.json) · [构建日志](../output/local-test-runs/7565c2b7d84f4209aa10cec8ba76bbcd/evidence/build.log)

[新旧对比、原生组件和实页](../output/room-final-1217/index.html) · [85 张替换和回退清单](../output/room-final-1217/replacement-manifest.json) · [场景参数](../output/room-final-1217/scenes.json) · [引导参数](../output/room-final-1217/intro-final.json) · [资源包核验](../output/room-final-1217/compiled.json)

- 本节覆盖下文试拍阶段的待选状态。按[封面 v12](cover-redesign-20261207/PLAN-v12.md) 与[本周训练 A 版](cover-redesign-20261207/PLAN-v15.md)复拍。12 张课程主图、12 张计划详情横图、44 张练习图、12 张模板、1 张本周训练与登录共用图、4 张引导图写入资源目录。假想球练习和跳球练习无相关可见变化，保留原文件。35 张露杆封面均重新拍摄。三套球房的 8 幅挂画引用更新后的共享底图，落款、文案与画框不变。
- 83 组场景各有同机位基线、原生海报及校验记录。采用新版极简赛事开灯场景、墨龙杆与蓝皮头。原生离线海报只在采集实例中压暗球房至 0.18，沿用浓郁深绿 B 台呢、原生球材质配方。取消原先几张的前景虚焦。保持球位、球号朝向、几何、UV 和贴图绑定，复核 285 个球体局部。没有对截图调色或重绘。生产 App 的场景、灯光、相机与物理不变。
- 详情页海报实际高 128 点。原 280 点设计的顶对齐在宽屏会裁球。保留独立 3∶1 原图及页面尺寸，按固定球位和观察点调整 12 张横图的镜头俯仰与视角。BTAtmosphereLayer 仅为专用计划横图居中取景，窄版主图、其他顶对齐和列表行为不变。初次居中后额外检查 1376 点宽度，发现球缘贴边，再给 9 张留出余量。
- 旧引导图缺少完整参数，按原构图近似重建。瞄准按 30° 摆位，走位、加塞、清台 3D 按引擎事件检查目标入袋且母球不落袋。加塞收窄视角以避开边缘截断的台呢标识。保留分离角和清台 2D，训练计划页复用两张新课程主图。原有教学数据、轨迹算法与登录逻辑未改。
- 在隔离测试包复用原来的拍摄和检查流程。iPhone 16 Pro Max 模拟器复核 24 张训练与练习实页、6 个引导组件、三种球房开灯状态各 8 幅挂画。详情组件按 390、744、1133、1376 点各检查浅色和深色。手机及 13 英寸 iPad 横竖两向另查本周训练和登录页共 30 张，含前后、早晨、夜间和大字样例。沿用未受后续横图调整影响的练习、挂画、引导与登录报告。87 张资源与编译包独立对照。详见[检查记录](../output/room-final-1217/verified.json)和[可视余量](../output/room-final-1217/safe.json)。
- 测试过程保留首轮失败记录。iPhone 17 Pro 和 11 英寸 iPad 测试服务连接失败，改用上述设备。旧登录断言要求始终显示微信入口，已在隔离测试中按是否安装分别检查，未测试真实授权。早期引导轨迹检查把袋内下落位置误作入袋点，改查引擎入袋事件并让线止于台面。未安装至真机、未替换模拟器原包、未验证真机效果或性能。原图与离线采集脚本存于 output/room-final-1217。

## 球房和杆头封面试拍 · 12 月 17 日晚

[新旧图与挂墙对照](../output/room-covers-1217/index.html) · [逐张记录](../output/room-covers-1217/audit.json) · [杆头材质定稿](cue-finish-20261215/RESULTS.md)

- 正式封面仍为 12 月 7 日版本。82 张中有 35 张露杆，其中 17 张以桌面为主、8 张主要露墙面、10 张能看到旧陈设。与先前 30 张可见陈设的封面去重，共有 55 张优先复核。其余仍需留意新陈设进入旧空墙取景的情况。
- 在独立包的 iPhone 16 Pro Max 模拟器用 SceneKit 离线试拍 9 张课程及练习图、1 张本周训练与登录共用图。沿用原球位、球杆方向、机位和深绿台呢，使用新版极简赛事球房和墨龙杆。瞄准方法、凭感觉瞄准、旋转与加塞沿用旧景深参数时前景发虚，另拍关闭景深版本供评审。对比页前三张球房样图可切换灯光。未修改 App 实时光照和偏好。
- 8 幅海报中，原先的 4 幅陈设图加上翻袋、颗星解球，合计试拍 6 幅。在极简赛事球房固定开灯机位、文案与落款，只替换画面。另两套球房共用底图，本轮没有逐套复拍。
- 引导页用角袋坐标和球半径按 30° 重摆瞄准图，依照现用裁切范围展示。旧截图没有对应场景参数，构图是近似复现。试拍调整标注大小和间距，仅在隔离快照内生效。正式资源未替换，待选定方向再统一处理其余插图、封面与引用。

## 引导页课程封面与球房换景排查 · 12 月 17 日晚

[课程对照、引导插图、海报和 82 张封面](../output/room-audit-1217/index.html) · [改前](../output/room-audit-1217/before.png) · [改后](../output/room-audit-1217/after.png) · [安装资源检查](../output/room-audit-1217/installed-assets.log)

- 已替换引导「训练计划与记录」里固定在旧截图中的基本功、准度Ⅰ·近中台。移出 IntroPlan，IntroArtwork 改用 BTContentGridCard 和 BTPlanCover，摘要从对应内置课程读取。课程示意与相邻日程、成绩示例保持简中，整页引导语言、图注、辅助说明及布局未改。保留 370 宽插画画布、顶部外伸量和原滚动区。
- 完整 Debug 构建通过，iPhone 16 Pro Max 模拟器以引导预览进入第 6 页，核对两张图、课程标题及各 3 阶段 9 课。1320 × 2868 截图差异仅在 x 59–1194、y 886–1468。未重测小屏、真机和完整首次启动流程。构建临时目录已清退，原图、审核页和安装核验记录保留。
- 现行 70 张主封面及 12 张横版与 12 月 7 日 B 版校验一致，本周训练和登录共用 A 版。仍能看到旧房间的图暂未重拍。优先看引导的瞄准、走位、清台 3D 和共用的 trainingWeekly，再看墙上所用瞄准方法、凭感觉瞄准、旋转与加塞、打一走二想三等底图。换图时保持同一套球位、镜头、台呢及教学线，先看示例。74 张动作缩略图与 704 张精讲图缩略总览为俯视球桌。商店仅查看本地截图存档，未操作后台。

## 三角球架挂高 · 12 月 17 日

[调整前后对比](../output/room-rack-1217/index.html) · [模型回读](../output/room-rack-1217/mesh.log) · [贴图差异](../output/room-rack-1217/pack.log)

- 三款房间的三角架、挂钩和端帽一起下移 0.25 m，挂钩中心离地 1.569 m，球架底边离地 1.3375 m。保持横向位置和尺寸，挂钟、球柜、备用球及其他物件不动。反射模型、地板、台上球与球桌均沿用原资源。
- 生成资料放在 `output/room-rack-1217`。以备用球关灯修订后的 `before` 为基线。Blender 4.5.6 运行 `shift.py` 更新三套外壳网格，独立进程执行 `verify_mesh.py`，确认每套只移动 112 个顶点，对应 204 个三角面，索引、法线和 UV 未变。
- 复用主灯初版的三份 UV 缓存，`src/bake.py` 在网格三角化后平移同一组顶点。用 `SAMPLES=64 bash output/room-rack-1217/bake.sh tournament eastern walnut` 烘焙六张灯光图。用 `pack.swift` 按三角架和附近墙面的 UV 范围写入新贴图，覆盖旧阴影。分配区域外像素变化均为零。源文件及结果摘要在 `source.sha256` 与 `final.sha256`。
- Debug 构建与安装包校验通过。三套房间都检查了开关灯的 SceneKit 同机位近景，iPhone 16 Pro Max 模拟器另在自由击球 3D 核对极简赛事的[开灯](../output/room-rack-1217/app-on.png)及[关灯](../output/room-rack-1217/app-off.png)。[安装后六张贴图](../output/room-rack-1217/installed-pixels.log)的像素与源文件一致。保留关灯现场，临时构建已回收。这次只改静态资源，未测真机性能。

## 关灯时的球柜反光 · 12 月 17 日

[三套球房主灯同机位对照](../output/room-night-1217/lights.html) · [离屏图采样](../output/room-night-1217/readings.log) · [图集核查](../output/room-night-1217/validate.log)

- 只更新 `{tournament,walnut,eastern}_off_perimeter.png`，取消球柜备用球上方的条形灯反射，改用微弱的暖色侧光与环境光。没有调整主灯开档、球台、台上球、曝光、地面、模型或反射输入，没有新增渲染步骤。
- 上一版备用球采用相同的明暗和高光分布，仅整体乘不同系数。关灯时在 16 颗球中心各取半径 20 像素的圆形样区，对 1320 × 240 SceneKit 同机位截图的 RGB 编码值按 0.2126、0.7152、0.0722 加权。极简赛事开灯 116.16，关灯由 83.75 降为 42.14。温润木质和当代东方开灯 111.68，关灯均由 80.40 降为 45.28。数值描述截图，不代表照度实测。
- 在下方所述球柜模型合并和球面贴图生成后，从本次 `output/room-night-1217/before` 读取关灯图，用同一组 32 个半球纹理位置和 `resin.swift` 生成关灯贴图。Blender 4.5.6 运行 `validate.py` 核对模型 UV，三张图中分配区外变动像素均为 0。30 个房间 PNG 和 USDZ 的改动前后摘要在 `source.sha256` 与 `final.sha256`。本次未测真机性能。
- Debug 构建通过，iPhone 16 Pro Max 模拟器已安装。三套开关灯合计六张贴图[安装后像素核对](../output/room-night-1217/installed-pixels.log)均一致。自由击球 3D 极简赛事分别按启动参数进入[开灯](../output/room-night-1217/app-on.png)和[关灯](../output/room-night-1217/app-off.png)，保留关灯球柜视角。未重测设置页切换。

## 球柜备用球与落款修订 · 12 月 17 日下午

[三套球房同机位对比](../output/room-detail-1217/index.html) · [模拟器球柜](../output/room-detail-1217/app-tray.png) · [模拟器海报](../output/room-detail-1217/app-posters.png)

- 初版自动减面后，球柜上的球出现尖角，号码贴片也在合并时被过滤。保留 16 个球心、直径 57.15 mm 和 68 mm 间距，每球改为闭合的 128 三角形球体，正面轮廓用 24 段。把 1–15 号、花色及高光烘进已有 2048² 图集的空白区。三款外壳依次为赛事 22,325、木质 23,732、东方 23,290 个三角形，各少 102 个。保持每款一个房间外壳网格。地板、台面和反射用旧模型及贴图均未修改。
- 两种纸张均按右下角留白定位，Logo 在上，CuePhys 在下。简中、繁中和英文离屏样例见 `output/room-detail-1217/{shots,zh-Hant,en}`。训练封面原图和海报内容未修改。
- 重建资料位于 `output/room-detail-1217`。用 Blender 4.5.6 内置 USD 执行 `balls.py -- before after`，再编译运行 `resin.swift`（参数为资料目录）。源资产为 `before` 下保留的初版，SHA 见 `before.sha256`。重新导出初版时仍须执行此步骤。独立 Blender 进程运行 `check_assets.py` 回读三套模型，核对球径、法线、非球面顶点和 UV，六张图分配区域外的像素差异均为零。最终清单见 `final.sha256`。
- 当前完整 Debug App 构建和安装校验通过。iPhone 16 Pro Max / iOS 26.3.1 模拟器的每日清台已结算，保留原成绩，通过自由击球 3D 转镜核对极简赛事关灯的球柜和两类海报。临时构建已回收，现场保留。下文的 11 项测试和性能数据对应修订之前，未复跑真机性能。

## 主灯初版可复核证据

本轮输出位于 `output/room-live-20261217/`。Blender 4.5.6 从 `output/room-refinement-20261217/lights/render.py` 和同级研究目录复建，按 `SAMPLES=64 bash output/room-live-20261217/final.sh eastern walnut tournament` 导出到 `final/`。同一款的开关灯共用几何与 UV，烘焙前检查顶点及面索引摘要。实景球台只作为离线遮挡物，不打包示意球台或灯光。运行 `audit.py` 检查 15 个新增文件、15 个保留文件、尺寸及目标包。新增文件源目录共 17.77 MiB，当前模拟器 Debug 包内共 19.59 MiB，未推算商店下载量。

| 房间 | 墙面及陈设三角形，原 → 新 | 旧版 | 开灯 | 关灯 |
| --- | ---: | ---: | ---: | ---: |
| 极简赛事 | 25,800 → 22,427 | 0.215 / 0.680 | 0.193 / 0.668 | 0.195 / 0.620 |
| 温润木质 | 22,040 → 23,834 | 0.283 / 0.759 | 0.267 / 0.730 | 0.265 / 0.735 |
| 当代东方 | 29,936 → 23,392 | 0.147 / 0.408 | 0.124 / 0.473 | 0.124 / 0.378 |

表中耗时为 GPU 中位数 / P95，单位 ms。Apple M5 Pro，SceneKit + Metal，1536 × 960，4× MSAA。每种状态 3 次 × 9 轮 × 48 个视角，交错顺序，同状态 1,296 个热帧，包含房间、地毯着色、顶面和海报。使用 AppKit 适配 UIKit 绘图，旧版使用本次修改前的工作区源码和资源。没有球桌、交互或 iPhone 屏幕呈现。原始记录见 `whole-*.txt`、`whole-stats.txt` 和 `full.swift`。单独测外壳与地面见 `stats.txt`。中位数未见增加，东方开灯的 P95 增加 0.065 ms。不能由此认定真机帧率不变。

反射对照见 `compare.sh` 和 `probe-final.log`。保留旧探针复制材质的行为，原版 SCNText 复制后没有字形，反射场景不新增字形或落款。独立重建地面材质，避免显示场景切图后采样状态变化。用 Mac SceneKit 在球心高度 0.828575 m 对旧版、开灯和关灯进行六向 128² 抓取，三款两档相对原版的 36 个方向图逐字节一致。此处只比房间输入，不含球桌本体。

## iOS 验证

[iOS 双档对照](../output/room-live-20261217/app-rooms.png) · [实际设置页](../output/room-live-20261217/final-images/room-main-light-off.png) · [近景校验值](../output/room-live-20261217/table-hashes.txt)

本机 arm64 模拟器 build-for-testing 和资源包检查通过。复编期间遇到磁盘写满及另一项相机测试同期更新，清理本任务编译缓存并待依赖齐备后已重建通过。未改其他任务源码。远端 iPhone 17 Pro、iOS 26.2 受管队列按冻结快照验收。

- 首轮 `room-lights-1217-final`，快照 `6a52357c472f`，11 项中 10 通过，1 失败，0 跳过。通过项覆盖偏好恢复和异常值、风格切换与重启、几何边界、顶面、缓存隔离、海报语言与四面朝向、异步反射及球形隔离。三套球房都绕过缓存重新生成开关灯反射，半精度纹理、漫反射系数和地面辐射一致。
- 首轮近景对比失败。检查原图可见球在画面中的位置改变。用 `roll.swift` 复现，单机位在概览和近景之间连续调用相对朝向时横滚累积，第一次和第二次近景的 worldRight.x 分别约为 0.8000 和 0.9219。修改测试为两个独立相机，显式指定世界向上方向，按原零差异要求直接比较解码后的完整 RGBA 字节。没有调整生产相机或放宽阈值。
- 定向复验 `room-lights-1217-pixels`，快照 `e5f831ed5527`，仅重跑此项，1 通过、0 失败、0 跳过。两次快照球房实现相同。开灯 → 关灯 → 再开灯时三套球房的 384 × 224 台呢与双球近景逐字节一致，场景节点、反射对象和实时灯光身份保持不变。两轮合计 11 个不同用例通过。完整执行记录见 `summary-final.json`、`summary-pixels.json` 和 `verified-pixels/`。首测临时设备由受管入口保留诊断期，两批远端构建及源码已按队列回收。
- 补查 960 × 614 概览图，在四边形 (346,326)、(495,313)、(706,418)、(422,468) 内按原始像素比对，每款 31,262 像素。温润木质与当代东方无差异，极简赛事在 (648,416) 与 (627,421) 各有 1 个颜色通道相差 1/255，原因未确定。详见 `verify-images.swift`、`wide.txt`。未将近景一致外推为整幅概览所有像素一致。没有真机帧率、温升或内存结论。
