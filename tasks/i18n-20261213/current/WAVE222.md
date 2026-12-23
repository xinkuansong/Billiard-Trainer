# 222D · 提前填入编辑内容，仍复现，已撤回

基于[218D](WAVE218.md)，确认详情导航与该版相同，仅把补记表单从出现后再回填改为创建时带入记录。[唯一修改文件](../../../output/i18n-20261213/wave64/222D/overlay-zdbg.json)。未更改表单输入、可选日期、等待时长或存储逻辑。

ZDBG 快照 a1058f090b，iPhone SE 第三代、iOS 17.0。[四项单测通过，两项界面失败](../../../output/i18n-20261213/wave14/review-zdbg/tests.json)。[六组截图与控件树](../../../output/i18n-20261213/wave14/review-zdbg/index.html)最后到详情页。点编辑后事件循环未空闲，等不到时长输入框。随后一项在设置竖屏时超时。[原屏](../../../output/i18n-20261213/wave64/222D/lock.png) · [线程采样](../../../output/i18n-20261213/wave64/222D/stall-17.txt)。原始失败已[校验](../../../output/i18n-20261213/wave14/remote-zdbg/fetch-verification.json)并[归还任务目录](../../../output/i18n-20261213/wave14/remote-zdbg/cleanup-receipt.json)，未复用失败设备。

已撤回提前回填的试验。下一轮检查详情页的关闭动作依赖，参考 [FL-225](../../FAILURE-LOG.md) 的 iOS 17 导航失效先例。此先例仅提供排查方向。
