# 封面方案 v15 · A 三球正式接入

本文件是本批最新真源，继承v14的原生保真和B亮深绿要求。2026-12-07用户选择“A吧”，即weekly-8-9最终r2 A：白球左前、黑八居中、黄白条纹9号球右后。该选择覆盖此前推荐B/等待选择状态。

## W02 范围与完成标准

1. 原封不动采用candidate-A.png替换正式trainingWeekly，保存原版与SHA。既有82张B封面保持。
2. 重核实际消费者：TrainingHomeView.weeklyProgressCard和LoginView.loginPhotoHero共用BTTrainingAtmosphere；保持其页面、遮罩、按钮及数据行为。
3. 用当前工作区源码的私有冻结副本验证：实际编译资产与选中PNG解码像素一致；默认资源名及早/日/晚遮罩合同保持。
4. iPhone17Pro与iPad11横竖：旧版/新A浅色白天对比；新A深色晚上、浅色早上和XXXL字号。两页截图、按钮可达、匿名返回。用户选择的是照片，号码保留自然姿态，不擅自正字或重绘。
5. 逐图复核球体、号码、裁切和日期/统计/操作区；差异必须以实际图片验证。浅深用App现有参数，时段使用现有只读预览override，不改用户系统设置。
6. 私有副本只增加旧图比较资源和测试入口；正式仅替换图片。回传校验、远端清理、结果及进度更新。

状态：W02完成。正式图片已替换、原始SHA备份完成；手机UI1/1、最终iPad横竖UI1/1通过，30张最终适用截图照片区审查完成。iPad宽卡修正及严格像素断言诊断见下文与结果报告。真机安装与真实第三方登录授权不属于本次。输出output/cover-redesign-20261207/weekly-final-a/。

验证判据修订：严格把PNG解码字节与UIImage资产解码字节视为完全相等不成立。本轮手机该断言失败，保留原始xcresult；独立actool编译同一选定图后，rendition摘要与实际App的Assets.car完全一致，导出图与原PNG的G/B通道仅0–1/255差，R/Alpha相同。资源身份改以源文件SHA＋独立编译产物一致性确认，真实页面单独验收，不改图追求编码字节相等。

宽卡返工：r1 iPad 实图发现左边缘半袋口被原有镜像延展拼成中间袋口；UI导航通过不能当视觉通过。正式 BTTrainingAtmosphere 的 regular 宽卡分支改采样原图6–50%空白内段，主片同步裁去左6%，接缝同源；保持三球的屏幕横坐标、图像尺寸及手机/login路径。r2仅复验受影响iPad横竖和两页状态，r1手机证据仍适用于未进入宽卡分支的路径。

收尾结果：[图册](../../output/cover-redesign-20261207/weekly-final-a/index.html) · [完整验证与边界](../../output/cover-redesign-20261207/weekly-final-a/RESULTS.md)。手机r1、iPad首轮r1与最终r2均保留原始执行结论；不混称全部测试通过。正式Swift仅宽卡取样修正，其余消费者保持。
