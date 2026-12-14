"""Generate and exercise a research-only modifier. Run via local_test_lifecycle from repo root."""
import hashlib, json, math, os, struct, subprocess
from collections import defaultdict
from pathlib import Path

here = Path(__file__).resolve().parent
work = Path(os.environ['QIUJI_TEST_WORK'])
out = Path(os.environ['QIUJI_TEST_EVIDENCE'])
rail = Path('CuePhys/Core/Scene/MobileRailAppearance.swift')
phone = Path('output/render-regression-20261126/phone.surface')
base = Path('output/static-cloth-20261126/B3.surface')
old = base.parent/'response-bake/response.surface'
atlas = Path('output/local-test-runs/34fda6e3b3254892be8b866e7745a303/evidence/attachments/468D39C9-4CA5-4EB4-AABC-C34EB83806F7')
resources = Path('CuePhys/Resources')
def digest(data):
    return hashlib.sha256(data).hexdigest()
def sha(path):
    return digest(path.read_bytes())
if not __debug__:
    raise RuntimeError("Python assertions are required")
b3, s1b = base.read_text(), old.read_text()
assert sha(phone) == 'ca7cae37f1722967d73caa13f64676f8fe8ce3109303934cae22e8fa03878b04'
B3 = '8f4324d0bc1fc7f93e2aea3b0ecf94b4e2488cffce7d309cb5eb115f6767a3a1'
ATLAS = '140614b710df85b73ec89e88de949d1e181a1bec7d25ce51af437b595551f9de'
assert sha(base) == B3 and B3 in rail.read_text()
assert sha(old) == '62d7e706077355425e91687b9729995302764d43089f83f5f0ab1191bda8c1b7'
emitter = ''.join(b3.splitlines(True)[14:20])
assert emitter in s1b and digest(emitter.encode()) in (rail.parent/'StaticClothIrradiance.swift').read_text()
assets = [resources/'MobileRailOcclusion.png']
for stem, src in [('ClothSpecularLTC','ClothSpecularLTC'),('StaticClothIrradiance','StaticClothIrradiance'),
                  ('MobileRailDirectVisibility','MobileRailAppearance')]:
    file = resources/(stem+'-v1.bin')
    assert sha(file) in (rail.parent/(src+'.swift')).read_text()
    assets.append(file)

def section(s, start, end):
    a = s.index(start)
    return s[a:s.index(end,a)]
# Preserve the whole original branch whenever the camera is in the LTC pose band.
# The choice does not depend on the moving shadow mask or per-pixel eye distance.
helpers = section(s1b,'float4 readBakedResponse', '#pragma arguments')
integral = section(b3, 'if(clothLTCCloseView', '// v64ClothNap')
predicate = section(s1b, 'bool bakedEligible=', ';')
invoke = section(s1b, 'if(bakedEligible)', '\nelse if')
new = '''bool keepCloseCamera=clothLTCHeight>=0.25 && clothLTCHeight<=0.50 && clothLTCDown>=0.5 && clothLTCDown<=0.9063078;
float3 receiverNormal=normalize((scn_frame.inverseViewTransform*float4(_surface.geometryNormal,0.0)).xyz);
''' + predicate + ''' && receiverNormal.y>0.9999 && !keepCloseCamera;
float3 clothStaticIrradiance=float3(0);
''' + invoke + '\nelse {\n' + integral.replace('float3 clothStaticIrradiance=', 'clothStaticIrradiance=') + '}\n'
anchor = '#pragma arguments\ntexture2d<float> bedRailVisibility;'
changes = [('texture2d<float> h18Table0;', 'texture2d<float> staticGeometryAtlas;\ntexture2d<float> h18Table0;'),
           (anchor,helpers+anchor), (integral,new)]
def transform(s, reverse=False):
    for a,b in (reversed(changes) if reverse else changes):
        if reverse:
            a,b = b,a
        assert s.count(a) == 1
        s = s.replace(a,b)
    return s

def candidate(s, data):
    if digest(s.encode()) != B3 or not data or len(data) != 685440 or digest(data) != ATLAS:
        return None
    return transform(s)

data = atlas.read_bytes()
combined = candidate(b3,data)
assert combined and transform(combined,True) == b3
assert all(candidate(s,data) is None for s in (b3+' ',combined,phone.read_text(),b3.replace('[16]','[32]')))
assert all(candidate(b3,bad) is None for bad in (None,data[:-1],bytes([data[0]^1])+data[1:]))
assert combined.count('E*=bedRailVisibility.sample') == 1
(out/'combined.surface').write_text(combined)
for name, shader in [('b3',b3),('s1b',s1b),('combined',combined)]:
    decl = section(shader,'struct QiuJiContactUniforms', '#pragma arguments')
    decl += section(shader,'float3 v62EmitterCenter','#pragma arguments')
    body = shader.split('#pragma body')[1]
    if name == 'b3':
        body += '\nbool bakedEligible=false;'
    (out/(name+'.metal')).write_text((here/'wrapper.metal').read_text().replace('// DECLARATIONS',decl).replace('// BODY',body))

# World metres. Each row contains independent contact uniforms, including slot 15.
up = (0,1,0)
wide = (0,2.25,2.4,.26)
close = (0,1.16,.37,.70)
points = []
def point(tag, x=0, z=0, y=.80, rough=.80, eye=wide, g=up, n=None, ball=None, bake=True):
    values = [x,y,z,rough,*(n or g),0,*g,0,*eye,.06,.32,.19,1] + [0.0]*64
    if ball:
        values[-4:] = ball
    points.append((tag,bake,struct.pack('<84f',*values)))
for i in range(-12,13):
    for j in range(-6,7):
        for r in (.40,.55,.8,1.0):
            point('flat',i/10,j/10,rough=r)
            point('fiber',i/10,j/10,rough=r,n=(.035,1,-.035))
for i in range(-40,41):
    x=i*.004
    for case, h, a in [('rolling',.028575,.85),('raised',.061,.85),('fade',.028575,.3)]:
        point(case,ball=(x,0,h,a))
    point('close',eye=close,ball=(x,0,.028575,.85),bake=False)
    point('grazing',x=x,eye=(0,.90,2,.05),rough=.6)
    point('rail',x=x,z=.635,y=.818,g=(0,0,-1),bake=False)
    point('below',x=x,y=.799,bake=False)
    point('lowRoughness',x=x,rough=.39,bake=False)
    point('tilted',x=x,g=(0,.8,-.6),bake=False)
    point('outside',x=x,z=.636,bake=False)
    point('edge',x=x,z=.6349)
    for side in (-1,1):
        point('poseInside' if side<0 else 'poseOutside',x=x,eye=(0,1.30+side*.00001,.5,.70),bake=side>0)
(out/'points.bin').write_bytes(b''.join(p[2] for p in points))
swift = (here/'probe.swift').read_text() + '\n' + rail.read_text()[rail.read_text().index('enum StaticClothRailReuse'):]
(work/'main.swift').write_text(swift)
subprocess.run(['xcrun','swiftc','-module-cache-path',work/'modules',work/'main.swift','-o',work/'probe'],check=True)
gpu = subprocess.check_output([work/'probe',out,phone,base,atlas],text=True).strip()
print(gpu)
def results(name):
    raw = (out/(name+'.bin')).read_bytes()
    assert len(raw) == 32*len(points)
    return list(struct.iter_unpack('<8f',raw))
ref, prior, trial = map(results,('b3','s1b','combined'))
def delta(a,b):
    return max(abs(x-y) for x,y in zip(a[:3],b[:3]))
groups = defaultdict(list)
for i,(tag,bake,_) in enumerate(points):
    a,b,c = ref[i],prior[i],trial[i]
    assert all(math.isfinite(v) for v in a+b+c) and max(c[:3])>0
    assert c[4]==int(bake) and (not bake or b[4]==1)
    assert a[3]==b[3]==c[3] and a[5:]==b[5:]==c[5:]
    groups[tag].append(i)
def stats(indices):
    diff = sorted(delta(ref[i],trial[i]) for i in indices)
    return dict(n=len(indices),atlas=sum(int(trial[i][4]) for i in indices),
                lampMask=sum(int(trial[i][7]) for i in indices),
                maxVsBranch=max(delta(trial[i],prior[i] if points[i][1] else ref[i]) for i in indices),
                p95VsB3=diff[math.ceil(.95*len(diff))-1],maxVsB3=max(diff))
summary = {k:stats(v) for k,v in groups.items()}
for tag in ('rolling','raised','fade','close'):
    assert 0 < summary[tag]['lampMask'] < summary[tag]['n']
    assert delta(trial[groups[tag][40]],trial[groups[tag][0]]) > .001
assert summary['flat']['maxVsB3'] > 0
def seam(rows):
    return max(delta(rows[i],rows[j]) for i,j in zip(groups['poseInside'],groups['poseOutside']))
info = dict(device=gpu, points=len(points), source={str(p):sha(p) for p in
    [phone,base,old,atlas,rail,*assets,here/'run.py',here/'probe.swift',here/'wrapper.metal']},
    combinedSHA256=sha(out/'combined.surface'), emitterSHA256=digest(emitter.encode()),
    poseStepMaxRGB=dict(b3=seam(ref),combined=seam(trial)), groups=summary)
(out/'probe.json').write_text(json.dumps(info,indent=2)+'\n')
print(info['poseStepMaxRGB'],summary)
assert max(s['maxVsBranch'] for s in summary.values()) <= 1e-6
