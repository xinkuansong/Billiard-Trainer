# R46 台呢双灯高光四机位样例

2026-12-15，隔离观感样例，等待用户看图。 [八张原始 PNG](../../../output/local-test-runs/7e98ebbfc8774722a4a2c53a9d418b12/evidence/originals/) · [附件及程序原文](../../../output/local-test-runs/7e98ebbfc8774722a4a2c53a9d418b12/evidence/attachments/manifest.json) · [数值、相机和散列](result.json) · [XCTest](../../../output/local-test-runs/7e98ebbfc8774722a4a2c53a9d418b12/evidence/test-summary.json)

[样例入口](sample.py)在冻结副本中使用空白 App 入口和单项测试，复用原生 iOS-on-Mac 生产建场、PBR 材质、场景反射和旧 RenderTarget。55 份 Core/Scene Swift 与工作区一致。沿用[历史输入](../../../output/local-test-runs/ebd650cf23ee49c2a17693239ae95560/evidence/attachments/manifest.json)的 16 球格局、机位、1400×800、4× MSAA，HDR、曝光偏移 −0.1。旧脚本回滚过库边优化，A 保留当前 Mac 实际装载的静态光场、H18 和库边复用，程序 8f4324d0。当前自动 P01 入口未满足旧高度合同，按归档眼位、下视分量、视野与原水平杆向重建第三人称，其他机位沿用旧取景。仅用于同机位比较。

[B 的源码修改](sample.swift.in)从实际材质生成 fdf1eeaf。每个台呢片元沿双灯中心做一次 GGX，乘原实时可见辐照度。移除每方向高光计算与近景 LTC 高光查表、积分和独立高光遮挡权重。逐方向漫反射与动态软影、球槽、接触暗化、纹理、绒毛、库边和片尾保留。局部遮挡时，高光随漫反射可见度响应，可能与原方向权重有差异。

[复核](verify.py)检查每幅图与附件字节一致、相机参数、程序身份、逐像素变化及三项对照。A/A、B/B、恢复 A 四机位均整图零差。A/B 各视角单通道最大差为第三人称 5、低位 5、近景 3、俯视 3。近景变化分布最广。无运杆动作、滚动与转镜评价，无真机、计时或节电结论。原生 A16 等无浮点过滤分支尚未覆盖。

本轮前三次受管作业依次因独立 UI 测试类型、预检将 XML 当作 Swift、自动 P01 高度不符而退出，失败证据保留在 2cb834c3、38ceac8a、858da9a2。最终受管作业 7e98ebbf 通过 1/1，原始数据留存，工作目录由受管生命周期处理。
