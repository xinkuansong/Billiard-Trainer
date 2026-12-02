# 瞄准特写朝向原生审查（DR-489）

2026-12-02，北京时间。范围：沿实际出杆方向显示特写；TP16/17/22/23/27/35局部复核。设备：Mac mini受管iPhone 17 Pro / iOS26.2。

## 实际画面

- 改前第一组第一人称：来线及虚拟母球位于1号球上方；同组第三人称在下方，复现随俯仰翻转。
- 改后第一组第一/第三人称：来线均从下方进入，虚拟母球在左下，碰后路线偏左；换相机不再改变内部方向。
- 改后第二组第一/第三人称：当前目标为2号球，近直球来线在下，轻微左右关系保持；没有为了修第一组把本来正常的球形翻倒。
- 两组2D晚帧原图均已打开：按住方向条3.4秒、既有自由模式提示退场后，特写出现且来线从下向上。XCTest早期2D截图发生在提示仍在时，按原避让规则不显特写，未计为正向视觉证据。
- 六个相机/球形状态的松手收起断言通过。准度和扎杆/跳球两项方法通过，证明其现有交互断言；它们部分截图无特写，不作为方向视觉通过证据。

## 证据

根目录：`output/aim-closeup-heading-20261202/`。

- 改前：`before-r2/attachments/`；改后：`after-r4/attachments/`。
- 两组2D有效晚帧：`after-r4/evidence/held-input/held-00.png`、`held-03.png`（simctl原生方向，未加工）。
- [改前第一人称](../../output/aim-closeup-heading-20261202/comparison/before-shot-closeup-0-first-person-held.png)、[改后第一人称](../../output/aim-closeup-heading-20261202/comparison/after-shot-closeup-0-first-person-held.png)、[改后第三人称](../../output/aim-closeup-heading-20261202/comparison/after-shot-closeup-0-third-person-held.png)。命名副本与XCTest导出原图字节一致。
- 最终源码指纹35d1d6d…；六个生产文件与本地工作区字节一致。完整构建通过。64个宿主方法及3个原生方法最终通过；首轮2失败、旧菜单测试修正及原样异步通知复验详见[任务记录](../table-page-adaptation/AIM-CLOSEUP-HEADING-20261202.md)，非单轮67/67。

## 边界与收尾

方向/左切/右切/擦边/相切距离由72方位×4偏移共享几何回归覆盖，画面复核未外推每页逐一原生验收。真机、iPad和用户观感未验。证据已回传，所有本任务队列complete，临时设备、构建及无引用远端快照均已按生命周期收尾。未安装手机、未发布。
