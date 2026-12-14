"""Only exercise camera thresholds. Reuses the frozen first probe, never launches the app."""
from pathlib import Path
import hashlib, json, math, os, struct, subprocess

here = Path(__file__).resolve().parent
work = Path(os.environ['QIUJI_TEST_WORK'])
out = Path(os.environ['QIUJI_TEST_EVIDENCE'])
prior = Path('output/local-test-runs/b488060ff27b434b9213fe65c50f7878/evidence')
record = json.loads((here.parent/'PROBE.json').read_text())
if not __debug__:
    raise RuntimeError('Assertions required')
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
files = {}
for name, expected in record['source'].items():
    file = Path(name)
    if file.is_absolute():
        file = here/file.name
    assert sha(file) == expected
    files[file.name] = file
assert sha(prior/'combined.surface') == record['combinedSHA256']
v1 = (prior/'combined.surface').read_text()
# Blend only outside the original LTC band. Never mix an actual LTC result with the atlas.
weight = '''float distH=max(0.25-clothLTCHeight,clothLTCHeight-0.50);
float distD=max(0.5-clothLTCDown,clothLTCDown-0.9063078);
float atlasWeight=smoothstep(0.0,1.0,max(distH/0.02,distD/0.02));'''
start = 'bool keepCloseCamera='
gate = v1[v1.index(start):v1.index(';',v1.index(start))+1]
finish = '    E=clothStaticIrradiance*clothDiffuseVisibility;'
edits = [(gate,weight), ('&& !keepCloseCamera;', '&& atlasWeight>0.0;'),
         ('\nelse {\nif(clothLTCCloseView', '''
if(!bakedEligible || atlasWeight<1.0) {
float3 bakedE=E,bakedS=S;
if(clothLTCCloseView'''),
         (finish,finish+'''
    if(bakedEligible) {
        E=mix(E,bakedE,atlasWeight);
        S=mix(S,bakedS,atlasWeight);
    }''')]
def patch(s,reverse=False):
    for a,b in (reversed(edits) if reverse else edits):
        if reverse:
            a,b = b,a
        assert s.count(a)==1
        s=s.replace(a,b)
    return s
v2 = patch(v1)
assert patch(v2,True)==v1
(out/'combined.surface').write_text(v2)
for name in ('b3','s1b','combined'):
    code = (prior/(name+'.metal')).read_text()
    if name=='combined':
        before = v1.split('#pragma body')[1]
        assert code.count(before)==1
        code = code.replace(before,v2.split('#pragma body')[1])
        code = code.replace('float(bakedEligible)', '(bakedEligible?atlasWeight:0.0)')
    (out/(name+'.metal')).write_text(code)

# Offset from four outward faces. Midpoint exercises both paths. Include original 81 crossing pairs.
rows, pairs = [], []
def add(face,x,offset,shadow):
    h,d = {'low':(.25-offset,.7),'high':(.5+offset,.7),
           'shallow':(.36,.5-offset),'steep':(.36,.9063078+offset)}[face]
    vals = [x,.8,0,.8,0,1,0,0,0,1,0,0,0,.8+h,.5,d,.06,.32,.19,1]+[0.0]*64
    if shadow:
        vals[-4:] = [x+.032,0,.028575,.85]
    t = max(0,min(1,offset/.02))
    rows.append((face,shadow,t*t*(3-2*t),struct.pack('<84f',*vals)))
for face in ('high','low','shallow','steep'):
    for shadow in (False,True):
        for j in (range(-40,41) if face=='high' and not shadow else [-40,0,40]):
            pairs.append(len(rows))
            for offset in (-.00001,.00001,.01,.02001):
                add(face,j*.004,offset,shadow)
(out/'points.bin').write_bytes(b''.join(x[3] for x in rows))
rail = files['MobileRailAppearance.swift'].read_text()
(work/'main.swift').write_text((here/'probe.swift').read_text()+'\n'+rail[rail.index('enum StaticClothRailReuse'):])
subprocess.run(['xcrun','swiftc','-module-cache-path',work/'modules',work/'main.swift','-o',work/'probe'],check=True)
gpu = subprocess.check_output([work/'probe',out,files['phone.surface'],files['B3.surface'],
                             files['468D39C9-4CA5-4EB4-AABC-C34EB83806F7']],text=True).strip()
def read(name):
    return list(struct.iter_unpack('<8f',(out/(name+'.bin')).read_bytes()))
a,b,c = map(read,('b3','s1b','combined'))
assert len(a)==len(b)==len(c)==len(rows)
errors = []
for i,(face,shadow,expected,_) in enumerate(rows):
    w = c[i][4]
    assert all(math.isfinite(x) for x in a[i]+b[i]+c[i])
    assert abs(expected-w)<.00002 and b[i][4]==1 and c[i][3]==a[i][3]==b[i][3]
    assert bool(c[i][7]) == shadow
    errors.append(max(abs(c[i][j]-((1-w)*a[i][j]+w*b[i][j])) for j in range(3)))
assert max(errors)<1e-6
def step(values,i):
    return [values[i+1][j]-values[i][j] for j in range(3)]
def maxstep(values,ids):
    return max(abs(x) for i in ids for x in step(values,i))
def extra(ids):
    return max(abs(x-y) for i in ids for x,y in zip(step(c,i),step(a,i)))
original = [i for i in pairs if rows[i][:2]==('high',False)]
assert len(original)==81 and extra(pairs)<1e-6
summary = dict(device=gpu,points=len(rows),crossings=len(pairs),sourceSHA256=sha(Path(__file__)),
    combinedSHA256=sha(out/'combined.surface'),maxMixError=max(errors),
    original81=dict(b3=maxstep(a,original),v1=record['poseStepMaxRGB']['combined'],v2=maxstep(c,original)),
    allCrossings=dict(b3=maxstep(a,pairs),v2=maxstep(c,pairs),maxAddedStep=extra(pairs)))
print(summary)
(out/'transition.json').write_text(json.dumps(summary,indent=2)+'\n')
