# D　保留 SceneKit 时，Metal 可以接管哪一层

[研究总表](README.md) · [宿主](host.py) · [同一编码器试验](handoff.swift) · [逐帧结果](handoff.json) · [深度追查](depth.py) · [颜色见证](depth.json)

**真实球桌上可以在 SceneKit 当前颜色和深度目标中插入一笔 Metal 绘制。** 已验证同帧坐标、深度方向、遮挡和恢复，尚未实现台呢全部着色的 Metal 替代。下表分别考虑五个交接点，不搭载其他方向的改动。

| 边界 | 新增或释放的工作 | 可直接否决的情况 |
|---|---|---|
| 材质 | 保留网格、视图与深度，局部修改或用 [SCNProgram](https://developer.apple.com/documentation/scenekit/scnprogram) 接管着色 | 重写漏了法线、环境、材质尾部、抗锯齿或曝光。只换 API 没有稳定收益 |
| 光照资源 | 显式 [SCNRenderer 提交](https://developer.apple.com/documentation/scenekit/scnrenderer/render%28attime%3Aviewport%3Acommandbuffer%3Apassdescriptor%3A%29)，准备结果后由当前材质读取 | 输入代次或球姿不符、同帧读写无序、CPU 等待 GPU。超时只能用本帧原式 |
| 对象 | 将一个材质对应的几何拆出，使用[节点回调](https://developer.apple.com/documentation/scenekit/scnnoderendererdelegate/rendernode%28_%3Arenderer%3Aarguments%3A%29)取得当前编码器。原视图接续绘制 | 缺少正确顺序、深度和状态恢复。不能把整个九材质网格交出后再补其他八种 |
| 场景 | 让 SceneKit 维护动作、相机和物体值，显式安排绘制 | 需要重复遍历场景、复制两套状态，或仍有提交竞争。须与同状态直接绘制做独立比较 |
| 颜色和深度分层 | 分开静态层与对象层，可在取景及着色完全不变时复用 | 视向、球影或覆盖改变就必须失效。解析后的颜色和单一深度值不能重建混合边缘。多帧保留代价高 |

最后一种若保留 2360×1640 的 RGBA16Float 与 Depth32Float 四样点，单份紧排 177.17 MiB，往返约 354.35 MiB 逻辑量。不是测得的总线流量。按 [Apple 加载和存储动作](https://developer.apple.com/documentation/metal/setting-load-and-store-actions/)，无外存支撑的瞬态附件不能在后续通道重新加载。仅留解析颜色 29.53 MiB 又丢了各样点覆盖。[旧混合夹具](../fold/README.md)的外层附件节省量不能推到 SceneKit 内层。W41/W42 没有连续颜色帧，[W43](../../performance-audit-20261209/implementation/DAILY-3D-WAVE43-20261213.md)测的是标签，均不能作为复用整帧的许可。

## 实际交接试验

[原始程序及存档](../../../output/local-test-runs/cabc67ba3a01403392840db635577353/evidence/main.swift)使用相同模型散列、镜头、4× MSAA、球状态和 W30 原式。台呢为 Plane_001 的一个元素，9,710 个原始面。使用原 sources、elements、sourceChannels 和材质对象，将它单独放到同变换子节点。保留八个其他元素。原始床面测得 0.7947377 m，沿用原 0.0052623 m 修正。测试标记是世界 Y=0.801 m 矩形，球心高度沿用台面加原球心离床量。标记仅验证深度，没有替换真实材质。

[初查](../../../output/local-test-runs/9231bccfe6514d518cedc9b91bac1dfb/evidence/audit.json)先验证藏掉台呢会改变至少 97 万点，且恢复后原图一致。[编译失败](../../../output/local-test-runs/6c96392143ca429d80a3f87d19e3e80a/evidence/build.log)使用了 Swift 不可用的矩阵转换名，改用 simd_float4x4 初始化。实测内部为 RGBA16Float、Depth32Float、4×，外部为 BGRA8 sRGB 和 depth32Float_stencil8。只在回调内编码，不改节点。不需要为标记再建一套全屏纹理，离屏验证的读回缓冲仅作对拍。

首版硬编码 [lessEqual](../../../output/local-test-runs/6fffa6ef9feb4f58a173b2874e7dec57/evidence/audit.json)导致标记主要落在球面。改为按 [usesReverseZ](https://developer.apple.com/documentation/scenekit/scnscenerenderer/usesreversez) 选择比较函数，本机启用反向深度。后续同机位上方标记影响 1,653,539 点，隐藏球体同时保留球影参数会改变 21,734 点。强制覆盖情况下再隐藏球体，差异为零。七组仅挂回调均与同次原图逐字节一致。七组里四组匹配更早的完整原图，另三组存在跨作业漂移，以下只对同次基线比较。所有原图切回均通过。

| 分离台呢时的顺序 | 七组中逐位相同 | 单帧最大变化像素 |
|---|---:|---:|
| 同顺序值，独立节点 | 0 / 7 | 32 |
| 台呢先绘制 | 6 / 7 | 3，最多 1 级 |
| 台呢后绘制 | 0 / 7 | 2,881，出现在淡出场景 |

样本为两次转镜取样、五球移动、十六球散台、淡出、低视角和高视角。尚不能据此统一改变渲染顺序。没有用 3 像素差异直接否决保真，下一次要看运动边缘。

| W30 原图缩略图 | 真实编码器叠加诊断色，粉色只用于测遮挡 |
|---|---|
| ![原图](orig.png) | ![深度测试](above.png) |

## 两个异常像素

放在台面下方 1 mm 的标记在另六帧完全不可见，第一帧仍有两点变化。[增量原始记录](../../../output/local-test-runs/fc81e797b9bd4d80baba643762a06d09/evidence/audit.json)与同次 W30 基准 SHA 一致。在台面下 0.1、1、2、10、50 mm 分别换两种颜色，始终只有 (1120,653) 与 (819,691) 两个解析像素跟着变色。以首点为例，原 BGRA 为 (38,151,45,255)，两次分别为 (136,134,138,255) 和 (136,182,39,255)。已确认透色。位置不随距离变化，单纯推远图层无效。是否来自某个样点的网格覆盖、深度写入或其他状态仍待分辨。诊断色块不在产品中，不能说正式版已有相同可见缺陷。

**下一步**在独立宿主只对两处及邻域查各样点的深度和覆盖，用相同颜色写入关闭与开启、禁用相关子网格等对照区分来源。之后才让独立对象接管真实台呢，同屏检查切镜、半透明球、轨迹线、球杆、袋沿和恢复。显示前须核对相机、输入、模拟时刻、求解和呈现代次。无效资源回退到当帧完整原版，禁止跨帧借图。以同公式材质控制对照，扣除同步、编码、绑定和对象拆分成本，最后看上屏与能效。未改变正式同步和调度。
