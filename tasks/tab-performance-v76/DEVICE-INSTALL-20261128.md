# v76 · 真机安装（2026-11-28）

用户授权“装到我手机上看看”。已通过局域网覆盖安装并启动在本人 iPhone 16 Pro（iOS 27.2.1）；未卸载、未造数。主观切换感受与真机性能采样待复验，W8仍为部分完成。

## 数据保护及升级结果

- 安装前确认 App 未运行，导出完整应用容器52文件／67,348,853字节，逐文件SHA256留存；数据库完整性与独立恢复副本读取检查通过。系统钥匙串未导出，本次为同标识覆盖安装。
- 原签名回退App已保存；Schema回退须配合原容器备份，不能只装旧App或卸载。
- 新版首启后暂停App、导出数据库核对，再正常重新打开供用户体验。数据库完整性通过；1,333条TrainingSession及288条AngleTestResult数量和全部用户列内容指纹与安装前一致（排除Core Data内部PK/ENT/OPT列）。新增派生表已有1,623条记录，未改写上述原训练/答题字段。

## 构建与安装证据

- 从当前根源码制作独立生产快照，526个Swift文件逐字一致；生成工程确认V7与新增读取服务入编译。没有注入模拟器夹具、参考日期、假账号或诊断探针，使用正式Bundle ID和生产API。
- 通过Makefile的`build-device-profile`构建Debug/-O真机包；`BUILD SUCCEEDED`，严格签名验证通过。准备阶段一次错误的Make目标`project`失败，改用已定义的`xcodegen`目标成功；原日志保留。
- Bundle：`com.youbilliards.cuephys`，版本1.0.0（1）；主程序SHA256：`208d65b7d63acf0ccce6512ae42325c542576e70bd395ead9e7e4db62e699380`，UUID：`64BF6936-66E1-3FDE-A4E2-089EB9830190`。
- devicectl安装回执成功；启动回执与实际进程路径都对应新安装目录。未传测试启动参数。
- 本次只验证安装、启动、迁移和数据保留；不把进程存活当作页面手感或帧率验收。

证据目录：`output/local-test-runs/75606176cbcf43deb2faa2e9c18c814a/evidence/device-install-20261128/`。关键文件为`production-app.json`、`install-receipt.json`、`final-launch-receipt.json`、`backup-validation.json`、`post-install-data-validation.json`；原容器备份含真实用户数据，仅本地保留。生产快照/包留在同受管任务work，待用户复验。
