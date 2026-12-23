# R51 完整球桌双杆联合验证

12 月 16 日，渲染线已交付 [程序与宿主约定](HANDOFF.md) 和 [签名清单](ready.json)。只装进 [W106 独立宿主](../../performance-audit-20261209/implementation/w106/HOST.md)。真机、构建、时序和能量由设备线负责。[首轮四组材质核对](#首轮四组材质核对)已完成，速度和电热另记。

## 对照

|组|台呢|球|能回答的问题|
|---|---|---|---|
|A|8c41d791|dff66135|当前 A16 默认资格成立时的起点|
|B|391895f3|dff66135|同完整桌台呢改动的净影响|
|CD|391895f3|fff1936f|相对 B 同时启用反弹和直射预计算|
|J|391895f3|7889bd55|相对 CD 再加固定响应曲线及等亮灯板共边合并|

W101 自己的 A 已启用 R46，不能当本轮 A。[现有源码](../../../CuePhys/Core/Scene/StaticClothIrradiance.swift#L242)只在每日清台且不支持 32 位浮点过滤时走 W30。运行时若走其他路径，该进程没有满足本试验前提。W101 的 [Stage101](../../performance-audit-20261209/implementation/w101/compose101.py) 在首次绑定时用 W30 → R46 4fc34188 → R47 391895f3 组装最终台呢。R46 将双灯直接高光改为中心方向 GGX 乘实时可见辐照，R47 在此基础上只用本帧做排除。还原按相反顺序，未纳入 R29、R32、预测名单或跨帧缓存。

[freeze.py](freeze.py) 核了两段 Swift 替换文本正反各一次且没有第二处命中，和 R50 在受管现场真实编入的球程序、原表及八段姿态里对应三组的绑定凭证。[Ball49.swift](Ball49.swift) 全文与 R50 相同，不重算另一份系数。CD/J 都在装配时建一次直射表，固定反弹表已内联，J 从实际反射响应纹理预合成一维表。J 对 CD 的变化含两项，不单归于查表。本次没有 C 单项，无法得出完整桌 CD 相比仅 C 的增益。

## 互相影响与失效边界

- R47 在台呢材质读 bakedRailAO、contactUniforms。CD/J 的新纹理挂在球材质，不读台呢最终颜色。真实联系包括球位、台呢颜色、灯具和环境反射。[换台呢会重新提交球反弹颜色并刷新反射](../../../CuePhys/Core/Scene/AngleTrainingScene.swift#L186)，[异步探针可能重装绑定](../../../CuePhys/Core/Scene/AngleTrainingScene.swift#L1454)。因此先等原房间就绪，固定外观，校验球程序及 filteredRoom、reflectionResponse、新表对象，检查全程同一批根和材质。实际色值与球谐参数未逐帧采集，不能据此支持换肤、换房间或运行中反射重建。
- [落袋](../../../CuePhys/Core/Scene/PocketRailInventory.swift#L355)使用源球 clone，按 [renderedNode](../../../CuePhys/Core/Scene/PocketRailInventory.swift#L190) 而非名字匹配。应核对分身与源几何引用同一材质。球下沉时 D 有高度及桌界原式回退，C 的原始采样点本就位于台面，实际反弹和镜面继续应用高度权重。校验源球、分身和台呢槽位，不能把 16 个原球绑定说成 16 颗仍在桌面。另有训练实例球复制材质的路径，不纳入双杆推断。
- [Full106](../../performance-audit-20261209/implementation/w106/Full106.swift.in) 与 [build106](../../performance-audit-20261209/implementation/w106/build106.py) 初稿复核时 SHA 前缀 7359ee03 / cf78be4b。沿用 W101 原生 SCNView，未附加 W104 的可见性模式，camera mask 预期为 −1，检查两灯、32 对灯球关系和分身材质。球层只访问 16 根，没有写杆、辅助、相机、动作和求解器。仅据脚本无法证明每帧实际可见性，仍需完整画面和运行数据。启动前单次还原球姿和安装表，再 ready、预热和首笔。启动/首次着色的开销应另列，不能当已解决正式首屏。两杆间不重装。按安装、各杆观察与稳定停止、撤销前检查，不能排除两个检查点之间的瞬时改变。
- W106 外层 B/CD/J 均标 R46，要看实际最终材质。A 走原路径，before99 可能为空。B/CD/J 确认 W30 输入。全部要求 256 字节台呢槽位、绑定及最终恢复，球程序检查和恢复均成功。首、次杆分开看，要求两笔末解及击球和触球引用一致、36 次实时完整结果和物理负载对齐、两杆不进临时俯视。计时和电热分开，旧只画球的速度不可折算。若 J 与 CD 的差落在同版波动内，优先保留原反射。

## 已复核的原件

[prior.json](prior.json) 由 [check51.py](check51.py) 在旧作业哈希校验后只读生成。[W101 B](../../../output/local-test-runs/0be7f633e32d4c3fa2c0548a709b9d8e/evidence/B/state.json) 两杆同一台呢，九次实际 R47，末态 W30。首杆 370 个 will，前 90 个全 16 槽有权重，后 280 个为 15 槽。次杆 337 个 will 全部 15 槽，did 计数同分布。4 号已落袋，排序后第十槽源球隐藏。两杆 release 21 和 39 分别被击球与触球采用。[W105 A](../../../output/local-test-runs/4a804450e7e14af8b571cc7ef5ec5598/evidence/A/B/state.json) 和 [J](../../../output/local-test-runs/4a804450e7e14af8b571cc7ef5ec5598/evidence/J/B/state.json) 的最后检查均有 4 号分身对应程序，J 实配 5,604,736 字节。该旧场景限制了主镜头，不能代替本轮完整桌的绘制证明。

可在仓库根运行以下复核。最后一行需待 W106 原件到达。该行只做单进程必要核验，未取代设备线的同工作量和实际显示判断。若分身已自然离开导致检查失败，先保留原件核对生命周期。

```sh
f=tasks/render-sustained-20261212/full51
python3 -B "$f/freeze.py"
python3 -B "$f/check51.py"
python3 -B "$f/check51.py" "$group" "$state_json"
```

## 首轮四组材质核对

12 月 16 日。只读下表各自的 state.json，按上方 check51.py 单组入口全部通过。四组是 meter95 双杆段，J1 只读已完成文件，未核整批封存。时间均为 ms。安装取 r49.setupMs，包含本次球程序、纹理准备和内部校验。直射建表取 tables 中 ballDirect49 的 setupMs / gpuMs，已包含在安装内。余量从 checks106.install.end 到首杆 begin，单位秒。

|原件|台呢 / 球|球侧安装|直射墙钟 / GPU|新增表实配 B|首笔前余量 s|
|---|---|---:|---:|---:|---:|
|[A1](../../../output/local-test-runs/537e3bf4fb7048cdbbef52afe2914312/evidence/A1/state.json)|8c41d791 / dff66135|4.92|无|0|5.507|
|[B1](../../../output/local-test-runs/78df70ed4d764a39a7e503bd5d544543/evidence/B1/state.json)|391895f3 / dff66135|5.51|无|0|5.483|
|[CD1](../../../output/local-test-runs/78df70ed4d764a39a7e503bd5d544543/evidence/CD1/state.json)|391895f3 / fff1936f|200.54|166.33 / 10.02|5,604,480|5.480|
|[J1](../../../output/local-test-runs/ae3cf2b4e55e4960af334c943442bc89/evidence/J1/state.json)|391895f3 / 7889bd55|212.75|164.33 / 16.80|5,604,736|5.502|

- 四组初始球姿、五次盘面、36 个对应完整结果摘要、末解 21/39 采用及 payload 摘要对齐。十次台呢回执每个对应时点四组 256 B 完全一致，首杆 rest 起有效权重从 16 变 15。几何与片尾未变。每组 7 次球体校验覆盖 16 原槽，首杆 rest、次杆 observe/rest 均有同材质 4 号分身，32 对灯球关系均成立。masks103 共 9,378 条模型和呈现相机掩码均为 −1。末端台呢 W30、原球及纹理还原成功。功耗段不存 poses100，无法证明每一帧的球影槽或着色执行。
- CD1/J1 反弹表分别约 0.044/0.044 ms，J1 响应表约 0.233 ms。两组直射准备都超过 160 ms，[安装](Ball49.swift#L200) 同步调用 [等待 GPU 完成](Ball49.swift#L149)。四组安装后到 origin 有 2.514–2.553 秒，排在这次 40 秒业务窗外。不能把准备隐藏在等待时间里当作正式版零首用成本，不能由单次总安装差推算镜面代价。若落地，首笔不可等建表，未就绪继续原版。
