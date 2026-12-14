"""W is W30, F is a separate exact far-eight path, Q uses the same path with gated six nodes."""
from pathlib import Path
import hashlib,json,os,subprocess,shutil
here=Path(__file__).resolve().parent
work=Path(os.environ['QIUJI_TEST_WORK'])
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
old=Path('output/local-test-runs/a7e8248e88c845c995929a94a1405c44')
def sha(x):return hashlib.sha256(x).hexdigest()
assert sha((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
def load(k):
    data=(old/'evidence'/k).read_bytes()
    assert sha(data)==json.loads((old/'run.json').read_bytes())['evidence_sha256'][k]
    return data
for name in ['Bscene.py','PLAN.md','B.metal']:shutil.copyfile(here/name,ev/name)
for k in ['W30-W.surface','balls.bin','plane.bin','response.bin','fold.bin','camera.bin']+['W30-'+k+'.json' for k in ['yaw','roll','spread','fade','edge','high','empty']]:
    (ev/k).write_bytes(load(k))
w=load('W30-W.surface').decode()
start=w.index('for(int panel=0;panel<2;++panel) {\n // 64')
end=w.index('// v64ClothNap:')
test='''
float gateN=(n.y-.995f)/.001f;
float gateR=(.025f-abs(_surface.roughness-.8f))/.005f;
float gateV=(v.y-.25f)/.02f;
float blend=smoothstep(0.f,1.f,min(gateN,min(gateR,gateV)));
if(!shadowPossible && abs(p.y-.8f)<.00002f && abs(p.x)<=1.27f && abs(p.z)<=.635f && nv>.05f && blend>0.f){
    E=v62PanelDiffuse(p,n);
    REPLACE_RULE
} else {
'''
for label,rule in [('F','S=columnRule(p,n,v,nv,a2,false);'),('Q','S=columnRule(p,n,v,nv,a2,true);if(blend<1.f)S=mix(columnRule(p,n,v,nv,a2,false),S,blend);')]:
    src=w[:start]+test.replace('REPLACE_RULE',rule)+w[start:end]+'}\n'+w[end:]
    src=src.replace('#pragma body',(ev/'B.metal').read_text()+'\n#pragma body')
    assert src.count('inline float3 columnRule')==1
    (ev/f'W30-{label}.surface').write_text(src)
s=load('main.swift').decode().replace('["W","T","A"','["W","F","Q"')
s=s.replace('["WW","WTA","TAW","AWT","WW","TWA","WAT","ATW","WW"]','["WW","WFQ","FQW","QWF","WW","FWQ","WQF","QFW","WW"]')
assert '"WFQ"' in s
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'native'],stderr=log,check=True)
for mode in ('validate','time'):
    with (ev/(mode+'.log')).open('w') as log:
        subprocess.run([work/'native',pkg,ev,'2360','240',mode,work],env=dict(os.environ,MTL_DEBUG_LAYER='1' if mode=='validate' else '0'),stderr=log,check=True)
    if mode=='validate':
        log=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in log and 'error:' not in log
        assert max(r['diff']['maximumChannelDifference'] for r in json.loads((ev/'yaw-validate.json').read_text())['frames'])<4
