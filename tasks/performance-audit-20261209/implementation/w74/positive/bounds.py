"""W74-04. Read saved evidence, check source identity and scalar inequalities only."""
from fractions import Fraction as F
from hashlib import sha256
from math import comb
from pathlib import Path
import json
import subprocess

if not __debug__:
    raise RuntimeError("Run with assertions enabled")
root = Path(__file__).resolve().parents[5]
ph = root / "CuePhys/Core/Physics"
research = root / "tasks/performance-control/research"
run = root / "output/local-test-runs/32d7feb66fe0440f83a80b69aeb91c5c"
ev = run / "evidence"
def sha(text):
    return sha256(text.encode()).hexdigest()
def read(name):
    return json.loads((ev / name).read_text())

artifacts = {name: sha256((ev / name).read_bytes()).hexdigest()
             for name in ("input.json", "main.swift", "raw.json", "score.json")}
manifest = json.loads((run / "run.json").read_text())["evidence_sha256"]
assert all(manifest[k] == value for k, value in artifacts.items())
assert artifacts["main.swift"] == read("input.json")["generated"] == "db72a2cbe23b29955949f2bba183a847e26b2338d967717a810e80f113c7b0d7"
main = (ev / "main.swift").read_text()
raw, score = read("raw.json"), read("score.json")
counts = {k: v for k, v in raw.items() if k != "records"}
assert counts == dict(checked=123136, calls=65536, hits=9702, boundaryHits=5530, avoided=58593)
assert len(raw["records"]) == 48 and score["passes"]

det = ph / "CollisionDetector.swift"
ref = "c9a35029451b7648a63532272dfed29173fceeea"
old = subprocess.check_output(["git", "show", ref+":"+str(det.relative_to(root))], cwd=root).decode()
assert sha(old) == "3cc684c24121c775dc93bbb12b3402f96c9535b1658e777bcc3abc82fc5876aa"
live = det.read_text()
solver = (ph / "QuarticSolver.swift").read_text()
gate = (research / "positive.swift.in").read_text()
bench = (research / "positivebench.swift.in").read_text()
assert sha(solver) == "f2adc4bf3e6e98f7f2532076b877b2ce4230bdba3a329affcfe9ed7820d81cf2"
assert sha(gate) == "5c03ed6124d76b6249b288a41d0bd549532fc3428b210b5f15f323a20e0beef6"
assert main.startswith(solver.rstrip()+"\nenum Stock {\n") and main.endswith(bench)
ball, common = ("\n".join(old.splitlines()[i-1:j])+"\n" for i,j in [(68,114),(348,363)])
assert live.startswith(old[:old.index("    // MARK: - Ball-Linear Cushion Collision")])
assert live.endswith(old[old.index("    // MARK: - Helper Methods"):])
assert live.count(ball) == live.count(common) == 1
needle = "let roots = QuarticSolver.solveQuartic("
insert = "if outsideResidualBand(a,b,c,d,e,maxTime) { return nil }"
new = ball.replace(needle, insert+"\n        "+needle)
assert main.split("enum Stock {\n")[1].split("enum New {\n")[0] == ball+common+"}\n"
assert main.split("enum New {\n")[1].split("enum CountNew {\n")[0] == new+"\n    "+gate+common+"}\n"
files = [ph / (n+".swift") for n in ("EventDrivenEngine","EngineNumerics","EventCache",
          "BTPhysicsConstants","AnalyticAimModel")] + [
          root / "CuePhys/Features/KickPractice/KickPracticeRecord.swift",
          research / "positive.md", research / "positivebench.swift.in"]

# All ratios and bounds below use exact rationals (including exact binary64 literals).
rho = F(1,2**52)
eta = F(1,2**1022)
mu, tau, k = map(F, (1.1e-4, 1e-4, 1e-10))
Smax = 1 + 10**6 * sum(64**i for i in range(5))
assert (1+rho)**10-1 < 11*rho
assert 1000 * eta * 64**4 * 10**6 < F(1,10**280)
assert k*(1-16*rho) > F(99,10**12) and k*(1+16*rho) < F(101,10**12)
assert 5*32+8*10 <= 256 and 256+6*4*8 <= 512
slack = F(99,10**12)-512*rho
assert slack > 16*rho
ratio = (1-rho)*mu/(1+16*rho)-eta
assert ratio > tau

def controls(coeff, T):
    # coeff ascending. Exact model of Q for two illustrative cases, no root search.
    z = [w*T**i for i, w in enumerate(coeff)]
    s = 1 + sum(map(abs, z))
    q = [w-mu*abs(w) for w in z]
    q[0] -= mu+k*s
    return [sum(q[i]*F(comb(j,i),comb(4,i)) for i in range(j+1)) for j in range(5)]

# A strictly positive quartic that still supplies a seed accepted by refineRoot.
R, h, x = F(1,32), F(17,256), F(3,2)
delta = h*h-(2*R)**2
e,d,c,b,a = (F(9,16)+delta, F(-3), F(11,2), F(-4), F(1))
p,q,r = c-3*b*b/8, b**3/8-b*c/2+d, -3*b**4/256+b*b*c/16-b*d/4+e
assert q==0 and p<0 and p*p-4*r<0 and -p/2==(x+b/4)**2
assert ((4*a*x+3*b)*x+2*c)*x+d == 0
assert (((a*x+b)*x+c)*x+d)*x+e == delta > tau
scale = max(1, a*x**4, abs(b)*x**3, c*x*x, abs(d)*x, e)
edge = controls([e,d,c,b,a],x)[-1]
assert delta/scale < tau and edge < 0

# 3D versus XZ nil handling. Ideal decimal example, not observed gameplay.
X, Y, D, A, T = map(F, ("0.08","0.10","0.05715","0.0981","0.05"))
ctrl = controls([X*X+Y*Y-D*D,-2*X,1+A*X,-A,A*A/4],T)
gap = lambda t: X-t+A*t*t/2-D
assert min(ctrl)>F(6,1000) and F("0.00025") < gap(0) < F("0.25")
assert gap(T*18/40)>0>gap(T*19/40)
print(json.dumps(dict(
    archive=dict(run=run.name, sha256=artifacts, counts=counts, functionMedianPct=score["medianPct"]),
    source=dict(base=ref, baseDetector=sha(old), liveDetector=sha(live), solver=sha(solver),
                guard=sha(gate), ball=sha(ball), helpers=sha(common),
                liveSectionsEqualArchive=True, references={p.name:sha(p.read_text()) for p in files}),
    constants=dict(Smax=Smax, padMaxBound=float(F(101,10**12)*Smax),
                   controlErrorOverST=float(512*rho), slackOverST=float(slack),
                   forcedRatioLowerApprox=float(ratio), oldCutoff=float(tau)),
    nearMiss=dict(minP=float(delta), x=float(x), scale=float(scale),
                  residualRatio=float(delta/scale), endpointQ=float(edge)),
    separateFallback=dict(minControl=float(min(ctrl)), gaps18and19=[float(gap(T*i/40)) for i in (18,19)])
), indent=2))
