# 三页构图样稿结果

最新：2026-12-08 r7整组三页已完善，分离角沿用用户确认的r6；仍为整组效果预览，未接入正式引导页。最新图册位于 `output/onboarding-composition-20261207/ensemble-r7/review/index.html`。方案见 PLAN.md，失败与修订过程见 EXECUTION.md。以下保留逐轮记录。

- 瞄准：选择 aim-a，低位偏侧近景，母球在前；原生假想球圆环保留，去掉遮挡目标球的半透明球体。
- 分离角：选择 separation-a，斜俯视局部；高／中／低杆三条真实引擎轨迹前段。部分路线向画面外延伸，表示局部方向，不是完整走库路线。相较其他两页，教学可读性优先；进一步收紧构图可等本轮观感反馈。
- 清台：选择 clearance-b，前景母球与目标球形成纵深，右上角保留同球位俯视图。仅为练习摆球，不声明已求出整套清台答案。

材质沿用亮深绿B与暗球房；模型、球号自然朝向、UV、杆头保持。页面是离线排版预览，原图来自原生SceneKit；旧图按现行IntroArtwork裁切复现，不称本轮App运行前后截图。

验证：Mac mini / iPhone17Pro / iOS26.2，r3原生采集1通过、0失败、0跳过；共7个机位输出，球位边界与入镜、原生网格/UV/材质绑定不变检查通过；分离角两机位各三条轨迹已核有真实碰球；清台三个机位球位完全一致。四个正式Intro插图SHA保持，未修改OnboardingView或IntroPresentation。图像及三页缩略排版已目视检查。

旧r2构建通过、测试因采集夹具aim空值崩溃，原始失败留档；修订未放宽测试。真机、iPad实际引导布局、无障碍与交互尚未验证，因为本轮未接入正式页面。

展示：`output/onboarding-composition-20261207/review/index.html`；三页总览与逐页前后对比在同目录。证据：`remote/evidence/test-summary.json`、`artwork/*-validation.json`、`review-audit.json`。正式采集完成后已执行complete收尾，具体回执见complete-r3.log。

## 2026-12-08 分离角补充完成（r4样稿）

第二张现已补齐原生二维假想球台面圆环、母球至假想球瞄准实线、目标球至袋口进球虚线（不向目标球后方延长）。机位、球位、配色与高／中／低杆三条原生轨迹保持；轨迹JSON与r3逐值相等。假想球2R位置、辅助节点可见和无实体球检查通过，模型与UV不变。Mac mini iPhone17Pro/iOS26.2构建及定向采集1/1通过；前后对比及三页排版预览已目视核对。正式四张Intro素材SHA保持，未接入生产页面。

最新预览：`output/onboarding-composition-20261207/separation-assists-r4/review/index.html`；前后图`assists-before-after.jpg`，原生图及xcresult在该轮remote/evidence，审计见audit.json。已执行complete回收远端临时资源，回执complete.log。当前仍为用户评审样稿。

## 2026-12-08 分离角视角放平、扩大球桌范围（r5样稿）

按用户“太局部、视角更平、看到球桌更多”的反馈制作两个原生机位：A俯角26.57°、FOV42°；B俯角17.57°、FOV38°，上一版俯角47.50°。两版均后移并降低视角，露出台边、袋口和桌体。目视建议A：台面空间更完整，同时三条走向仍有区分；B更平，但球与假想球更小，背景占比更大，路线投影更挤。此为建议，尚未作为用户选定结果。

原生构建与采集1通过、0失败、0跳过（Mac mini / iPhone17Pro / iOS26.2）。两机位二维假想球2R、瞄准线与进球线可见性通过；三条轨迹JSON与r4逐值相同，网格、UV和贴图绑定检查通过；四张正式Intro素材SHA保持。画面及页面缩略排版已目视检查。页面对比仍为离线排版，未替换正式Intro，未执行真机或iPad页面验收。

最新预览：`output/onboarding-composition-20261207/separation-camera-r5/review/index.html`；三列机位对比`camera-options.jpg`，页面预览`page-options.jpg`。本轮审计`audit.json`，原生图与测试证据在`remote/evidence`，收尾回执`complete.log`。

## 2026-12-08 近袋补充三颗落袋球（r6样稿）

按用户反馈，在r5 A机位的近袋pocket_5补原生1、3、9号球，位于开口袋网下方接球架的3个实际槽位。机位、亮深绿B、母球和8号教学球、二维假想球、瞄准线／进球线以及三档碰后路线保持。原生球号朝向未旋转。

Mac mini / iPhone17Pro / iOS26.2：构建通过，testIntroSeparationPocketResidents实际1通过、0失败、0跳过。3颗球均有原生杆架支撑，球间距2R；实测球体与近袋网格最大侵入0.816mm，在既有1.5mm资产容差内，不宣称几何零侵入。原模型网格、UV、贴图绑定和变换保持，三档轨迹JSON与r5完全相同。正式四张Intro SHA保持，未替换生产资源。

已目视检查整图、袋口放大与离线页面排版：三球完整可辨，贴合接球架；原教学球与辅助线无遮挡。仍为样稿，页面是离线排版，不是App实页截图；真机及iPad未测。

产物：`output/onboarding-composition-20261207/separation-pocket-r6/review/before-after.jpg`、`pocket-a.png`、`pocket-detail.png`、`page-preview.png`；完整预览index.html。审计audit.json，原始证据remote/evidence，远端收尾回执complete.log。

## 2026-12-08 三页整组完善（r7）

用户确认r6近袋三球版本。本轮保持分离角r6插图逐字节相同，完善瞄准与清台取景后统一呈现三页整体。

- 瞄准选aim-mid：机位较r3拉开，完整呈现两球、二维假想球、瞄准实线及目标球至袋口的进球虚线；相较更远候选，球与假想球在手机预览中更清楚。
- 分离角：用户确认的r6 A机位，前景接球架1/3/9号球保持；不把本轮重复排版算成新一次原生采集。
- 清台选clearance-wide：五球前后展开，可见更多台边与袋口；同球位俯视小图缩小上移至背景区，给远端袋口留空。并未生成或宣称已解出清台球序。

三张统一1200×1400插图画幅、亮深绿B、暗球房和页面插图区节奏。球号自然朝向、真实模型和UV保持。当前范围是瞄准/分离角/清台三个既定页面（第1、2、5页），未修改其余第3、4、6页。

原生验证：Mac mini / iPhone17Pro / iOS26.2，构建与testIntroEnsembleRefinement实际1通过、0失败、0跳过，共4个机位输出；完整球体入镜、原网格/UV/贴图/变换不变、瞄准2R假想球及辅助线可见检查通过。清台3D候选与r3俯视图5球位置逐值相同，r6分离角插图SHA一致。正式四张Intro SHA保持。已目视检查四个候选、整组三页、插图与清台小图位置。

整组图：`output/onboarding-composition-20261207/ensemble-r7/review/three-pages.jpg`；纯插图`three-artworks.jpg`；图册index.html可切换上一轮样稿，逐页comparison.jpg并列对比。每页原尺寸page.png与art.png保留，出处及SHA见review/provenance.json，验收audit.json，原始证据remote/evidence，远端收尾complete.log。

边界：当前为原生插图＋离线页面排版，不是正式App实页截图；未替换正式资源或改引导交互，真机/iPad裁切及原生UI未验。下一步按整组反馈定稿，并在正式接入时核验IntroArtwork比例与跨尺寸页面，不能把离线排版当作已落地。
