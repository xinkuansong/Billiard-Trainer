import os,json,subprocess,hashlib,difflib
from pathlib import Path
if not __debug__: raise RuntimeError("assertions required")
here=Path(__file__).resolve().parent
work=Path(os.environ['QIUJI_TEST_WORK'])
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
src=Path('CuePhys/Core/Physics/QuarticSolver.swift')
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
for key,row in json.loads((here.parent/'four/evidence.json').read_text())['simulator']['files'].items():
    if key in ['QuarticSolver','CollisionDetector']:assert sha(src.parent/(key+'.swift'))==row['frozen']
for key,h in json.loads((here.parent/'load/data.json').read_text())['source']['checked'].items():
    if '/Physics/' in key:assert sha(Path(key))==h
text=src.read_text()
a=text.index('    static func boundedRealRoots(')
b=text.index('\n    }',a)+len('\n    }')
base=text[a:b]
old=base[base.index('            let knots ='):base.index('                guard fLo')]
assert old.count('value(')==3
change="""            let critical = isolate(derivative)
            var knots: [(x: Double, fx: Double)] = []
            knots.reserveCapacity(critical.count + 2)
            knots.append((0, value(0)))
            for x in critical where x > 0 && x < 1 { knots.append((x, value(x))) }
            knots.append((1, value(1)))
            var roots: [Double] = []
            for point in knots where abs(point.fx) <= tolerance(point.x) { roots.append(point.x) }
            for i in 0..<(knots.count - 1) {
                var lo = knots[i].x, hi = knots[i + 1].x, fLo = knots[i].fx
                let fHi = knots[i + 1].fx
"""
test=base.replace(old,change)
assert test.replace(change,old)==base
(ev/'candidate.diff').write_text(''.join(difflib.unified_diff(base.splitlines(True),test.splitlines(True),'before','isolated')))
bench=here/'compare.swift'
main=ev/'main.swift'
main.write_text('import Foundation\nimport Darwin\nenum A {\n'+base+'\n}\nenum B {\n'+test+'\n}\n'+bench.read_text())
(ev/'inputs.json').write_text(json.dumps({str(p):sha(p) for p in [src,main,bench,here/'run.py',here/'PLAN.md']},indent=2))
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'cache',main,'-o',work/'probe'],check=True,stderr=log)
subprocess.run([work/'probe',ev/'time.json'],check=True)
