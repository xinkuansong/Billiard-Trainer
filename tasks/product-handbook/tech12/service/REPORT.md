# sync.coverage · 自定义球形双端兼容复核

2026-12-21，资料代 `c51c3f5f0e5d0f20945c`。在本目录运行 `node run.cjs`。本次已通过，未启动 App、模拟器、网络服务或 MongoDB。

## 本轮实际经过的代码

- 从当前 Swift 源文件抽取球形、球位、辅助线、校验、仓库与同步循环，包括 `CustomFormationStore.swift:70–末尾` 和 `CustomFormationSyncService.swift:32–末尾`。以独立临时目录模拟两端和两个账号。传输用标准输入输出，沿用 `APIClient.swift:62–88,128–133` 的 ISO8601 编解码。用 `probe.swift` 代替 REST 适配器，不经过实际 URLSession、认证与 Express。
- 直接调用 `backend/src/services/customFormation.js` 的 validateMutation、mutate、changes。用 Mongoose 模型校验、BSON 往返和按账号筛选的内存数组代替数据库，事务回调串行执行。没有验证真实索引、回滚或并发隔离。样本采用 `backend/test/customFormation.test.js` 的双目标球、母球和线结构，按当前新建规则使用 1、8 两个不同球号，并反序关联到线。没有使用真实用户数据。
- 可复跑脚本按源码行段抽取，涉及文件移动或声明增删时应先复核行段。本机 Swift 默认缓存不可写，改用临时模块缓存后测试成功。

## 结果

```
PASS Swift repository + sync service / Node service + Mongoose validation / in-memory BSON
PASS dropped rev1, peer rev2, delayed receipt rev1, conflict 2 vs 3, uploaded copy, tombstone rev4
PASS same clientId and operationId across accounts, drawing present/absent, ISO date .875 -> .000
{ pulls: 13, rows: 3, changes: 6, sequences: [ 7, 1 ] }
```

1. 服务写入第 1 版后丢弃回执，首端保留 pending。第二端从空仓拉取，比对名称、实例顺序、坐标、线端点和关联球序，随后写入第 2 版。首端重发相同内容，收到旧版回执，增量拉取后最终得到第 2 版。
2. 两端基于第 2 版修改，第二端先写成第 3 版。首端收到版本冲突，保留对方版本及带完整线和坐标的本地副本，下一次同步上传副本。另一端拉到副本后删除原件。首端全量重放后只剩副本，原件元数据为第 4 版已删除。账号 A 共 5 条变更，回执重放和冲突使序号到 7。
3. 第二账号先拉为空，再使用同一模板 ID，测试桥刻意替换为同一操作 ID，上传无辅助线版本。最终全量回拉仍只含自身模板。账号 B 只有 1 条变更。
4. 模板 updatedAt 的 .875 秒在 Swift 上行编码后变为整秒，服务生成的带毫秒 modifiedAt 也能被 Swift 解码。当前 `sameContent` 不比较更新时间，冲突依据 revision。本次不主张所有字段逐字节一致。

## 历史隔离 MongoDB 证据

本目录运行 `python3 -IB history.py`，结果见 [history.txt](history.txt)。需要本地历史日志。已读回 `output/custom-formation-sync-20261019/backend-integration-final.log`、`two-device.log` 及每个阶段各自的 XCTest 通过行。结合 [当时的验收记录](../../../ui-reviews/UR-20261019-custom-formation-sync.md) 可复用隔离副本集的旧版 Express 并发、回执、删除及分页证据，以及两台模拟器创建、恢复编辑、离线冲突、删除、观察删除五阶段结果。当时的离线阶段暂不发请求。

按同目录 source-hashes.json 核对 10 个文件，后端球形服务、模型、路由和 Swift 同步循环 4 个文件完全相同。其余 6 个已变化，包括 Swift 仓库、APIClient、模板库。旧版重复球号样本适用于旧档兼容，不能代表当前新建规则。历史隔离环境入口为 `backend/test/support/formationTestServer.js`、`formationIntegration.js` 与 `runFormationSimulatorPhases.py`。本轮未重跑这三项。现有二进制与旧日志不能证明当前部署、实机认证或目标索引状态。训练和角度另见相邻 storage 专项。
