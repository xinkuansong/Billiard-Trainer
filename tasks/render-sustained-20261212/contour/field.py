"""Same exterior-edge kernel on the independent field-based material."""
import sys, json, os, shutil, subprocess
from pathlib import Path
from reference import checked,sha
if not __debug__:raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
field='ebffee573e61491fa5bcc3a20ba81b78'
host='245706cf640e49adb31cd0e3018c0934'
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert sha((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
for name in ['field.py','FIELD.md','reference.py','contour.metal']:
    shutil.copyfile(here/name,ev/name)
for name in ['response.bin','fold.bin','plane.bin','camera.bin','balls.bin']:
    (ev/name).write_bytes(checked(host,name))
for key in ('yaw','roll','spread','fade','high','edge','empty'):
    (ev/f'B3-{key}.json').write_bytes(checked(field,f'B3-{key}.json'))
base=checked(field,'B3-base.surface').decode()
assert sha(base.encode())=='8f4324d0bc1fc7f93e2aea3b0ecf94b4e2488cffce7d309cb5eb115f6767a3a1'
assert checked(host,'contour.metal')==(ev/'contour.metal').read_bytes()
a=base.index('float v62RectIrradiance(')
b=base.index('// Research-only mask predicate')
t=base[:a]+(ev/'contour.metal').read_text()+base[b:]
variant=sys.argv[1]
assert variant in ('M','T')
if variant=='M':
    t=base[:b].replace('float3 c=v62EmitterCenter(panel)-p,u=v62EmitterU(panel),w=v62EmitterV(panel);',
                   'float3 c=float3(0.0,3.0,0.0)-p,u=v62EmitterU(0),w=2.0*v62EmitterV(0);')
    t=t.replace('for(int i=0;i<2;++i) total+=v62RectIrradiance(p,n,i)*v62EmitterGain(i);',
                'total=v62RectIrradiance(p,n,0);')
    t+=base[b:]
    assert t.count('total=v62RectIrradiance(p,n,0);')==1 and 'w=2.0*v62EmitterV(0);' in t
    assert t[t.index('// Research-only mask predicate'):]==base[b:]
(ev/'B3-W.surface').write_text(base)
(ev/f'B3-{variant}.surface').write_text(t)
s=checked(host,'main.swift').decode()
assert s.count('["W","M","T","P"]')==3
s=s.replace('["W","M","T","P"]','["W","T"]').replace('["W","M","T","P","W"]','["W","T","W"]')
s=s.replace('Fixture("W30")','Fixture("B3")').replace('appendingPathComponent("W30-"','appendingPathComponent("B3-"')
a=s.index('        let orders=')
b=s.index('        for (idx,order)',a)
s=s[:a]+'        let orders=["WW","WT","TW","TW","WT","WW","TW","WT","WT","TW","WW"]\n'+s[b:]
if variant=='M':
    for name in ('"T"','"WT"','"TW"'):
        s=s.replace(name,name.replace('T','M'))
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
for stage in ('validate','time'):
    with (ev/(stage+'.log')).open('w') as log:
        subprocess.run([work/'scene',pkg,ev,'2360','360',stage,work],
                       env=dict(os.environ,MTL_DEBUG_LAYER='1' if stage=='validate' else '0'),stderr=log,check=True)
    if stage=='validate':
        log=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in log and 'error:' not in log,log[-600:]
