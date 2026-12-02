# 空间轨迹悬空反馈与修正

2026-11-30。用户提供W5原图局部，指出白/黄轨迹应贴台呢。原截图及改前源码在cloth-lines-before/。此反馈作为v79.2 W6原生审查追加缺陷；不更改已确认相机规则。

根因：空间自由桌向SpatialShotRendering传preservesXYZ=true，appendRoute直接把球心XYZ做管线，绕过既有贴台段/离台段显示转换。球心基线surfaceY+R不是台呢线层。两个空间答题消费者未传此标志，仍走贴台分段。

坐标：SceneKit X–Z水平、Y向上、米；物理球心基线scene.surfaceY+BallPhysics.radius。绘制基线scene.tableRouteHeight，物理采样不变。滚动段复用裁切平带；真实腾空段绘制Y=tableRouteHeight+(sampleY-restingCenterY)，保留离台幅度和XZ。首次碰球/碰库决定虚实，和显示高度解耦，参数改名usesFirstCollision。

新增网格测试覆盖自由/答题、实/虚线，测实际顶点高度及空中弧线保留；r1 FIFO729冻结旧生产与新增断言，已实测失败：自由页实/虚线网格最大离层0.02951461m，答题路径通过，见r1原件及selector-audit.json。原V80SpatialGhostTests.testSpatialCollisionBoundaryUsesCushionAndRenderedMeshKeepsHeight断言管线平均Y=y+0.01，旧y是球心；该断言按用户本次纠正改为tableRouteHeight+0.01，另保留原样本XYZ与首库实虚边界断言。不是放宽容差或删失败。

修复已落码；r2原生网格及同球形前后图已验，最终r8/r9已复验（见末段）。历史v80“保留XYZ”不能解释为把贴台滚动线悬在球心高度；物理与显示坐标分别核验。

修复复验r2：固定commit f04743bc100a8aeb750396e4d421aaf475ebf597，27个方法包含旧/新网格断言、同球形空间侧看、三页实际相机状态、八页写入入口与关联入口。该轮实际25/27，详见RESULTS；贴台/腾空及同球形图通过。

r2宿主结果：新贴台/腾空网格、V75线宽/分段、自由同UI扎杆进袋实际当前第三人称均通过；八类Local repository入场全部通过。V80旧网格夹具失败，实测0.81099993而期望0.511：原fixture未setupScene、裸scene.surfaceY仍0.5，却用BTTablePhysics.surfaceY=0.8构造物理样本。旧raw XYZ绕过scene所以掩盖此不一致。修正fixture为初始化真实plainLegacy场景并取scene.surfaceY构造样本，保持1e-6容差/原XYZ/碰库边界断言，r3已原生通过该旧网格夹具；不把历史失败抹成r2全过。

实际原图与三类空间页侧看审查见r2/visual-review.md；用户所示自由桌相同3°视角的31D3EC1F-5DC4-46A4-AE48-86745AFD7A6A.png已检查，白线/黄线折点回到台呢层。当时最终源及iOS17小屏矩阵未完成；后续结果见末段，贴台修复通过不等于W6真机验收关闭。

2026-12-01最终同源复验：r8标准手机243/243含新旧网格断言及三空间页真实侧看，r9 iOS17小屏9/9含网格与三空间页侧看，均零失败/跳过。r8自由3°原图96F000FB-E328-4994-8AB6-47C819E9FC99.png已原尺寸审查，白/黄线路贴台；扎杆25°及跳球45°公开线原图亦逐张检查。见[r8视觉](r8/visual-review.md)、[r9视觉](r9/visual-review.md)。真实腾空相对高度与原始物理样本不变的断言通过。
