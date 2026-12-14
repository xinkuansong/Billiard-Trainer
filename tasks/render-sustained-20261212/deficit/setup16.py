from pathlib import Path
import os,sys,subprocess,time,shutil,json,hashlib
import numpy as np
here=Path(__file__).resolve().parent
old=here.parent/'radiance'
sys.path.insert(0,str(old))
from sources import sealed,once,digest
first='9c22b9e811b544b9b8af72c359d72c84'
axis='711fa3b7875140018bdf672761b26499'
full='c7e73b3ddf3e47389f17baf4534ff29d'
table='2d8c258a1b5f4254a69884a1d8257059'
def cases():
    sys.path.insert(0,str(old/'light'))
    import surface15 as src
    yield from src.inputs()
    for i,e in enumerate([[0,.885,.32],[0,.93,-.47],[0,1.02,.22],[1e-5,.96,0],[-1e-5,.97,.37],[.12,.89,0],[-.55,.918,.25],[1.75,1.075,-.7]]):
        eye=np.array(e)
        yield 'fresh',str(i),eye,src.stress(eye,617883+i)
def wait(ev,name):
    loads=[]
    for _ in range(420):
        lines=subprocess.check_output(['ps','-A','-o','pcpu=,comm=']).decode().strip().splitlines()
        ps=[(float(x.split()[0]),x.split(None,1)[1])for x in lines]
        loads.append([sum(v for v,k in ps),sum('swift-frontend' in k and v>10 for v,k in ps)])
        (ev/(name+'-cpu.json')).write_text(json.dumps(loads))
        if len(loads)>=3 and all(n==0 and v<750 for v,n in loads[-3:]):return
        time.sleep(1)
    raise RuntimeError('no quiet window')
def build(ev,work):
    with (ev/'build.log').open('w') as log:
        subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'main'],stderr=log,check=True)
def folders(files):
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE']);work=Path(os.environ['QIUJI_TEST_WORK'])
    for f in files+['PLAN.md','setup16.py']:shutil.copyfile(here/f,ev/f)
    return ev,work
