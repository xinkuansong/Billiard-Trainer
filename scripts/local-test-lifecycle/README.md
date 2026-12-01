# 本地测试工作目录生命周期

## 历史证据保留（2026-11-30）

`reclaimed`只代表work已回收，不代表evidence已清空。每个完成任务需明确区分：

- 长期保留：最终报告/源码版本/媒体、关键失败证据、最终验收结果；不以年龄自动删除。
- 普通成功过程图、重复录屏等：任务负责人逐文件确认已被替代后登记，默认再保留30天。
- 仍在诊断的失败、待用户复验、hold或未知归属：不登记自动退役。

登记必须是成功、reclaimed、无hold且完整证据哈希未变化的run。`paths.json`为**相对evidence目录的精确文件名数组**，不得使用通配符；未列入的文件全部保留。原始xcresult、command.log和整个目录不能在此入口删除。原测试包先在单独审计流程导出/校验，不能仅以30天到期代替证据审查。

```bash
python3 scripts/local_test_lifecycle.py evidence-plan --id RUN_ID \
  --paths /absolute/path/reviewed-intermediates.json \
  --reason '已由最终验收替代；最终报告与关键失败证据保留'
make -f scripts/Makefile test-evidence-preview
make -f scripts/Makefile test-evidence-clean
make -f scripts/Makefile storage-status
```

到期的已登记清单会在下一次本地受管测试启动前自动处理，也可用上述命令预览/执行。没有后台定时任务。`--days 0`仅用于已核实无需等待的冗余副本；默认30天从登记时算。每次删除前重新校验目录身份、全部证据哈希、打开文件/进程与hold；删除后校验全部保留件并更新登记。保留逐件原SHA与退役回执；中断可恢复。原本未登记的历史目录不会被扫描后直接删除。

已回收work的run也可`protect`其evidence，之后`complete`解除保护。证据新增/修改、重启后目录设备身份不一致等都暂停退役；不得为绕过拦截改写历史登记。旧记录若因xcresulttool新增database.sqlite3而不匹配，先单独审计原文件与新增索引，当前入口保持拒绝。

容量护栏：本地受管测试启动时可用空间低于50 GiB提示，低于5 GiB拒绝启动新任务，避免继续制造磁盘耗尽失败；不会终止已在运行的任务。`storage-status`显示真实可用空间、登记状态和hold原因，不把APFS共享副本的目录大小相加当成物理占用。

`local_test_lifecycle.py` 为每轮测试创建独立目录，并在整轮命令成功结束后自动清理。不是定时按日期扫盘，也不依赖交付时手工运行删除命令。

## 已默认接入的入口

- `make -f scripts/Makefile test`：普通 `TEST_ACTION=test` 自动使用受管 DerivedData，测试成功后删除本轮工作目录。
- `make -f scripts/Makefile sim-test`：沿用上面的本地目录收尾，并继续使用既有模拟器租约。
- `python3 scripts/run_simulator_matrix.py run ...`：整轮矩阵成功后删除本轮 DerivedData；矩阵原有截图、结果包、报告路径不变。

默认每轮目录为 `output/local-test-runs/<随机ID>/`：

| 内容 | 生命周期 |
|---|---|
| `work/` | 本轮独占的构建、缓存、复制的临时源码；成功后自动删除 |
| `evidence/` | 命令日志；普通 make test 的原始日志、JUnit、xcresult；保留并记录 SHA-256 |
| `run.json` | 命令、任务、原退出码、保留原因、目录身份、证据哈希、删除结果及实际空间增量 |

普通 `make test` 的 `BUILD_DIR` / `DERIVED_DATA` / `TEST_LOG` 被重定向到本轮独立目录，不再共用 `build/DerivedData`。需要继续读取产品时显式保留并从输出中的 run 目录读取。自定义 `TEST_BUILD_SETTINGS` 已指定 `-resultBundlePath` 时继续使用该外部证据路径，不重复传参或删除它。

## 复验、失败与任务完成

```bash
# 成功后仍需产品做人工复验：运行前明确保留。
make -f scripts/Makefile sim-test TEST_KEEP_REASON='等待手机复验'
python3 scripts/run_simulator_matrix.py run --keep-build-reason '等待复验'

# 运行中也可补充保护；不会被结束时的状态更新覆盖。
python3 scripts/local_test_lifecycle.py protect --id RUN_ID --reason '待复验'

# 复验或失败诊断结束：明确关闭，即刻自动回收，无需另跑 rm。
make -f scripts/Makefile test-work-complete \
  TEST_RUN_ID=RUN_ID TEST_COMPLETE_REASON='复验结束，临时产品不再需要'

make -f scripts/Makefile test-work-status
make -f scripts/Makefile test-work-clean
```

失败/中断保留现场并原样返回失败码；`complete` 不改写原测试结果。运行中的任务不能被 complete。已关闭但因打开文件而暂缓的目录，在下一次受管任务启动时自动重试，`test-work-clean` 也可主动重试。明确保留、失败待诊断或证据有变化的目录不因下次测试成功而被删除。

## 自定义多步任务

构建→安装→多轮测试/截图是一个完整任务边界，使用同一入口包住整段流程：

```bash
python3 scripts/local_test_lifecycle.py run --task my-validation -- \
  python3 /path/to/validation.py --work '{work}' --evidence '{evidence}'
```

脚本将临时文件写入传入的 work，将需要保留的日志、结果、图像写入 evidence。同样通过环境变量 `QIUJI_TEST_WORK`、`QIUJI_TEST_EVIDENCE` 传递；`{work}` 和 `{evidence}` 按参数替换，不经 shell 拼接。不要把唯一源码或原始素材移进可删除目录。

`TEST_ACTION=build-for-testing` 和 `test-without-building` 是这种多步流程的子步骤，保持其调用方指定的路径，不能在中间步骤删掉后续要用的产品。自定义脚本须把它们的 `BUILD_DIR` 指向 work、`TEST_LOG`/`TEST_JUNIT`/结果包指向 evidence；整个脚本成功退出后自动回收。Mac mini 队列已有自己的任务关闭管理，不嵌套改写其路径。原生图册或人工预览使用的外部产品也不会被无依据地接管删除。

## 删除边界与验证

工具只删除自己新建且登记的 `work/`，不接管历史目录。删除前检查目录身份、符号链接边界、挂载点、完整进程参数、打开文件和证据哈希。进程仍以 work 为工作目录也会阻止删除。登记写入和回收使用锁，启动记录原子发布；保留标记可以在运行中写入。绕过入口的任意外部进程不受锁约束，复用前应先 protect。

原生iOS-on-Mac的应用包装目录可能拒绝重复chmod，即使目录已经可写。权限准备仅对缺少owner读写/搜索权限的目录执行；只读快照仍先恢复目录权限。没有修改OS保护或绕过删除失败，其他清理护栏保持。

`make -f scripts/Makefile test-work-check` 执行边界测试。真实 Makefile/CLI 测试只替换 Xcode/格式化器，不启动模拟器；另有真实进程 cwd 占用及实际删除验证，见 `output/local-test-lifecycle-20261020/`。本轮未运行 iOS 功能测试。
