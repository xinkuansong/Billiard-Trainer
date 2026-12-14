from pathlib import Path
import sys
home=Path(__file__).resolve().parent
sys.path.insert(0,str(home.parent/'reduced'))
from kernel import *
import arms as changes
archive=Path('output/local-test-runs/aa1bf80fbc0f4a67b97fdaae5939d0d6')
def fetch(k):
    data=(archive/'evidence'/k).read_bytes()
    assert sha(data)==json.loads((archive/'run.json').read_text())['evidence_sha256'][k]
    return data.decode()
for file in home.iterdir():
    if file.suffix in ('.py','.swift','.metal') or file.name=='PLAN.md':
        shutil.copyfile(file,ev/('vis-'+file.name))
pack.resources(work,ev)
w=fetch('B.metal')
arms=dict(W=w,A=changes.hinge(w),L=changes.losses(w),S=changes.firstBall(w),T=w,Z=w,G=w,D=w)
def program(arms):
    names=list(arms)
    for k,x in arms.items():(ev/(k+'.metal')).write_text(x)
    scaled=fetch('scaled.metal')
    (ev/'scaled.metal').write_text(scaled)
    (ev/'queue.metal').write_text((home/'queue.metal').read_text()+changes.queues(scaled))
    s=fetch('main.swift')
    s=once(s,'["W", "P2", "F", "J", "P", "L", "H", "B"]',json.dumps(names))
    s=once(s,'["F", "J", "L", "H", "B"]',json.dumps(names))
    s=s[:s.index('let buildLib=')]+(home/'compact.swift').read_text()+s[s.index('let scaledLib='):]
    a=s.index('    let c=cb.makeComputeCommandEncoder()!',s.index('if let grid=map'))
    s=s[:a]+(home/'draw.swift').read_text()+s[s.index('    c.endEncoding()',a)+len('    c.endEncoding()'):]
    s=once(s,'let merged=["P", "B"].contains(current)','let merged=true')
    s=once(s,'try need(hashes["H"]==hashes["B"] && hashes["P2"]==hashes["P"],"packing drift")','')
    return s
