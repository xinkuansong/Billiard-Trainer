"""Offline fixed-rig plane test. Standalone, no runtime/production dependency."""
from pathlib import Path
from math import sqrt, hypot, atan2, cos, pi
import math,hashlib,json,struct,os,subprocess,difflib
here=Path(__file__).resolve().parent
mapped=json.loads((here/'map.json').read_text())
captured=mapped['passes'][1]
work=Path(os.environ['QIUJI_TEST_WORK'])
out=Path(os.environ['QIUJI_TEST_EVIDENCE'])
def checked(s):
    raw=Path(s).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==mapped['inputs'][s]
    return raw
if not __debug__:
    raise RuntimeError('Assertions required')
surface=checked(next(x for x in mapped['inputs'] if x.endswith('/TaiNi-0.surface'))).decode()
assert hashlib.sha256(surface.encode()).hexdigest()=='8576121e91a43a17cc4268ff5af826eda4721fa38aa513507b88cc126e7b1b49'
# Each fully visible emitter contributes dot(n,V) with V the oriented boundary
# integral. Both fixed panels have identical gain, one shared internal edge.
def vector(x,z):
    a,b=2.5399999618530273,1.2699999809265137
    v=[]
    for i,j in [(-a,-b),(-a,b),(a,b),(a,-b)]:
        r=hypot(i-x,2.2,j-z)
        v.append(((i-x)/r,2.2/r,(j-z)/r))
    result=[0.]*3
    for p,q in zip(v,v[1:]+v[:1]):
        c=[p[i-2]*q[i-1]-p[i-1]*q[i-2] for i in range(3)]
        factor=.5*atan2(hypot(*c),sum(i*j for i,j in zip(p,q)))/hypot(*c)
        for i in range(3):result[i]+=factor*c[i]
    return result
assert vector(0,0)[1]>0 and abs(vector(0,0)[0])<1e-10
# Chebyshev nodes in squared, normalized coordinates. Remove odd parity
# before fitting. Evaluate in power basis by nested Horner in the shader.
def coefficients():
    N=6
    roots=[(1+cos(pi*(i+.5)/N))/2 for i in range(N)]
    def lagrange(j):
        a=[1.]
        for k,t in enumerate(roots):
            if j==k:continue
            d=roots[j]-t
            a=[(p-q*t)/d for p,q in zip([0]+a,a+[0])]
        return a
    poly=[lagrange(i) for i in range(N)]
    C=[[[0.]*3 for i in range(N)] for j in range(N)]
    for i,x in enumerate(roots):
        for j,z in enumerate(roots):
            u,v=sqrt(x),sqrt(z)
            a,b,c=vector(1.27*u,.635*v)
            for m in range(N):
                for n in range(N):
                    for k,t in enumerate([a/u,b,c/v]):
                        C[m][n][k]+=t*poly[i][m]*poly[j][n]
    return C
C=coefficients()
def horner(seq,x):
    t=seq[-1]
    for a in seq[-2::-1]:
        t='fma('+t+',float3('+x+'),'+a+')'
    return t
rows=[horner(['float3('+','.join('%.11e'%v for v in cell)+')' for cell in row],'z2') for row in C]
expression=horner(rows,'x2')
# If all four outer corners are above the tangent horizon, so are all
# inner corners. Full analytic W8 retained outside this conservative domain.
helper='''
__attribute__((noinline)) float3 w27Plane(float3 p,float3 n) {
    float2 g=p.xz/float2(1.27,0.635);
    float x2=g.x*g.x,z2=g.y*g.y;
    float3 V=float3(g.x,1.0,g.y)*'''+expression+''';
    return float3(1,0.985,0.96)*(12.96944123374527/3.14159265)*dot(V,n);
}
'''
anchor='E=v62PanelDiffuse(p,n)*(E/max(unoccludedE,float3(0.000001)));'
replace='''float margin=dot(float3(0,3,0)-p,n)-2.54*abs(n.x)-1.27*abs(n.z);
bool usePlane=abs(p.y-0.8)<0.000002 && abs(p.x)<=1.27 && abs(p.z)<=0.635 && margin>0.001;
float3 fixedE=usePlane?w27Plane(p,n):v62PanelDiffuse(p,n);
E=fixedE*(E/max(unoccludedE,float3(0.000001)));'''
assert surface.count(anchor)==surface.count('#pragma body')==1
trial=surface.replace(anchor,replace).replace('#pragma body',helper+'#pragma body')
assert trial.replace(helper,'').replace(replace,anchor)==surface
(out/'trial.surface').write_text(trial)
(out/'field.patch').write_text(''.join(difflib.unified_diff(surface.splitlines(True),trial.splitlines(True),'TaiNi-0.surface','trial.surface')))
wrapper=(here.parent/'prototype/wrapper.metal').read_text()
wrapper=wrapper[:wrapper.index('    output[id*2+1]')]+'''    output[id*2+1]=float4(float(usePlane),float(shadowPossible),float(diagnosticGlobalQuality),0);
}
'''
for key,s in [('base',surface),('field',trial)]:
    pre,body=s.split('#pragma body')
    decl=pre[pre.index('struct QiuJiContactUniforms'):pre.index('#pragma arguments',pre.index('struct QiuJiContactUniforms'))]+pre[pre.index('float3 v62EmitterCenter'):]
    if key=='base':
        body+='\nbool usePlane=false;'
    (out/(key+'.metal')).write_text(wrapper.replace('// DECLARATIONS',decl).replace('// BODY',body))
# Same input layout and empirical ball slots as the captured surface. Use actual
# view transform in the wrapper instead of the earlier synthetic camera.
src=(here.parent/'prototype/probe.swift').read_text()
swift=src[:src.index('let phone =')]+src[src.index('guard let gpu'):src.index('func texture(')]+'''
let ao = try MTKTextureLoader(device:gpu).newTexture(URL:res.appendingPathComponent("MobileRailOcclusion.png"),
    options:[.SRGB:false, .origin:MTKTextureLoader.Origin.topLeft])
'''+src[src.index('let data = try Data(contentsOf: folder'):]
swift=swift.replace('["b3", "s1b", "combined"]','["base","field"]').replace('for (i,t) in textures.enumerated() { encoder.setTexture(t,index:i) }','encoder.setTexture(ao,index:4)')
(work/'main.swift').write_text(swift)
buf=checked(next(x for x in mapped['inputs'] if x.endswith('/MTLBuffer-675-0')))
cam=struct.unpack_from('<64f',buf,0xd00)
assert list(cam[28:31])==captured['eye']
m=cam[16:32]
eye=m[12:15]
rotation=','.join('float3('+','.join('%.11e'%v for v in m[i:i+3])+')' for i in [0,4,8])
for key in ['base','field']:
    path=out/(key+'.metal')
    s=path.read_text()
    path.write_text(s[:s.index('    float3x3 camera=')]+'    float3x3 camera=float3x3('+rotation+');\n'+s[s.index('    Frame scn_frame='):])
balls=[0.]*64
for key,b in captured['balls'].items():
    i=int(key)
    balls[4*i:4*i+4]=b
points=bytearray()
counts={}
def add(tag,x,z,y=.8,n=(0,1,0),rough=.8):
    values=[x,y,z,rough,*n,0,0,1,0,0,*eye,m[9],.06,.32,.19,1]+balls
    points.extend(struct.pack('<84f',*values))
    counts[tag]=counts.get(tag,0)+1
for j in range(2,1640,4):
    for i in range(2,2360,4):
        dx,dy,dz=(m[k]*(2*i/2360-1)/cam[32]+m[4+k]*(1-2*j/1640)/cam[37]-m[8+k] for k in range(3))
        if dy>=0:continue
        t=(.8-eye[1])/dy
        x,z=eye[0]+t*dx,eye[2]+t*dz
        if abs(x)<=1.27 and abs(z)<=.635:
            add('projected',x,z,n=(.035*((i//4)%3-1),1,.035*((j//4)%3-1)),rough=(.4,.6,.8,1.)[(i//4+j//4)%4])
assert counts['projected']==captured['gridEstimate']['onRectangle']
for i in range(-20,21):
    for j in range(-10,11):
        x,z=i*.06349,j*.06349
        add('inclined',x,z,n=(.19,1,-.26))
        add('horizon',x,z,n=(1,0,0))
        add('rail',x,z,y=.818)
        add('below',x,z,y=.79474)
(out/'points.bin').write_bytes(points)
import sys
if len(sys.argv)>1:
    # Re-analyze already rendered samples. No Metal invocation in this mode.
    frozen=Path(sys.argv[1])
    for fn in ['base.metal','field.metal','points.bin','trial.surface','field.patch']:
        assert (frozen/fn).read_bytes()==(out/fn).read_bytes(),fn
    device='existing raw output, GPU name not persisted'
    raw=frozen
else:
    raw=out
    subprocess.run(['xcrun','swiftc','-module-cache-path',work/'mod',work/'main.swift','-o',work/'probe'],check=True)
    device=subprocess.check_output([work/'probe',out],text=True).strip()
n=len(points)//336
a,b=(list(struct.iter_unpack('<8f',(raw/(k+'.bin')).read_bytes())) for k in ('base','field'))
assert len(a)==len(b)==n
stats={}
for key,count in counts.items():
    off=0 if key=='projected' else counts['projected']+list(counts)[1:].index(key)
    ids=range(off,off+count) if not off else range(off,n,4)
    err=[]
    for i in ids:
        assert all(math.isfinite(v) for v in a[i]+b[i])
        assert a[i][3]==b[i][3] and a[i][5:]==b[i][5:]
        err.append(max(abs(a[i][k]-b[i][k]) for k in range(3)))
    hit=sum(b[i][4]>0 for i in ids)
    assert len(err)==count and hit==(count if key in ('projected','inclined') else 0)
    stats[key]=dict(points=count,fast=hit,possible=sum(a[i][5]>0 for i in ids),quality=sum(a[i][6]>0 for i in ids),
                    differing=sum(v>0 for v in err),max=max(err),p95=sorted(err)[int(.95*count)])
    stats[key]['halfRGBChanged']=sum(struct.pack('<3e',*a[i][:3])!=struct.pack('<3e',*b[i][:3]) for i in ids)
    stats[key]['halfRGBMax']=max(abs(x-y) for i in ids for x,y in zip(*[struct.unpack('<3e',struct.pack('<3e',*q[i][:3])) for q in (a,b)]))
exactFallback=all(group['max']==0 for group in stats.values() if not group['fast'])
summary=dict(exactFallback=exactFallback,device=device,rawOutputs={str(k):hashlib.sha256((raw/k).read_bytes()).hexdigest() for k in ['base.bin','field.bin','points.bin']},sourceSHA256=hashlib.sha256(surface.encode()).hexdigest(),
             trialSHA256=hashlib.sha256(trial.encode()).hexdigest(),summary=stats)
print(summary)
(out/'result.json').write_text(json.dumps(summary,indent=2)+'\n')

assert exactFallback, 'Analytic fallback differs: do not promote'
