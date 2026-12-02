# v79 源码归档恢复入口

2026-12-01。当前最终候选及已精简历史版本均可从 `output/shot-camera-v79/source-through-w6-r7.bundle` 恢复；SHA256 `b73c391537f0d3629e87986c736e863714a879fbf7057eb745f939c53a8e858e`。最终候选引用 `v79-w6-r7`、commit `19c4710c40ae3431c325df520b472708a1e90e9b`。本归档只用于恢复/审计，未向主分支提交或推送。

本轮精简W3 r5/r6/r7、W4 r1/r2/r3、W5 r6及W6 r6八份重复完整bundle。删除前核全部旧引用与对象完整性，逐个从保留包恢复4846输入并比对原内容SHA/执行位；并再次恢复W6 r1–r5，覆盖先前已精简版本。恢复引用对应 `v79-w3-r5` 等同名版本，详见[逐项证明](W6/final-bundle-retention.json)。所有失败/成功的原始xcresult、日志、截图/录像及原哈希记录均保留。

示例：`git clone --branch v79-w6-r1 /Users/song/projects/13.billiard_trainer/output/shot-camera-v79/source-through-w6-r7.bundle /path/to/new/restore-directory`。恢复目录必须是新目录；按对应批次的source-manifest.json核内容和执行位。旧报告中的被精简bundle路径代表当时的归档产物，现行恢复入口以本页及最终retention记录为准，不能把旧路径缺失解释为源版本丢失。

W0–W2及其他未列出的归档本轮未删除。活动r8/r9只使用已冻结r7上传源；以上精简没有改动排队/运行的源码或执行器。
