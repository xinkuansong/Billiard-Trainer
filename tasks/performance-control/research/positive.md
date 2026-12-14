# 球球碰撞能否严格证明没有可接受的根

2026-12-14 · 独立筛查，不改求解器或 App。现有[检测入口](../../../CuePhys/Core/Physics/CollisionDetector.swift#L68)使用真实四次方程及完整时间窗。每一个非退化分支都在[原求根器](../../../CuePhys/Core/Physics/QuarticSolver.swift#L302)里精修并核对相对残差。不能用无限直线与球距离作唯一判断。加速度、转向、浮点残差以及未解析的临界接触仍可能产生原式认可的根。

## 可验证的排除条件

世界米制，X、Z 是水平方向，Y 向上。使用原三维差 p、v、a，严格沿用原式 P(t) = |p + vt + at²/2|² − (2R)² 展开得到的五个 Double 系数。原检测只返回 0 < t ≤ T 的精修根。只在原式四次项 ≥ 1e−12、T 为 0 到 64 秒、各系数有界时尝试。对所有 t ∈ [0,T]，若能证明

P(t) − 0.00011 × (1 + |a₄|t⁴ + |a₃|t³ + |a₂|t² + |a₁|t + |a₀|) > 0，

则即使考虑原式对近根的接受规则，也超过原式 0.0001 × max(1, 各项绝对值) 的容许残差。不能只证严格正值。这里不调整原式容差，扩大外侧的保留范围。实际原式所有非退化分支都调用 refineRoot，后续排序与去重不新增数值。退化、无穷、越界、不确定均保留原代码。原正碰撞缓存、初始触碰和额外兜底一概保留。

代入 t = T·u，u 在 0 到 1 之间。对上述差多项式求 5 个 Bernstein 系数，基函数非负且和为 1，因此所有系数大于保护量即可排除。否则按 de Casteljau 在一半处分割，同样要求左右都能排除。最多六次二分。保护量取 1e−10 × (1 + 原式各项在 T 的绝对值之和)，覆盖整个区间的浮点运算舍入。参考 [Farouki 的 Bernstein 基综述](https://faculty.engineering.ucdavis.edu/farouki/wp-content/uploads/sites/51/2021/07/Bernstein-polynomial-basis.pdf) 及[多项式值域的凸包方法](https://cfuenfzig.lima-city.de/Publications/PolytopeBasedComputationOfPolynomialRanges_CAGD2012.pdf)。原式相对残差、时间窗和提前排除判据来自本仓库。并未把论文中的速度当作本项目收益。

## 初筛

零加速度、近退化、切向、贴球、曲线反向、有限时窗、三维分量、临界轴向和固定伪随机。任一 Float? 位模式不同即停。12 轮独立函数 AB 和 BA，中位省时 > 5% 且 > 2 倍同版绝对漂移，正反均快、P95 不退才验证整杆。使用同一真实 16 球完整预测对照，同一[整杆判据](rail.md)。

## 初筛结果

[筛选程序](positive.py) · [保守分支](positive.swift.in) · [固定输入](positivebench.swift.in) · [原始记录](../../../output/local-test-runs/32d7feb66fe0440f83a80b69aeb91c5c/evidence/raw.json) · [配对统计](../../../output/local-test-runs/32d7feb66fe0440f83a80b69aeb91c5c/evidence/score.json)

Swift -O 独立程序，使用生产原函数、原四次方程和原正根选择。57,600 条临界输入及 65,536 条伪随机共 123,136 条，命中 9,702 条，结果和 Float 位模式全部相同。在后组单独用计数版核对，排除 58,593 次。计时去掉计数，独立函数配对中位减少 77.21%，AB 和 BA 为 77.41% 和 77.08%，同版绝对漂移 1.25%，P95 每批 27.79 → 6.41 ms。输入里有非共面构造，未据此声称任何真机成绩。

整杆机械对照的三个附加组中，middle-capture 只有母球且无障碍球。该组是绝对不命中对照，要求两臂球对计算调用均为零。其他各组均要求调用数相同且大于零。其余条件沿用[直库整杆判据](rail.md)，包括单球对照的 P95。
