"""Nominal XZ receiver coverage only. No device timing or pixel equivalence."""
from hashlib import sha256
import json
import math
from pathlib import Path
import struct
import sys

if not __debug__:
    raise RuntimeError("Assertions required")
here = Path(__file__).resolve().parent
archive = here.parents[2]/"output/local-test-runs/1c66dc067b89492390a8c0917141ac54/evidence"
capture = json.loads((here.parent/"w27/map.json").read_text())["passes"][1]
camera = struct.unpack("<32f", (archive/"camera.bin").read_bytes())
balls = list(struct.iter_unpack("<4f", (archive/"balls.bin").read_bytes()))
assert list(camera[12:15]) == capture["eye"]
assert {str(i):list(v) for i,v in enumerate(balls) if v[3]>0} == capture["balls"]
inputs = json.loads((archive/"W30-checks.json").read_text())["inputs"]
assert inputs == json.loads((archive/"B3-checks.json").read_text())["inputs"]
for route in ("W30","B3"):
    s = (archive/(route+"-base.surface")).read_text()
    s = s.split("bool shadowPossible=false;")[1]
    for i in range(16):
        assert f"float bound=0.028575+top/max(0.01,2.2-top)*(length(contactBall{i}.xy)+3.0931346330254206);" in s
    assert s.count("shadowPossible=shadowPossible || top>=2.2 || dot(offset,offset)<=bound*bound;") == 16


def f(x):
    return struct.unpack("<f",struct.pack("<f",x))[0]


def state(k):
    a = [list(row) for row in balls]
    if 1 <= k <= 5:
        a[0][0] = f(a[0][0]+f(k*f(.036)))
    if k == 6:
        a[7][2] = f(a[7][2]+f(.06))
        a[7][3] = f(a[7][3]*f(.45))
        a[13][3] = 0
    if k == 7:
        a = [[0.]*4 for _ in a]
    if k == 8:
        a = [[f(f((i//4)*f(.6))-f(.9)),f(f((i%4)*f(.3))-f(.45)),f(.028575),f(.85)] for i in range(16)]
    assert sha256(b''.join(struct.pack('<4f', *row) for row in a)).hexdigest() == inputs[k]
    return a


def bed():
    m = camera
    ex, ey, ez = m[12:15]
    for j in range(2,1640,4):
        v = (1-2*j/1640)/m[21]
        for i in range(2,2360,4):
            u = (2*i/2360-1)/m[16]
            dx,dy,dz = (m[k]*u+m[4+k]*v-m[8+k] for k in range(3))
            if dy >= 0:
                continue
            t = (.8-ey)/dy
            x,z = ex+t*dx, ez+t*dz
            if abs(x)<=1.27 and abs(z)<=.635:
                yield i//4,j//4,x,z


def radius(x,z,h):
    top=h+.028575
    return .028575+top/max(.01,2.2-top)*(math.hypot(x,z)+3.0931346330254206)


PAD = 3/16
maximum = radius(1.5,.75,1/32)
assert maximum < PAD


def envelope(a):
    if not all(math.isfinite(v) for row in a for v in row):
        return None
    live = [(x,z,h) for x,z,h,w in a if w>0]
    if not live or any(abs(x)>1.5 or abs(z)>.75 or not 0<=h<=1/32 for x,z,h in live):
        return None
    return [f(op(row[axis] for row in live)+sign*PAD) for axis in [0,1]
            for op,sign in [(min,-1),(max,1)]]


def outside(box,x,z):
    return bool(box and (x<box[0] or x>box[1] or z<box[2] or z>box[3]))


assert envelope([(0,0,0,1)]) == [-PAD,PAD,-PAD,PAD]
assert not outside(envelope([(0,0,0,1)]), PAD,0)
assert not outside(envelope([(0,0,0,1)]), 0,-PAD)
assert not envelope([(1.51,0,0,1)]) and not envelope([(0,0,.04,1)])
assert not envelope([(0,0,0,math.nan)])
points = list(bed())
assert len(points) == capture["gridEstimate"]["onRectangle"]
result = []
for k in range(9):
    a = state(k)
    box = envelope(a)
    live = [(x,z,radius(x,z,h)**2) for x,z,h,w in a if w>0]
    near = outside_count = missed = 0
    for _,_,x,z in points:
        hit = any((x-px)**2+(z-pz)**2 <= rr for px,pz,rr in live)
        skip = outside(box,x,z)
        near += hit
        outside_count += skip
        missed += skip and hit
    assert missed == 0
    if k == 0:
        assert near == capture["gridEstimate"]["possibleShadow"]
    result.append(dict(k=k, activity=len(live), box=box, sampledNear=near,
                       outside=outside_count, missed=missed, fraction=outside_count/len(points)))
def chart():
    # One unit is a 4x4 pixel cell in the archived viewport. Group runs without smoothing.
    print("""<svg xmlns="http://www.w3.org/2000/svg" width="1260" height="628" viewBox="0 0 1260 628">
    <rect width="1260" height="628" rx="22" fill="#faf9f5"/>
    <g font-family="PingFang SC, sans-serif" fill="#143739">
    <text x="32" y="43" font-size="25" font-weight="bold">同一镜头下，球的分布决定能排除多少台面</text>
    <text x="32" y="76" font-size="16">第三人称 · 2360 × 1640 · 每 4 × 4 像素取中心射线 · 仅统计名义台面上的 122,397 个交点</text>""")
    for offset,k,title in [(30,0,"抓帧五球"),(640,8,"十六球散台夹具")]:
        a = state(k)
        box = envelope(a)
        live = [(x,z,radius(x,z,h)**2) for x,z,h,w in a if w>0]
        print(f'<g transform="translate({offset},137)"><text font-size="20" font-weight="bold" y="-15">{title}</text>')
        print(f'<text x="585" y="-15" font-size="21" fill="#08766b" text-anchor="end">框外 {result[k]["fraction"]:.2%}</text>')
        print('<rect width="590" height="410" fill="#132a37" rx="10"/>')
        paths = [[],[],[]]
        prev = None
        for i,j,x,z in points:
            region = 0 if outside(box,x,z) else 2 if any((x-a)**2+(z-b)**2<=rr for a,b,rr in live) else 1
            if prev != (i-1,j,region):
                paths[region].append([i,j,1])
            else:
                paths[region][-1][2] += 1
            prev = i,j,region
        assert sum(run[2] for run in paths[0]) == result[k]["outside"]
        assert sum(run[2] for run in paths[2]) == result[k]["sampledNear"]
        for color,runs in zip(["#64dfc4","#356071","#ffbc64"],paths):
            d = "".join(f"M{i} {j}h{n}v1h-{n}z" for i,j,n in runs)
            print(f'<path d="{d}" fill="{color}" shape-rendering="crispEdges"/>')
        print("</g>")
    for x,col,title in [(32,"#64dfc4","框外，可省首次范围判断"),(316,"#356071","框内，沿用原判断"),(561,"#ffbc64","原近区样点")]:
        print(f'<rect x="{x}" y="567" width="16" height="16" rx="3" fill="{col}"/><text x="{x+24}" y="581" font-size="16">{title}</text>')
    print('<text x="32" y="610" font-size="15" fill="#476166">仅示几何覆盖。未扣除库边、袋口、球体和多重采样遮挡。百分比不能换算成 GPU 提速或节电幅度。</text></g></svg>')


if sys.argv[1:] == ["--svg"]:
    chart()
else:
    print(json.dumps(dict(upperRadius=maximum, pad=PAD, points=len(points), cases=result), indent=2))
