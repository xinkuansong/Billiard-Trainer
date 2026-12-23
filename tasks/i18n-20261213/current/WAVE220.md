# 220D · 记录详情改用值导航，仍复现，已撤回

对照[218D](WAVE218.md)。ZDBE 快照 b9f67c7f92，[唯一修改](../../../output/i18n-20261213/wave64/220D/overlay-zdbe.json)是将记录详情列表行里的编辑目的页移到列表外，用枚举值触发导航。未改变日期、存储、交互路径、模拟器型号和断言。

iPhone SE 第三代、iOS 17.0 仍为[四项单测通过、两项界面失败](../../../output/i18n-20261213/wave14/review-zdbe/tests.json)。[六组图与树](../../../output/i18n-20261213/wave14/review-zdbe/index.html)最后到达记录详情，点编辑后等待时长输入框超时。[卡住时的原屏](../../../output/i18n-20261213/wave64/220D/lock.png)仍为详情页。[主线程采样](../../../output/i18n-20261213/wave64/220D/stall-17.txt)可见详情和列表布局持续更新。下一项设置竖屏超时，仍未触达业务入口。[取回校验](../../../output/i18n-20261213/wave14/remote-zdbe/fetch-verification.json) · [设备回执](../../../output/i18n-20261213/wave14/remote-zdbe/cleanup-receipt.json)。

本版 [Release 构建](../../../output/local-test-runs/06411f492d1b4c9f8503af1a7e410951/evidence/build.log)通过，但未解决阻断。记录详情已逐字节恢复为 218D 的实现，保留该版系统返回名称处理。撤回时 [ZDBF](../../../output/i18n-20261213/wave64/220D/cancelled-zdbf/job.json) 尚在排队，已取消，无执行结果。下一步以 218D 为参照，只变更补记表单的初始赋值，继续使用原断言。
