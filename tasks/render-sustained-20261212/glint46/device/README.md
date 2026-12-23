# R46 · A16 原生每日清台独立接入

只给隔离诊断包。程序原件不带末尾换行，按 UTF-8 原字节校验，[完整清单](manifest.json)。

- [A.surface](A.surface) 为现有 W30 8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6，27919 字节。取自 [W30-W](../../../../output/local-test-runs/9d1d724145404e5ebaa8c5380f5d2d5e/evidence/W30-W.surface)。仍须读回本次实际绑定。
- [B.surface](B.surface) 为 R46 4fc34188dd939219ad266c957635ae288cc2329cd78a9cd0af86f0023f8ce144，28121 字节。[唯一差异](surface.patch)从 W30 两灯 8/64 方向积分内拿掉高光计算，在其原有可见辐照度 E 合成后、绒毛和原始片尾前执行与获认可的 Mac B 逐字节相同的一次中心 GGX。保留 W30 的解析面光、球影全循环、AO、16 槽、其他材质及绑定。无 R21、R23、R29、R32 或缓存改动。

## 接线

1. 在新隔离副本的 Debug 代码中单独附加 [R46.swift](R46.swift)，独立包身份、唯一 A/B 参数、原生 SCNView、每日清台 liveReference、两盏标准灯、16 槽 256 字节、无 32 位浮点过滤、无静态场或 LTC、无自定义旁路由宿主把关。不要加载其他研究着色方案。保留现有反射烘焙使用 A。若需在烘焙前安装，必须在反射副本剥离片尾前将精确命中的 B 还原为 A，禁止让烘焙读 B。
2. 在真实最终 TaiNi 材质、初次显示之前，记录每份唯一材质的当前 .surface 原文或全摘要，必须为 R46Cloth.original。A 原样不写。B 对原文调用 R46Cloth.candidate(source)，返回 nil 则拒绝本次，保持原式。全部通过才能在原事务内仅换 .surface，保留其他 modifiers。安装后逐份读取 R46Cloth.sha(source) 等于 R46Cloth.alternate，核对几何、片尾及实际球影槽。勿每帧哈希。用已有 W69 入口也可仅替换其 candidate 函数体，保持独立宿主授权与同样的核验。
3. 快照在开局、重建/重入、每杆边界和终态核验。若进入临时俯视或共享其他消费者，先还原 A 或直接排除对应样本，不混 R32。反射更新、失去资格、退页和 B 结束时只对本组精确 B 调 R46Cloth.restoring(source) 并核回原 A；陌生材质不写，原生重建并记无效。实验结束去掉隔离入口即可，无设置写入。
4. 不以启动参数、长度代替实际命中。若现有宿主要求 Python 生成，[generate.py](generate.py) 的 transform(source, restore=False) 只接受完整 A，逆向只接受完整 B。可直接核对已冻结文件，勿改写。设备端使用 Swift 独立运行，无 Mac 历史源码依赖。

本机运行 `bash tasks/render-sustained-20261212/glint46/device/check.sh`，生成物全量匹配。Swift 正逆逐字节一致，拒绝重复安装、重复恢复及 12 个其他输入（含 Mac 两版、R21/23/29 和漂移）。这只验证转换，实际安装、画质和 GPU、电热由相应证据判定。
