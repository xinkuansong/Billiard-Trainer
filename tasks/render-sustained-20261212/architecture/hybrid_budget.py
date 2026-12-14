"""Estimate current-frame hybrid work by tile. Reuse previous W27 counts, no GPU or device."""
from pathlib import Path
import hashlib
import json
import math
import struct

if not __debug__:
    raise RuntimeError("assertions required")
here = Path(__file__).resolve().parent
arc = here.parents[2]/"output/local-test-runs/1c66dc067b89492390a8c0917141ac54/evidence"
prior = json.loads((here.parent/"four/coverage.json").read_bytes())
ex = json.loads((arc/"W30-checks.json").read_bytes())["inputs"]
sha = lambda data: hashlib.sha256(data).hexdigest()
raw = (arc/"camera.bin").read_bytes()
m = struct.unpack("<32f",raw)
assert sha(raw) == json.loads((arc.parent/"run.json").read_bytes())["evidence_sha256"]["camera.bin"]
assert list(m[12:15]) == json.loads((here.parent/"w27/map.json").read_bytes())["passes"][1]["eye"]
w,h = 2360,1640

def project(i,j):
    u,v = (2*i/w-1)/m[16], (1-2*j/h)/m[21]
    x,y,z = (m[k]*u+m[4+k]*v-m[8+k] for k in range(3))
    if y>=0:
        return None
    t = (.8-m[13])/y
    a,b = m[12]+t*x, m[14]+t*z
    if abs(a)>1.27 or abs(b)>.635:
        return None
    return a,b

def bins(s, guard):
    # Project padded tile corners. Only keep entire rectangles within the nominal bed.
    for j in range(0,h-s+1,s):
        for i in range(0,w-s+1,s):
            q = [project(x,z) for x in (i-guard,i+s+guard) for z in (j-guard,j+s+guard)]
            if None in q:
                continue
            x,z = zip(*q)
            yield min(x),max(x),min(z),max(z)

def probes(k):
    balls = list(struct.iter_unpack("<4f",(arc/"balls.bin").read_bytes()))
    if k==8:
        f = lambda v: struct.unpack("<f",struct.pack("<f",v))[0]
        balls = [(f(f((i//4)*f(.6))-f(.9)),f(f((i%4)*f(.3))-f(.45)),f(.028575),f(.85)) for i in range(16)]
    assert sha(b"".join(struct.pack("<4f",*v) for v in balls)) == ex[k]
    for x,z,y,a in balls:
        if a>0:
            top = y+.028575
            bound = .028575+top/max(.01,2.2-top)*(math.hypot(x,z)+3.0931346330254206)
            yield x,z,bound*bound

cases = []
for k in [0,8]:
    balls = list(probes(k))
    old = prior["cases"][k]
    assert len(balls)==old["activity"]
    near = old["sampledNear"]
    total = prior["points"]
    units = total+7*near
    for s in [8,16,32]:
        count = 0
        for x0,x1,z0,z1 in bins(s,2):
            if all(max(x0-x,0,x-x1)**2+max(z0-z,0,z-z1)**2>r for x,z,r in balls):
                count += 1
        eligible = count*(s//4)**2
        assert 0 <= eligible <= total-near
        # 2x2 lower shading density only on interior, including 2 extra source pixels per edge.
        # Atlas layout is hypothetical, no savings assigned to any unmodified operation.
        texels = count*((s+4)//2)**2
        saved = (eligible-texels/16)/units
        cases.append(dict(k=k, balls=len(balls),tile=s, wholeTiles=count, texels=texels,
                          nominalBed=total, near=near, covered=eligible/total,
                          idealReductionWithoutHalo=.75*eligible/units,
                          reductionWithHalo=saved, minShareFor30=.30/saved,
                          minShareFor50=.50/saved, rgba16fMiB=texels*8/2**20))
out = dict(camera=sha(raw),previous=sha((here.parent/"four/coverage.json").read_bytes()), rows=cases)
(here/"hybrid_budget.json").write_text(json.dumps(out,indent=2)+"\n")
for r in cases:
    print(r["balls"],r["tile"],*[round(r[key]*100,2) for key in
          ["covered","idealReductionWithoutHalo","reductionWithHalo","minShareFor30","minShareFor50"]],
          round(r["rgba16fMiB"],2))
