# R01 写盘修订与导航复核

2026-12-21，产品负责人已同意[测试写盘清单的候审建议](../product-handbook/resolution/R01.md)。此次批准覆盖探针、写盘登记、说明及回归测试四个文件。导航签名和覆盖表未改，产品发布仍需单独放行。

[应用前四份输入摘要](../product-handbook/tech12/r01/before.txt)逐一与[候审记录](../product-handbook/resolution/routecheck/proposal/checks.txt)一致。补丁在工作区通过正向检查与应用后反向检查。击球信息栏的图片已转测试附件，但仍可能生成临时视频。补充识别视频导出，包括跨行调用。仅移出只用附件的历史统计单测，继续登记直接写 PNG 的历史界面测试。

[主项目复查](../product-handbook/tech12/r01/after.txt)确认扫描与[实际清单](../product-handbook/tech12/r01/actual.txt)逐行相同，均为 221 项。已验证六种输入，包括附件、相似方法名、跨行视频导出和漏登必须失败，见[回归记录](../product-handbook/tech12/r01/regression.txt)。文件内容使用文本匹配，别名和封装调用仍要代码审查。

[整套检查](../product-handbook/tech12/r01/gate.log)通过题库、精讲与发布图、双端字段及术语检查，在导航签名处停止，make 返回 2。导航共 54 项，对旧表 30 变、2 入、1 出，与上次候审完全一致。66 份原有截图摘要通过。退出扫描的已购页仍然存在，不能按照文件差集认定下线。

[13 个宿主](../product-handbook/tech12/qa/hosts.tsv)按八组检查。只有逐一落实现有覆盖表中的状态、原图和真实测试，并经人工复核，才能更新导航签名。仍需在干净的同一候选重跑完整门禁。此处只记录当前工作区。

## 复查方式

从仓库根目录运行。最后两项当前会报告导航失败，写盘能独立复查，不能用前面通过的检查代替总门禁。

```sh
python3 -IB -m unittest discover -s scripts -p 'test_verify_v47_write_surfaces.py' -v
python3 -IB scripts/verify_v47_ui_baseline.py --print-write-surfaces | cmp - docs/design/v47/write-surface-files.txt
python3 -IB tasks/product-handbook/tech12/r01/check.py
make -f scripts/Makefile verify-gate
```
