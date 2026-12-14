# 独立桌腿外壳的索引重建 · 低机位未通过

2026-12-12 · [事前条件](PLAN.md) · [源码与执行](run.py) · [三角形复核](mesh.swift) · [场景对照](screen.swift) · [独立审计](audit.py) · [结果](result.json)

**不接入，不计时，不向其他材质扩展。** 低机位差 248 像素，其中 245 个最大通道差为 1，另三个分别为 2、3、13。默认机位无法暴露这个问题。该结果也说明顶点数据逐字节相等本身不足以通过最终画面验收。

- [实际资源选择](../../../CuePhys/Core/Scene/ModelAssetTrial.swift)指向 ModelTrial20261010_TaiQiuZhuo.usdz，SHA-256 前缀 73e43df0，与隔离包模型完全一致。沿用[生产导入选项](../../../CuePhys/Core/Scene/TableModelLoader.swift#L114)。只处理 Plane_007 的一个 MG_Gold 元素。它在代码中是[桌腿外壳](../../../CuePhys/Core/Scene/TableAppearance.swift#L104)。保留先绘制顺序、背面剔除和材质，另一组 MG_Gold、White、台呢和 USDZ 均未修改。
- 三个独立索引通道的源向量数量为 16,982、48,429、48,429。按原顺序展开位置、法线和 UV，三个流的字节分别与 [A16 W27](../load/vertices.json) 实际索引展开结果一致。按三者拼接后的原始位去重、首次出现顺序生成单通道缓冲，保留全部 16,143 个三角形、48,429 个角点，只需 19,728 种组合。展开后与原版逐字节一致。独立 Python 从 A16 归档算出的新索引摘要与 Swift 相同。此处尚未证明新布局的硬件调用量。
- Apple M5 Pro 上的隔离 SceneKit 宿主沿用 W30 表面、灯、捕获球位和原镜头，恢复桌腿哑光配方与外壳顺序。另看斜下方外壳和转镜后的一帧。各自同版、自对照与切回完全一致。仅用于可见性检查时临时隐藏外壳，各有 8、55,723、0 个像素变化，故默认和转镜两个零差结果不能替代低机位。隐藏不作为优化。
- [原始画面](../../../output/local-test-runs/5f52a2b48ace408cb3f54c2076d1f970/evidence/original-1.png)与[候选画面](../../../output/local-test-runs/5f52a2b48ace408cb3f54c2076d1f970/evidence/candidate-1.png)已保存。[原始 BGRA8 与日志](../../../output/local-test-runs/5f52a2b48ace408cb3f54c2076d1f970/evidence/)保留。独立重算 321 个通道差。存在重合桌腿面，但现有记录无法将差异确定归因于排序、深度、插值或其他具体环节。执行成功代表取得否决证据，不代表候选通过。
