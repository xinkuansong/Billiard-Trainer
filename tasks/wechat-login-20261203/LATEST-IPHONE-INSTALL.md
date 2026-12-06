# 本人 iPhone 最新代码安装

日期：2026-12-03，北京时间。用户要求将当前最新版本安装到本人手机；目标为此前确认的 iPhone 16 Pro，未操作另一台 iPhone。

## 结果

- 当前工作区以 `61736793` 为基线，包含尚未提交的微信配置、回调及同步等修改；重新构建签名 Release。构建期间至安装结束，3509 个输入文件哈希保持一致。版本字段仍为 1.0.0（build 1），未为了本地安装改变商店版本号。
- 受管构建 `7ce3a0793e374f19a52cd613ade28b14` 退出 0；正式 Bundle、Team、关联域、API、微信 AppID 和签名检查通过，profile 包含本人设备。产物可执行文件 SHA256 为 `409a0565a66d3cc2fc18e4fc8b8478f60418f6c4422fa1aa6caccc4701bffccb`。
- 安装前重新导出 Application Support、Preferences、Documents；安装后、启动前再次导出。数据库 quick_check 均正常，18 表逐行内容指纹及其他业务文件/偏好一致。本轮安装前训练记录即为 0 条，安装后仍为 0 条；不以先前 74 条的旧备份覆盖本轮现场，也未替用户恢复、注销或变更账号。
- 第二次安装返回 success，安装目录已替换；正常启动命令返回 success，后续进程查询确认新版安装目录下的 CuePhys 正在运行。未通过 Xcode 注入调试参数、测试身份或会员开关。

## 安装阻塞与处理

首次安装 120 秒超时；只读复核旧包仍在、设备有线连接且已解锁。第二次安装开启详细日志后，在 Xcode 发现旧调试会话停在 SIGTERM，界面为 “Paused CuePhys on iPhone”。通过 Xcode Stop 结束该会话，界面变为 “Finished running”，第二次安装随后成功（170.848 秒）。

因此 `devicectl process terminate` 返回成功不等于调试器已释放进程；以后覆盖安装前应复查旧进程已退出，遇 SIGTERM 暂停先结束所属 Xcode 调试会话。没有重启手机、重置连接、删除 App 或调整签名。

首次启动命令把选项置于 Bundle 后被 CLI 当成 App 参数，未执行启动；保留错误日志，修正选项顺序后的 launch-r2 成功。这不是 App 启动崩溃。

## 证据与边界

- 脱敏结果：`output/latest-iphone-install-20261203/installation-result.json`、`candidate.json`、`data-check.json`、`release-identity.json`。
- 输入：`source-head.txt`、`source-before.json`、`source-changes.patch`；原构建日志和 xcresult 留在上述受管 run 的 evidence。
- 手机备份、安装/启动回执及进程信息留在输出目录的 `private/`，目录 0700，不提交、不作为普通缓存清理。
- 安装完成后通过生命周期 complete 回收本轮 work，保留所有结果及失败日志；`candidate.json` 内 appPath 是历史构建位置，不是长期安装包地址，回收回执见 `lifecycle-close.json`。
- 本次验证范围是构建、身份配置、真实安装/启动及数据保持；未重新执行功能/UI 全量回归，未验证真实微信授权成功。微信 W4 继续待本人操作反馈。
