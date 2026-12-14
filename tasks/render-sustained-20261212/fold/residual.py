"""Diagnostic only. Never install P/R/T in the app. Use the exact sealed J fixture."""
from pathlib import Path
import os,sys,subprocess,json,hashlib,shutil
if not __debug__:raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
src=Path('output/local-test-runs/3ded7df1e9c44620932de3b3ec576eb6/evidence')
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
hashes=json.loads((src.parent/'run.json').read_bytes())['evidence_sha256']
def load(k):
    b=(src/k).read_bytes()
    assert hashlib.sha256(b).hexdigest()==hashes[k]
    return b
def one(s,x,y):
    assert s.count(x)==1,x
    return s.replace(x,y)
assert hashlib.sha256((pkg/'assets/table.usdz').read_bytes()).hexdigest()==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
for k in ['residual.py','RESIDUAL.md']:shutil.copyfile(here/k,ev/k)
for key in ['yaw','roll','spread','empty']:
    k='W30-'+key+'.json'
    (ev/k).write_bytes(load(k))
for k in ['response.bin','fold.bin','plane.bin','balls.bin','camera.bin']:
    (ev/k).write_bytes(load(k))
original=load('W30-joint.surface').decode()
bed='abs(p.y-0.8)<0.00002 && abs(p.x)<=1.27 && abs(p.z)<=0.635 && n.y>=0.97'
for k in 'JPRT':
    s=original
    if k in 'PT':
        s=one(s,'if(!diagnosticGlobalQuality && abs(p.y-',f'if((!diagnosticGlobalQuality || ({bed})) && abs(p.y-')
    if k in 'RT':
        start=s.index('bool shadowPossible=false;')
        end=s.index('// v64ClothNap:')
        s=s[:start]+'if('+bed+'){\n'+s[start:end]+'\n} else { E=float3(1.0); S=float3(0.0); }\n'+s[end:]
    (ev/('W30-'+k+'.surface')).write_text(s)
s=load('main.swift').decode()
s=one(s,'["joint","fold"]','["J","P","R","T"]')
s=one(s,'install(f.scene,f.sources[["X","F"].contains(k) ? 1:0])','install(f.scene,f.sources[["J","P","R","T"].firstIndex(of:k)!])')
s=one(s,'return ["M","X"].contains(k) ? transient:f.target','return transient')
s=one(s,'["yaw","roll","spread","fade","edge","high","empty"]','["yaw","roll","spread","empty"]')
s=one(s,'seqs.prefix(4)','seqs.prefix(3)')
s=one(s,'["J","F","X","M","J"]','["J","P","R","T","J"]')
s=one(s,'["J","F","M","X"]','["J","P","R","T"]')
start=s.index('                        if k=="J" ||')
end=s.index('                    }\n                }\n                refs[k]',start)
s=s[:start]+'''                        if k=="J" {
                            try need(h==checks[i]["b"] as? String,"J changed")
                            if orig.count<=i {orig.append(raw)}
                        } else {
                            if key=="empty" && k=="P" {try need(raw==orig[i],"empty shadow")}
                            audit.append(["arm":k,"i":i,"diff":difference(orig[i],raw)])
                        }
'''+s[end:]
s=one(s,'var orig=[Data](),folded=[Data]()','var orig=[Data]()')
orders='["JJ","JFXM","FMJX","MXFJ","XJMF","JJ","XJMF","MXFJ","FMJX","JFXM","JJ"]'
s=one(s,orders,orders.translate(str.maketrans('FMX','PRT')))
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
for stage in ['validate','time']:
    with (ev/(stage+'.log')).open('w') as log:
        subprocess.run([work/'scene',pkg,ev,'2360','360',stage,work],env=dict(os.environ,MTL_DEBUG_LAYER='1' if stage=='validate' else '0'),stderr=log,check=True)
    if stage=='validate':
        text=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in text and 'error:' not in text,text[-600:]
