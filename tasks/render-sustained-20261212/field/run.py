"""Offline fixed-emitter experiment. Run from repository root via local_test_lifecycle."""
from hashlib import sha256
import json
import math
import os
from pathlib import Path
import struct
import subprocess

here = Path(__file__).resolve().parent
work = Path(os.environ['QIUJI_TEST_WORK'])
out = Path(os.environ['QIUJI_TEST_EVIDENCE'])
rig = Path('CuePhys/Resources/StaticClothIrradiance-v1.bin')
baseline = Path('output/render-activity-20261113/c1-static-field-compact')
inputs = {
    'W8': ('output/local-test-runs/8a51b7e76e294236a7cdaafc5fcc48f6/evidence/W27/TaiNi-0.surface',
           '8576121e91a43a17cc4268ff5af826eda4721fa38aa513507b88cc126e7b1b49'),
    'W29': ('output/performance-daily-wave29-20261212/stream.surface',
            '8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6'),
    'B3': ('output/static-cloth-20261126/B3.surface',
           '8f4324d0bc1fc7f93e2aea3b0ecf94b4e2488cffce7d309cb5eb115f6767a3a1')
}


def digest(data):
    return sha256(data).hexdigest()


def checked(path, expected):
    data = Path(path).read_bytes()
    if digest(data) != expected:
        raise ValueError(path)
    return data


N = 64*32*16
raw = checked(rig, 'bc7509c3ebe99b0f823fd9722264f67503e006f976abc32ac54fdf050ad0b096')
vertices = list(struct.iter_unpack('<4f', raw))
assert len(vertices) == 2*N and all(v[3] == 1 for v in vertices)
merged = [tuple((a+b)/2 for a, b in zip(v[:3], w[:3])) for v,w in zip(vertices, vertices[N:])]
lo = [min(c) for c in zip(*merged)]
span = [max(c)-a for c,a in zip(zip(*merged), lo)]
packed, decoded = bytearray(), []
for v in merged:
    q = [round((x-a)*65535/r) for x,a,r in zip(v,lo,span)]
    packed.extend(struct.pack('<4H', *q, 65535))
    decoded.append([a+r*j/65535 for j,a,r in zip(q,lo,span)])
(out/'field.bin').write_bytes(packed)
for name, rows in [('merged', merged), ('decoded', decoded)]:
    (work/(name+'.bin')).write_bytes(b''.join(struct.pack('<4f', *v, 1) for v in rows))


def footprint(rows):
    # Enclose all possible rays from a cell using each contributing vertex direction.
    # Affine intersection in p at fixed v, then convexity of the cone at fixed p.
    margins = [math.inf, math.inf]
    for i, v in enumerate(rows):
        assert v[1] > 0
        x, z, y = i%64, i//64%32, i//2048
        for k, (index, size, radius, half_light, component) in enumerate((
                (x,64,1.6,2.5399999618530273,0), (z,32,.95,1.2699999809265137,2))):
            for side in (-1,1):
                pos = radius*(2*min(size-1,max(0,index+side))/(size-1)-1)
                for level in (max(0,y-1),min(15,y+1)):
                    hit = pos+(3-(.65+.25*level/15))*v[component]/v[1]
                    margins[k] = min(margins[k],half_light-abs(hit))
    return margins


margins = [footprint(vs) for vs in (vertices[:N],vertices[N:],decoded)]
assert min(map(min,margins)) > 0
surfaces = {k:checked(*v).decode() for k,v in inputs.items()}
b = surfaces['B3']
start, middle, end = map(b.index, ('bool temporalFieldEligible(', 'float3 temporalFieldDiffuse(', '// H18 independent'))
guard, old = b[start:middle], b[middle:end]
analytic = b[b.index('float3 v62EmitterCenter'):b.index('// Research-only mask')]
assert analytic in surfaces['W8']
sample = old[old.index(' float3 g='):old.index(' float3 a=')].replace('field0.', 'field.')
sample += ' float3 s=field.sample(linearSampler,uv,level(0)).xyz;\n'


def vector(values):
    return 'float3(' + ','.join(f'{x:.12g}f' for x in values) + ')'


def method(name, value):
    return (f'float3 {name}(float3 p,float3 n,texture3d<float> field) {{\n'
            ' if(!temporalFieldEligible(p,n)) return v62PanelDiffuse(p,n);\n' + sample +
            f' float total=abs(dot({value},n));\n' + old[old.index(' return float3(1.0,'):])

candidate = method('mergedDiffuse', f'{vector(lo)}+s*{vector(span)}')
control = method('controlDiffuse', 's')


def edit(surface, name):
    if digest(surface.encode()) != inputs[name][1]:
        return None
    argument = 'texture3d<float> fixedField;\n'
    call = 'mergedDiffuse(p,n,fixedField)'
    if name == 'B3':
        changes = [('texture3d<float> temporalField0;\ntexture3d<float> temporalField1;\n',argument),
                   (old,candidate), ('temporalFieldDiffuse(p,n,temporalField0,temporalField1)',call)]
    else:
        anchor = '// Research-only mask'
        changes = [('texture2d<float> bakedRailAO;',argument+'texture2d<float> bakedRailAO;'),
                   (anchor,guard+candidate+anchor),('E=v62PanelDiffuse(p,n)*','E='+call+'*')]
    result = surface
    for a,c in changes:
        assert result.count(a) == 1
        result = result.replace(a,c)
    undo = result
    for a,c in reversed(changes):
        assert undo.count(c) == 1
        undo = undo.replace(c,a)
    assert undo == surface and result.count('fixedField') == 2
    return result


patches = {}
for key, original in surfaces.items():
    new = edit(original,key)
    assert edit(new,key) is None and edit(original.replace('contactBalls[16]', 'contactBalls[32]'),key) is None
    assert edit(original+' ',key) is None
    (out/(key+'.surface')).write_text(new)
    patches[key] = digest(new.encode())

cases = []
for row in json.loads((baseline/'numeric/results.json').read_text()):
    if row['fastMath']:
        continue
    path = Path('output') / row['fixture'].split('/output/')[1]
    data = checked(path,row['inputSHA256'])
    assert len(data) == 48*row['inputs']
    cases.append(dict(path=str(path),sha=digest(data),count=row['inputs'],historicalHits=row['hits']))
assert len(cases)==6
(out/'manifest.json').write_text(json.dumps(dict(asset=digest(raw), packed=digest(packed), lo=lo, span=span,
    marginsXZ=margins, sources=inputs, patched=patches, cases=cases),indent=2))
header = '#include <metal_stdlib>\nusing namespace metal;\n'+analytic+guard+old+control+candidate
(out/'check.metal').write_text(header+(here/'check.metal').read_text())
subprocess.run(['xcrun','swiftc','-module-cache-path',work/'mod',here/'probe.swift','-o',work/'probe'],check=True)
subprocess.run([work/'probe',work,out,rig,*(c['path'] for c in cases)],check=True)
subprocess.run(['python3',here/'summarize.py',out],check=True)
