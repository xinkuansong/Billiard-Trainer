# 原生严格业务解析 r6 身份绑定

r6 App 源相对 r5 仅 project.yml 序列化改变；完整配置树相同、生成工程逐字相同。解析器只更新两侧 snapshot/manifest、绑定版本与测试源路径；原业务图、timer、formation、payload 核心全部逐字保持。r5 工具及失败证据不变。

主控实际运行 151 项自测全部通过（5.294秒）；五条完整 CLI 合成对照均 exit 0，缺 source 及已重新计算附件 SHA 的历史时长 999 两个反例均 exit 2。工具目录 `output/performance-wave1-20261209/g4-native-analysis-r6-preparation/`，recipe `prepare_native_analysis_r6.py`，变化仅见 `r5-to-r6-binding.patch`。214 个工具/参考/验证文件重新列入 MANIFEST，SHA `2456b90d88007b6e91d6d20188e3987af6e38c63f70393f67867bd9379181347`。

这些是本地解析器验证，不是 App 执行或 G1/G4 验收。实际 xcresult 的执行、设备、Release 配置、receipt 与源码身份仍须独立核对；native bootstrap r6 当前提交中。时间公式、关系、顺序、原始归档与不变业务字段未添加宽松容差或忽略项。
