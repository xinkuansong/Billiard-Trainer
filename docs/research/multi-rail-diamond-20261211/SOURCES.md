# 来源与论断台账

查询日期：2026-12-11、2026-12-12。以下为第一方教学/技术资料；记录链接与定位、中文概括，不复制完整原文。R1已完成关键编号图核对，10份PDF保存版本哈希，具体页面与显示限制见[R1证据](R1-EVIDENCE.md)。综述见[方法地图](R1-METHOD-MAP.md)。

## S01 Corner-5 原始公式与编号

- 作者：David G. Alciatore（Dr. Dave）。标题：TP 7.2 — Corner-5 three-rail diamond system formulas。文内首次发布2003-07-11，修订2014-09-02。
- [原文](https://drdavepoolinfo.com/technical_proofs/TP_7-2.pdf)，PDF第1–3页。
- 支持：传统编号`T=D-F`；另一编号`T=D'/2-F+1`；同一物理路线换编号会改变算式复杂度。D是出发方向数，F是第一库瞄准数，T是第三库目标数；使用顺塞并瞄穿颗星。
- 不支持：以母球平面坐标直接替代D；将瞄穿颗星的位置当作库鼻实际接触点；把该算式视为任意杆法下精确动力学定律。

## S02 Corner-5 速度、旋转与适用边界

- 作者：David G. Alciatore。标题：VEPS GEMS — Part XIII: Corner-5 System Adjustments，Billiards Digest，2011-01。
- [原文](https://drdavepoolinfo.com/bd_articles/2011/jan11.pdf)，PDF第1–3页（速度与顺塞），第3–5页（起点变化与第四库修正）。
- 支持：滚动母球配顺塞；所示轨迹中，两次反弹的影响有部分抵消，第三库目标在一定范围速度/顺塞变化下相对稳定；第四库方向及到达位置更明显受速度、剩余旋转和出发方向影响。
- 不支持：任意库序、高低杆、反塞、抬杆及台况均有同等补偿；每条路线每一库都稳定。文章所述稳定不是本项目的定量误差验证。

## S03 Plus 两库系统与基准校准

- 作者：David G. Alciatore。标题：VEPS GEMS — Part VIII: Plus System Intro，Billiards Digest，2010-08。
- [原文](https://drdavepoolinfo.com/bd_articles/2010/aug10.pdf)，PDF第1页（短库编号与位移），第2–4页（基准球及速度/顺塞影响）。
- 支持：短库先行的两库路线，用特定短库编号表示沿长库的路线位移；滚动配顺塞；参考球用于找适合当前台况的速度/旋转组合。该基准路线中，速度和塞量变化会造成不同方向的目标偏差。
- 不支持：所有两库路线统一“加2”；将本例修正方向推广成任何路线的一般结论。
- [作者系统入口](https://drdavepoolinfo.com/faq/bank-kick/plus/)：列出介绍、修正、例题及中点平移视觉替代。12-11尝试`2010/sep10.pdf`失败；12-12找到正确`2010/sept10.pdf`并读取，见S06。

## S04 两库中点平移及真实滚动修正

- 作者：David G. Alciatore。标题：Billiard University (BU) — Part IX: Kicks，Billiards Digest，2014-04。
- [原文](https://drdavepoolinfo.com/bd_articles/2014/april14.pdf)，PDF第2–3页。
- 支持：两库中点平移提供视觉参考；实际需要随台况、速度、塞量与角度修正；滚动反弹后曲线影响等角模型的使用。
- 不支持：纯几何平移在所有实台条件下精确成立。

## S05 击球参数定义

- 来源：pooltool官方文档，[Hello World / Cue参数](https://pooltool.readthedocs.io/en/latest/getting_started/hello_world.html)。
- 支持：杆速V0、水平方位phi、抬杆角theta、左右/高低打点a/b的建模约定；V0指球杆触球速度而非母球初速。
- 不支持：未经读取本项目代码就声称其使用完全相同的冲量模型、单位或打点范围。

## S06 Plus联合修正与边界

- David G. Alciatore，VEPS GEMS — Part IX: Plus System Adjustments，2010-09。[原文](https://drdavepoolinfo.com/bd_articles/2010/sept10.pdf)，PDF第1–3页。
- 支持：基准杆法在极端瞄准数处需随台况修正；含改瞄点避袋口并增加顺塞补偿的具体例子。不支持推广成任意路线的固定塞量换算。

## S07 Corner-5出发方向与实际库数

- David G. Alciatore，VEPS GEMS — Part XI: Corner-5 System Intro，2010-11。[原文](https://drdavepoolinfo.com/bd_articles/2010/nov10.pdf)，PDF第1–5页。
- 支持：出发数由通过母球的瞄线读取；可在第三库前碰球形成两库解球；近库目标和离库目标处理不同。该文的台型比较不是中八验证。

## S08 Corner-5本台基准

- David G. Alciatore，VEPS GEMS — Part XII: Corner-5 System Benchmark，2010-12。[原文](https://drdavepoolinfo.com/bd_articles/2010/dec10.pdf)，PDF第1–6页。
- 支持：用当前球桌的参考路线处理第三库之后的目标；不能把开伦基准未经检验直接搬到有袋台。校准一条线不证明全部起点同样准确。

## S09 墙上点

- David G. Alciatore，VEPS GEMS — Part XIV: Spot-on-the-Wall System，2011-02。[原文](https://drdavepoolinfo.com/bd_articles/2011/feb11.pdf)，PDF第1–6页。
- 支持：参考球路和远处视觉点形成近似瞄准方法；汇聚关系及效果需检验，不是所有路线精确共享一个点。

## S10 FFB简明Diamond教学页

- Fédération Française de Billard，Louis Edelin，Initiation au système Diamond，2009，fiche technique n°8。[原文](https://m.ffbillard.com/ext/telechargement.php?id=22374&m=1)，1页。
- 支持：出发/到达库鼻读数、第一库穿标记、指定击球条件。数字字形渲染不完整，整张编号图未宣称通过；以S11清晰图核验主要读数定义。

## S11 FFB系统教材与延伸限制

- Fédération Française de Billard，Marc Massé、Louis Edelin，Programme d’évaluation, d’apprentissage et d’entraînement — Billard carambole, 3 bandes, Niveau technique 1，第二版2020。[原文](https://www.ffbillard.com/ext/telechargement.php?id=151)，相关章节PDF第148–160页，具体目视页见证据表。
- 支持：50点体系的读点合同、第三/第四库对应随起点及台况变化；末段提到五库替代。未提供本研究已验证的任意五库公式；不宣称通读全书。

## S12 Tor Lowry独立基准校准教程

- Tor Lowry / Zero-X，Three Rail Kicking System。[网页](https://www.zerox-billiards.com/free-pool-lessons/three-rail-kicking-system)，2026-12-12读取。
- 支持：实际球桌上确定基准再检查不同出发线。其依赖前置两库编号，本轮未完整核验该体系，不与S01或S11直接混算。

## 论断清单

| ID | 命题 | 性质/依据 | 本研究验证状态 |
|---|---|---|---|
| C01 | 颗星编号可把一类路线压缩成简单加减关系 | 既有系统，S01/S03 | R1原文与关键编号图已核对；非全变量物理证明 |
| C02 | 某些Corner-5路线第三库对速度/顺塞有部分抵消作用 | 来源结论，S02 | 尚无本项目模拟/实台复核 |
| C03 | 相近第三库目标不保证第四库/停点接近 | 来源结论，S02 | 尚无本项目量化 |
| C04 | 用“公式+典型形式+变化规则”组织更便于普通玩家学习 | 用户目标与教学假设 | 待读者理解和迁移验证 |
| C05 | 可在保留全变量下得到简洁的补偿关系或分段规律 | 研究目标 | 未证明，允许失败/分域结果 |
| C06 | 图示四库的递推位置关系 | 自行几何草稿，DISCUSSIONS G01 | 两组代数核算，不是颗星/物理通式 |
| C07 | 相似算式的不同版本可采用不同读点位置 | S01/S11原图 | R1已核对；不可只按倍率换算 |
| C08 | 改瞄点并加塞可在特定Plus例中补回目标 | 来源例，S06 | 已核原文原图；本项目未复现 |

## 已有本地相关研究

[2026-10-20 颗星估角与分点瞄准研究](../../../research/diamond-aiming-20261020/REPORT.md)研究的是估角/厚薄判断，和本次多库反弹不同。已读报告头部及结论：其提醒数学简单不等于真人快速准确。本轮不复用其测试数量作为多库验证，也不改旧研究。

## 下一轮补查

R2继续几何与编号推导；R3补碰库摩擦、旋转与滑滚状态模型。后续必须补中式八球台验证、完整五库实例和普通玩家执行误差。R1已有独立机构与教练来源，但不称为所有流派共识或穷尽综述。
