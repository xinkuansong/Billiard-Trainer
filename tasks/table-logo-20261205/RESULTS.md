# 球桌 Logo · V2正式接入（2026-12-06）

## 正式资源接入

用户已确认“可以的，不错，替换到app正式资源吧”。本轮仅接入批准V2：六袋口现有Q形Logo在上、CuePhys在下；桌侧保持H文字与网址。

- 正式资源：`CuePhys/Resources/TableBranding/TableBrandingMesh.json`、`TableBrandingMask.png`；生成真源：`scripts/table-branding/layout.json`和`artwork/PocketLogo.png`。
- 18处投影合并为12区域，运行时仍为1桌侧＋6袋口节点；288个三角形，遮罩1024×1024，JSON＋PNG共246467字节。原USDZ、物理几何、Logo形状未改。
- 五桌款：炭黑/樱花浅皮革使用品牌绿，经典/象牙深皮革使用浅色墨，胡桃使用深色墨；持久角色底色用深色墨，清除后恢复当前桌款色。
- 独立Blender进程重建的两份正式资源逐字节一致；六处桌侧顶点/法线完全相同，UV只按图集高度变化做等价换算。[资产证据](../../output/table-logo-20261205/integration/asset-verification.json)。
- 原文件保存在 `output/table-logo-20261205/integration/before/`；批准候选与V1历史全部保留。
- 完整`build-for-testing`通过。iPhone13 / iOS26.3.1：Logo专项3/3、设置换肤/保存/两训练入口UI 1/1通过。SE3 / iOS17.0：Logo换肤/角色恢复/2D路径2/2通过。
- 扩展袋口套件14项最终12通过、2项既有失败：前景遮挡应阻止点选（第106行）、Silu开球取消恢复目标（第373行）。在仅还原本轮前的两Swift文件与两贴花资产的A/B基线中，两断言再次失败；未修改这些测试断言或相关业务代码。
- 首轮另有序列测试缺素材：冻结快照不含content目录。补入原c060/c042三份JSON并记录SHA后，同一测试1/1通过。原失败xcresult保留。
- 35张五桌款原生整桌/桌侧/角袋/中袋/单角色/双角色/清除图已审；几何贴合、图文完整、清除恢复正常。七张实际UI图另审：两训练入口风格正确；设置页部分截图仍呈前次渲染帧，不能以AX标签通过替代五款设置预览视觉验收，本轮不扩改其按需渲染。详见[视觉记录](../ui-reviews/UR-20261206-TablePocketLogo.md)。
- 未安装用户真机、未发布；iPad与真机性能未测。

局部规范复核：TP08按本次用户批准调整；TP14继承袋口角色/点选与清除；TP16继承2D与临时俯视隐藏；TP35按功能、原生视觉、真机分别记录。页面布局与其余合同没有本轮变化，不启动整页迁移清单。


### 证据与复现

临时模拟器租约已由入口释放，受管工作目录状态`reclaimed`，测试结果包、源码指纹和截图保留；原失败退出码不改写。

- 受管运行：`output/local-test-runs/d04babd258624a439c6058b6b641ce29/evidence/`。`build.xcresult`、`native26.xcresult`、`native17.xcresult`、`archive-fixture.xcresult`、`before-logo-baseline.xcresult`及各summary保留。首轮18项15通过/3失败，不冒称全绿。
- `source-manifest.json`绑定4857个冻结文件；`additional-fixtures.json`是补充三份原始素材；`baseline-variant.json`明确A/B仅替换本次四文件；`final-source-restored.json`及`production-still-matches-tested-source.json`确认恢复及当前生产一致。
- `packaged-assets.json`：实际包中网格和USDZ逐字节相同；PNG经Xcode优化编码不同，但1024×1024解码alpha完全一致（`packaged-alpha.txt`）。
- 首轮测试已结束后，Xcode附加模拟器diagnose仍运行3分钟；只终止所属诊断helper，测试xcresult正常归档。原过程见`diagnostics-stop.json`；没有终止测试用例或改写失败。基线诊断自行结束。
- [原生角袋近景](../../output/table-logo-20261205/integration/native/branding-charcoal-pocket.png) · [标准款七态](../../output/table-logo-20261205/integration/native/contact-charcoal.jpg) · [原始附件索引](../../output/table-logo-20261205/integration/native/index.json)。

## 已批准V2候选：只保留袋口 Logo

用户认为侧边不加更好，确认先制作“袋口上下组合、桌侧原文字、网址原样”的新候选。V1保留历史，以下旧V1内容不代表当前方向。

- [V2整桌](../../output/table-logo-20261205/v2-pocket-only/candidate-whole.png) · [V1／V2对比](../../output/table-logo-20261205/v2-pocket-only/v1-v2-comparison.png)
- [角袋](../../output/table-logo-20261205/v2-pocket-only/candidate-corner.png) · [中袋](../../output/table-logo-20261205/v2-pocket-only/candidate-middle.png)
- [独立候选](../../output/table-logo-20261205/v2-pocket-only/candidate.blend) · [验证](../../output/table-logo-20261205/v2-pocket-only/verification.json)
- 袋口位置、尺寸、配色与V1逐参数相等；删除候选桌侧图形和横向组合，六处桌侧区域恢复原H字标（含两处网址）。同机位、灯光、样本数、输出尺寸。
- 干净进程与当前USDZ核对两主网格顶点／面／世界变换一致，12处袋口图形／英文投影70926/70926采样通过；六处原桌边区域启用，纹理已打包。渲染及验证退出0；整桌与对照图已目视。
- 此为批准前的标准款Blender候选证据；用户现已授权正式接入，最新状态见上节。

## 历史 V1


历史状态：当时独立候选已出图、未接入App；随后由V2取代。

用户认可方向：袋口上 Logo／下 CuePhys，桌侧左 Logo／右现有品牌文字，网址独立。当前授权为先做一版看效果，不覆盖正式资源。

## 产物

- [整桌原版与候选](../../output/table-logo-20261205/v1/overview-comparison.png)
- [角袋、中袋、桌侧原版与候选](../../output/table-logo-20261205/v1/details-comparison.png)
- [独立 Blender 候选](../../output/table-logo-20261205/v1/candidate.blend)
- [参数与表面采样](../../output/table-logo-20261205/v1/manifest.json)
- [独立验证结果](../../output/table-logo-20261205/v1/verification.json)

## 内容与边界

复用 App 当前 BrandLogoMark SVG 和批准的 H 字形。标准炭灰桌款、浅米皮革：袋口图形与英文均品牌深绿；桌侧组合深棕。六袋口分别按朝外方向投影，角袋图形宽36mm／英文58mm，中袋32mm／50mm，图形中心源Z=-51mm、英文中心Z=-76mm；侧边保持原文字大小，左右组合整体居中。r1图形中心Z=-48mm，目视后下移3mm留出缝线间距，原轮保留。

源模型为当前正式 ModelTrial20261010_TaiQiuZhuo.usdz，SHA256 73e43df002f07637656b767fdc105033d10f0d764f6d91aa7a5276cf1c885fb6。源空间米制X长边／Y短边／Z上；复用已验证H独立场景与摄影棚灯光。Blender4.5.6、Cycles Metal、32 samples、1600×1000、AgX、曝光-0.65。对照双方机位、光照、材质相同，仅切换标识。

本轮直接核查共享 TableBranding、TableAppearance、PocketLeatherMarker 与2D隐藏接线；未采集实际App页面。复用旧离线摄影棚作为排版评审，台呢和皮革照明不代表当前App逐像素外观。未替换正式USDZ／字标／Logo，未构建、安装或提交。

## 局部规范判定

| 条款／依赖 | 判定与本轮状态 |
|---|---|
| TP08 共用3D桌外品牌 | 按业务调整的候选：袋口上下、桌侧左右；未批准接入前现行H合同仍有效 |
| TP06 袋口角色与选中 | 继承；当前仅普通皮革候选，单色／双色／脉冲未运行验证 |
| TP16 视角转换 | 继承2D与临时俯视隐藏；正式源码不改，本轮未跑App |
| TP19 外观偏好 | 继承桌款选择；当前只打样标准款，其他四款未出图 |
| TP35 证据层级 | 离线几何／表面投影通过、8张原图与2张对照目视；原生功能、真机、用户认可均未完成 |

## 实际验证

干净进程导入当前USDZ后，对比候选 Plane_001／Plane_007 的顶点、面索引与世界变换，完全一致。20处图形／文字区域启用，2处独立网址保留，旧被替换印标关闭，119126/119126个墨迹采样命中指定材质与朝向，所有文件纹理已打包。Blender脚本退出0。生产品牌相关路径git status为空。

已打开检查整桌、角袋、中袋、侧边候选及最终近景对照。候选是材质投影，App后续可延用曲面贴花机制，但未生成正式贴花资源或验证移动端效果。

唯一下一步：用户审阅这一版的比例、间距与颜色；按反馈调整候选，再决定其他桌款／角色状态覆盖与正式接入。
