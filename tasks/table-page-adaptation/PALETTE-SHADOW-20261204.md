# 球库放球桌心闪影 · 2026-12-04

用户授权：进一步验证根因后修复，保留击球时阴影跟随，覆盖相关页面。当前状态：主桌与临时俯视共享修复完成，9个不同定向用例最终通过；真机未验，旧UI入口及路由门禁失败另列。

## 证据与根因

用户录像 `ScreenRecording_12-04-2026 18-10-49_1.MP4` 中页面为 P01「分离角与走位」（FreePlayView）。第二颗红色11号球放上桌时，4.600–4.650秒四帧出现桌心黑影，约67毫秒。初始隐藏球的XZ坐标为桌心。

`MobileContactOcclusion.update(usePresentation:)` 原先混用模型树的 `node.isHidden` 与展示树的 `node.presentation.worldPosition/opacity`。UI放球可发生在渲染器已获取本帧展示状态之后：模型球已可见且已移到落点，但展示球仍隐藏且停留桌心。原代码因此向台呢shader发布桌心的非零遮蔽权重。再次移除／放回也可能在旧球位产生同类闪影。

本机独立SceneKit实验用另线程异步编辑和信号量固定上述交错，实测模型坐标(0.7,0.828575,0.2)、hidden=false，而展示坐标(0,0.828575,0)、hidden=true；下一帧才统一。工程内回归进一步使用真实AngleTrainingScene、台呢材质、SCNRenderer和生产阴影更新器验证。

## 修改边界

主桌将可见性读取改为 `rendered.isHidden`，与同帧位置、透明度保持一致；保留节点脱离场景时权重归零。仍在 didApplyAnimations 回调使用展示坐标，不添加事务、延时、常驻渲染或暂停阴影。动画运动、透明度、球高、材质配方、球路和碰撞计算均沿原实现。

共用AngleTrainingScene／AngleSceneView的自由击球、教学、求解、编辑、提取、每日及普通练习会共用修复；页面没有重复实现新的阴影逻辑。临时俯视同步也发现同源问题：位置和透明度来自source.presentation，但隐藏状态来自source。补充本机原生实验在相同lock／transaction边界仍得到副本桌心坐标且oldHidden=false、correctHidden=true（`output/palette-shadow-20261204/clone-interleave.log`）。因此副本同步一并使用shown.isHidden，提取到根层的灯光也使用各祖先展示可见性。副本的updateClonedPositions仍读取已同步的模型状态、同帧提交，不等待副本展示树。共享／独立材质两条真实克隆路径新增首帧与移除回归。

## 局部规范复核

沿用现有页面卡的TP01–TP36判定，不重启整页适配。

|条款|本轮判定与检查|
|---|---|
|TP06、TP18|继承：放球、移除、重新放回；球库和合法落点规则不变。|
|TP16|继承：正式2D/3D共用阴影，临时俯视保留副本立即同步。|
|TP25|继承：运动和实际击球结束流程回归；不改开球、重打、回放状态机。|
|TP29|继承：同一渲染帧的可见性、坐标、透明度；不改几何和物理。|
|TP30|继承：不增常驻渲染，已有副本释放测试回归。|
|TP35、TP36|继承：保留改前失败、改后实测、原生图像及未验边界，更新页面卡和进度。|

## 验证与源码身份

主工作区存在其他会话修改。本轮先复制到独占APFS源目录，复制前后校验构建输入清单，再在私有目录xcodegen、冻结快照。未修改其他会话设备或占用其模拟器。Mac mini FIFO队列使用独立源、构建目录和临时设备。

- 改前快照：292c5640e92f32905365c41b9a93209b902dc14e1f6a3e25ca35696649864580；job `palette-shadow-before-20261204-r1`。
- 主桌修复r1快照：9a3df4522a2f5d5504ab3b23b2aaa41aa9d9a125ba69123d48933c1b403c573f；job `palette-shadow-after-20261204-r1`。
- 排队后撤销的r2快照：2bd4189cb53e762dce536b5cfc758d58e31076d7fdf4a65db410859cfd162a21；job `palette-shadow-final-20261204-r2`。在r1之上补临时俯视可见性同步；尚未构建／执行即被r3替代，已回传元数据并关闭。
- 页面回归r3快照：4f03d1c3abd419138cefe06af76f00296a1c9ea33f65d02590c56c09216c71a3；job `palette-shadow-final-20261204-r3`。运行7项核心与独立十页拖球、临时俯视／提取，共9项。
- 最终r4快照：a4536b60ceffbfbba8242f640e839ba635680ef1c1e4b64acdc10d58d1fd59a3；job `palette-shadow-final-20261204-r4`。与r3生产文件完全相同，只将新增克隆测试的展示状态采样移到渲染回调内，重跑7项核心。
- 新增回归：连续12／11号球首次放入、移除后异地放回、运动及淡出逐帧坐标／权重、同时间同姿态第二次渲染GPU像素比较、临时副本模型更新与脱离场景。
- 复用回归：高速球阴影逐帧与GPU比较、P01临时俯视释放、十页拖球、缩放／临时俯视／提取、每日2D/3D实际击球返回静止。

改前原生结果：iPhone17Pro／iOS26.2，实际执行3项，1通过、2失败（4个断言），符合预期；连续12／11号球均记录展示hidden=true、坐标XZ=(0,0)，但阴影权重为0.85。移除时可见展示球的阴影提前消失，重新放回旧位置又提前出现。运动／透明度原路径通过。原始xcresult已回传校验，已打开第二球首帧图，桌心确有独立黑斑。改前任务的专属失败模拟器已通过生命周期退役回收，队列构建及快照已关闭回收，失败结果原样保留。

![改前第二球首帧](/Users/song/projects/13.billiard_trainer/output/palette-shadow-20261204/before-second-ball.png)

主桌修复r1：6项核心原生回归及临时俯视／提取UI通过。十页拖球断言全部经过，旧testAfter在后续prompts的planthree.status断言失败：现行selectPaletteBall选择已有球角色，不保证该提示出现。旧每日击球测试等待dailyClearance.confirmBreak；现行该ID属于“重新开始这一局？”确认卡，不是初始进场步骤。此轮保留失败记录，不修改页面行为来满足旧测试。r1实际10项，7通过、3失败，失败结论不改写。r3新增独立十页拖球用例，原有testAfter及prompts断言保留；补验临时俯视源状态同步。r3的克隆测试有4个源展示隐藏状态断言失败：测试在snapshot返回后读取presentation，此时SceneKit已提交新状态；克隆可见性、坐标及阴影权重断言均通过。该观察时点先在本机实验复现，再将两个状态采样移到afterContact回调内，断言要求不放宽；r4重跑。r4最终7/7通过，0失败；与r3通过的2项UI合计9个不同方法最终通过。r3、r4生产代码相同，r4仅校正测试采样时点。真实手机尚未安装或复验；iPad与iOS17未跑本轮。实际每日2D／3D击球UI因上述旧入口失败而未执行到出杆，不能计为通过；击球阴影跟随证据是生产SCNAction路径的逐帧坐标／透明度、8m/s连续帧和GPU重复姿态检查。截图与模拟器不替代用户设备验证。


## 页面与静态复核

r3实际9项，8通过、1项测试观察时点失败（4个断言，见上文）。独立十页拖球用例210.264秒通过；缩放、近库、临时俯视和提取用例通过。十页终态原图均已逐张打开：planthree、angleDynamic、composer、bank、diamond、silu、separation、cushion、shot、batch；球和接触影对应，无额外桌心黑点。临时俯视原图也已查看，保留原叠层，不把本轮局部修复等同整页视觉验收。

原生主桌的改前／改后第二球首帧已对照，黑斑消失；高速球中间帧已打开检查。独立材质副本的首帧原图可用且无黑斑；共享材质副本离屏初始化首张截图为全黑，明确不作为视觉通过证据。共享副本依赖实际UI临时俯视截图及同帧可见性、位置、uniform断言，不据此宣称其离屏初始化首帧画面已验收。

主工作区7个相关源码／测试文件与最终r4快照逐字一致。工程UUID与排序因私有源xcodegen重建而不同；按target核对主App、扩展、UITests的Sources集合相同，新回归已加入主工程。私有生成工程额外包含已有PracticeReplayLifecycleTests（未被本轮选择器执行），未回写其他会话的工程引用。记录：`output/palette-shadow-20261204/affected-source-check.json`、`project-target-check.json`。

`plutil -lint`、定向diff空白检查通过。进度体积门禁初次被原有100KB超限阻挡，完整归档3条11月30日历史记录后通过（99KB、当前状态10条）。`verify-gate`未通过：RootView.swift与FreePlayView.swift的路由签名漂移；对照本轮改前冻结源，签名已相同地偏离基线，非本次Core/Scene修复引入。没有改签名绕过门禁，证据为`verify-gate.log`与`route-gate-drift.json`。


## 最终结论与资源

- 环境：Mac mini，Xcode26.2，iPhone17Pro／iOS26.2模拟器。r4完整构建成功，7/7核心方法通过；r3十页拖球与临时俯视／提取两项UI通过，共9个不同方法最终通过。
- 连续12／11号球的错误首帧阴影权重从0.85归零；真实显示后落点阴影仍为非零。移除后重放、运动／淡出、高速球（8m/s、120Hz采样）、GPU同姿态重复渲染≤3像素通道差、副本立即更新与释放均通过。
- 共享改动覆盖使用MobileContactOcclusion的所有场景，实际逐页UI覆盖限上述10入口；其他普通练习、空间练习等为共用代码覆盖，未逐页重跑。用户手机、iPad、iOS17及全App回归不在已通过声明中。
- 原始结果与附件：`output/palette-shadow-20261204/{before,after-r1,final-r3,final-r4}`；取消但未执行的r2仅保留元数据。失败结果不改为成功，观察点修正与旧入口失败均保留。
- 本地旧4套源码bundle已回收；最终快照保留在`tmp/palette-shadow-final-r4-bundle`（已完整verify）。原始manifest及差异文件在`output/palette-shadow-20261204/source-deltas`，未变化文件哈希与最终快照相同，可重建各轮输入，不丢失改前证据。

最终r4第二球首帧与运动终态原图已打开复核；桌心无额外黑斑，淡出球和接触影保持对应。

![修复后第二球首帧](/Users/song/projects/13.billiard_trainer/output/palette-shadow-20261204/reveal-_11-first-frame.png)

全部队列任务已收尾，专属临时模拟器已释放／回收，远端源码及构建按收据回收。r4首次导出时xcresulttool改变分析副本database.sqlite3，complete因证据哈希不符拒绝；已重新回传至`final-r4-original`、逐文件SHA256核验并完成关闭，原失败日志保留，修改过的分析证据副本已删除。r4权威原始结果为`output/palette-shadow-20261204/final-r4-original/evidence/tests.xcresult`；`final-r4`仅保留图像、summary及过程记录。本地私有可写源已删除，最终sealed bundle保留。
