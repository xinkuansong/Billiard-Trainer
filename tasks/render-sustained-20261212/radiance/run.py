import os,sys,subprocess,time,shutil
import numpy as np
from sources import variants,digest,here,Path,json,sealed
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
for f in ['run.py','run.swift','separate.metal','PLAN.md','sources.py']:
    shutil.copyfile(here/f,ev/f)
for file in ('camera.bin','balls.bin','fold.bin','plane.bin','response.bin','joint14.bin'):
    (ev/file).write_bytes(sealed(file))
s=sealed('main.swift').decode()
s=s[:s.index('func experiment() throws {')]+(here/'run.swift').read_text()+s[s.index('do {try experiment()}'):]
(ev/'main.swift').write_text(s)
x=np.frombuffer(sealed('frames.bin','b4b0306a832f46f3b9936c6bb6767dd4'),'<f4').reshape(24,16,4)
y=np.zeros_like(x)
for h,slots in enumerate(([15,4,5,6,13],[15,13,14])):
    sl=slice(12*h,12*h+12)
    assert (x[sl,:,3]>0).sum()==len(slots)*12
    y[sl,slots]=x[sl,:len(slots)]
y.tofile(ev/'slots.bin')
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'main'],stderr=log,check=True)
def wait(route):
    loads=[]
    for _ in range(360):
        rows=subprocess.check_output(['ps','-A','-o','pcpu=,comm=']).decode().strip().splitlines()
        values=[(float(x.split()[0]),x.split(None,1)[1]) for x in rows]
        loads.append([sum(v for v,k in values),sum('swift-frontend' in k and v>10 for v,k in values)])
        (ev/(route+'-cpu.json')).write_text(json.dumps(loads))
        if len(loads)>=3 and all(n==0 and v<750 for v,n in loads[-3:]):return
        time.sleep(1)
    raise RuntimeError('No quiet window')
for route in sys.argv[1:] or ['W30','B3']:
    v=variants(route)
    for key,code in v.items():(ev/f'{route}-{key}.surface').write_text(code)
    wait(route)
    with (ev/(route+'.log')).open('w') as log:
        subprocess.run([work/'main',pkg,ev,'2360','180','time',work,route],stdout=log,stderr=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER='0'))
    edits={}
    for key in list(v)[1:]:
        for i in range(24):
            t=key+str(i)
            f=work/(t+'.bin')
            edits[t]=np.fromfile(f,'<u8').reshape(-1,3)
            f.unlink()
    np.savez_compressed(ev/(route+'-edits.npz'),**edits)
    print(route,{key:sum(len(edits[key+str(i)]) for i in range(24)) for key in list(v)[1:]},flush=True)
