"""Two controls: corrected five-ball R1, or original analytic shader with early masks."""
import os,sys,subprocess,hashlib,json,shutil
from pathlib import Path
if not __debug__:raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert hashlib.sha256((pkg/'assets/table.usdz').read_bytes()).hexdigest()==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
def read(run,name):
    root=Path('output/local-test-runs')/run
    b=(root/'evidence'/name).read_bytes()
    assert hashlib.sha256(b).hexdigest()==json.loads((root/'run.json').read_bytes())['evidence_sha256'][name]
    return b
def one(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
base='a7095dc665a54176a3a5ae7b831f14b5'
orig='2d0457fa4ab343d59c7a4099f855e770'
stock='8243e7922fa146b49766ebb7c5f5c5dc'
for name in ['control.py','CONTROL.md']:
    shutil.copyfile(here/name,ev/name)
for name in ['response.bin','plane.bin','fold.bin','balls.bin','camera.bin']+[
    'W30-'+k+'.json' for k in ('yaw','roll','spread','fade','high','edge','empty')]:
    (ev/name).write_bytes(read(base,name))
mode=sys.argv[1]
assert mode in ('corrected','analytic')
(ev/'control.json').write_text(json.dumps(dict(mode=mode)))
s=read(base,'main.swift').decode()
if mode=='corrected':
    ref=read(orig,'W30-J.surface').decode()
    cand=read(orig,'W30-A.surface').decode()
    # Preserve the original R1 renderer and binding layout for the late-mask control.
    fixed=s[s.index('// Sync-only benchmark:'):s.index('let mode = CommandLine.arguments[5]')]
    s=read(orig,'main.swift').decode()
    s=s[:s.index('// Sync-only benchmark:')]+fixed+s[s.index('let mode = CommandLine.arguments[5]'):]
    s=one(s,'["J","A","B","X"].map','["J","E"].map')
    s=one(s,'["J","A","B","X"].firstIndex','["J","E"].firstIndex')
    s=one(s,'k=="A" || k=="X"','k=="E"')
    s=one(s,'["J","A","B","X","J"]','["J","E","J"]')
    s=one(s,'["J","A","B","X"]','["J","E"]')
    s=one(s,'["JJ","JAXB","ABJX","BXAJ","XJBA","JJ","XJBA","BXAJ","ABJX","JAXB","JJ"]',
           '["JJ","JE","EJ","EJ","JE","JJ","EJ","JE","JE","EJ","JJ"]')
    a=s.index('                            let base=k=="X"')
    b=s.index('                                let saved=axisIndex.words',a)
    control=read(base,'main.swift').decode()
    s=s[:a]+control[control.index('                            let diff=difference(orig[i],raw)'):control.index('                                let saved=axisIndex.words')]+s[b:]
    s=one(s,'if archive {try need(h==checks[i]["b"] as? String,"archived J mismatch "+key)}','''if archive {
                                if key=="yaw" && i==3 && mode=="time" {
                                    try raw.write(to:output.appendingPathComponent("yaw-check-"+String(orig.count)+".bgra"))
                                }
                                try need(h==checks[i]["b"] as? String,"archived J mismatch "+key+" "+String(i)+" "+h)
                            }''')
    start=s.index('    let seqs=')
    end=s.index('    for key in seqs',start)
    s=s[:start]+'    let seqs=["yaw","roll"]\n'+s[end:]
else:
    ref=read(stock,'W30-base.surface').decode()
    assert hashlib.sha256(ref.encode()).hexdigest()=='8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6'
    early=read(base,'W30-E.surface').decode()
    cand=one(ref,'texture2d<float> bakedRailAO;', 'texture2d<float> axisTable;\ntexture2d<float> bakedRailAO;')
    cand=one(cand,'float4 contactBalls[16];','float4 contactBalls[16];\nfloat4 qualified;')
    start=cand.index('bool diagnosticConeEligible=')
    end=cand.index('E=v62PanelDiffuse(p,n)*',start)
    mid=early[early.index('bool axisEligible='):early.index('if(!diagnosticGlobalQuality &&')]
    mid=one(mid,'v.y>0.04 && v.y<0.99999 && _surface.roughness>=0.72 && _surface.roughness<=0.88 &&','')
    integrate=early[early.index('for(int panel=0;panel<2;++panel) {\n // 64 samples'):early.index('\n}\nfloat3 planeIrradiance;')]
    cand=cand[:start]+mid+integrate+cand[end:]
    s=one(s,'checks[i]["b"]','checks[i]["a"]')
# Filenames J and E describe paired positions. control.json is the source identity.
(ev/'W30-J.surface').write_text(ref)
(ev/'W30-E.surface').write_text(cand)
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
for stage in ('validate','time'):
    with (ev/(stage+'.log')).open('w') as log:
        subprocess.run([work/'scene',pkg,ev,'2360','360',stage,work],env=dict(os.environ,MTL_DEBUG_LAYER='1' if stage=='validate' else '0'),stderr=log,check=True)
    if stage=='validate':
        text=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in text and 'error:' not in text,text[-600:]
