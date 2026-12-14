"""Assemble only archived programs. No app, signing, simulator, or device."""
from pathlib import Path
import difflib, hashlib, json, math, os, struct, subprocess

if not __debug__:
    raise RuntimeError("Assertions required")
here = Path(__file__).resolve().parent
out = Path(os.environ['QIUJI_TEST_EVIDENCE'])
work = Path(os.environ['QIUJI_TEST_WORK'])
assets = {}


def read(path, sha=None):
    data = Path(path).read_bytes()
    value = hashlib.sha256(data).hexdigest()
    if sha and sha != value:
        raise ValueError(path)
    assets[str(path)] = value
    return data


def write(name, data):
    p = out/name
    p.write_bytes(data)
    read(p)


def once(source, old, new):
    assert source.count(old)==1, old[:50]
    return source.replace(old,new)


def split(source, expected):
    if hashlib.sha256(source.encode()).hexdigest()!=expected:
        return None
    anchor = 'for(int panel=0;panel<2;++panel) {\n // 64 samples near shadow,'
    start = source.index(anchor, source.index('ClothIntegral clothReferenceIntegral(')
                         if 'ClothIntegral clothReferenceIntegral(' in source else 0)
    assert source.count(anchor,start)==1
    end = source.index('\n  }\n }\n}',source.index('S+=weighted*visibility*D*G*F/',start))+len('\n  }\n }\n}')
    loop = source[start:end]
    # Both shader families initialize masks to zero when !shadowPossible.
    # The original far path never visits a blocker, including on below-bed geometry.
    def fixed(x,z):
        t = once(loop,'shadowPossible?8:2',str(x))
        return once(t,'shadowPossible?4:2',str(z))
    near = fixed(8,4)
    far = fixed(2,2)
    far = far[:far.index('   if(',far.index('float visibility=1.0;'))]+far[far.index('   float nl='):]
    assert 'remainingShadowBalls' in near and 'remainingShadowBalls' not in far
    assert far[far.index('   float nl='):] == near[near.index('   float nl='):]
    body = 'if(shadowPossible){\n'+near+'\n}else{\n'+far+'\n}'
    result = once(source,loop,body)
    assert once(result,body,loop)==source
    return result


previous = json.loads(read(here.parent/'field/result.json'))
inputs = Path(previous['scene'])/'input.json'
known = json.loads(read(inputs,previous['sha'][str(inputs)]))
package = 'output/render-lowdim-20261113/native-scene-guardcombo-package-r2'
template = 'output/render-activity-20261113/c1-static-field-compact/scene.swift'
old = read(template,known[template]).decode()
for name,sha in known.items():
    if name.startswith((package,'CuePhys/Resources/')):
        read(name,sha)
for key,path in [('W30','output/performance-daily-wave29-20261212/stream.surface'),
                 ('B3','output/static-cloth-20261126/B3.surface')]:
    identity = known[path]
    src = read(path,identity).decode()
    if key=='W30':
        prod=read('CuePhys/Core/Scene/StaticClothIrradiance.swift').decode()
        assert identity in prod[prod.index('enum StreamingClothIrradiance'):]
        assert 'bool diagnosticGlobalQuality=shadowPossible && !diagnosticConeEligible;' in src
    else:
        assert 'uint2 nearLampMasks=(shadowPossible && !diagnosticConeEligible) ? uint2(shadowMask):uint2(0u);' in src
    assert 'if(shadowPossible && diagnosticConeEligible)' in src
    alt = split(src,identity)
    for wrong in (alt,src+' ',src.replace('contactBalls[16]','contactBalls[32]')):
        assert split(wrong,identity) is None
    write(key+'-base.surface',src.encode())
    write(key+'-fixed.surface',alt.encode())
    write(key+'.diff',''.join(difflib.unified_diff(src.splitlines(True),alt.splitlines(True),'base','fixed')).encode())
    # Add a visible marker inside the actual specialized body, including B3's function return.
    marker = once(alt,'int samplesX=2;', 'int samplesX=2; S=float3(20,0,0);')
    write(key+'-marker.surface',marker.encode())
    if key=='W30':
        # Destructive diagnostics. Only the consumer changes for specular.
        for label in ('noSpec','noBlock','neither'):
            d = src
            if label!='noBlock':
                d = once(d,'+0.35*S+','+')
            if label!='noSpec':
                d = once(d,'if(diagnosticGlobalQuality) {','if(false) {')
            write(key+'-'+label+'.surface',d.encode())

mapping = json.loads(read(here.parent/'w27/map.json','219893dbc473c2981719c7819f1ca615f397e0b53f2368ea8b8513cdb1fd16a2'))
p = mapping['passes'][1]
assert p['balls']==mapping['passes'][3]['balls']
buf = next(s for s in mapping['inputs'] if s.endswith('/MTLBuffer-675-0'))
cam = struct.unpack_from('<64f',read(buf,mapping['inputs'][buf]),0xd00)
assert list(cam[28:31])==p['eye'] and abs(cam[37]/cam[32]-2360/1640)<1.e-5
assert abs(cam[43]+1)<1e-6 and all(cam[i]==0 for i in (33,34,36,38,40,41,44,45))
write('camera.bin',struct.pack('<32f',*cam[16:48]))
balls = [p['balls'].get(str(i),[0.]*4) for i in range(16)]
write('balls.bin',b''.join(struct.pack('<4f',*b) for b in balls))
prefix = old[:old.index('let shaderRoot=')]+old[old.index('let headroom='):old.index('let prepareStart=')]
prefix = once(prefix,'for c in 0..<3 {let d=', 'for c in 0..<4 {let d=')
shared = here.parent/'field/scene.swift'
tex = read(shared,known[str(shared)]).decode()
tex = tex[tex.index('let resources ='):tex.index('var records =')]
tex = ''.join(line for line in tex.splitlines(True) if '"fixedField":' not in line)
main = prefix+tex+read(here/'scene.swift').decode()+'\n'+old[old.index('final class AngleTrainingScene'):]
write('native.swift',main.encode())
write('compiler.txt',subprocess.check_output(['xcrun','swiftc','--version']))
read(here/'prepare.py')
read(here/'PLAN.md')
(out/'sha.json').write_text(json.dumps(assets,indent=2))
with (out/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',out/'native.swift','-o',work/'scene'],stderr=log,check=True)
subprocess.run([work/'scene',package,out,'2360','180'],check=True)
