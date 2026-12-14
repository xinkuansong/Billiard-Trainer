from pathlib import Path
import sys
here9=Path(__file__).resolve().parent
sys.path.insert(0,str(here9.parent/'visibility'))
from harness import *
ref=Path('output/local-test-runs/26bcdc669ce643e8a725697ff85b1fec')
def load8(k):
    a=(ref/'evidence'/k).read_bytes()
    assert sha(a)==json.loads((ref/'run.json').read_bytes())['evidence_sha256'][k]
    return a.decode()
y8=load8('Y.metal')
assert fetch('scaled.metal')==load8('scaled.metal')
for f in here9.iterdir():
    if f.suffix in ('.py','.metal','.swift') or f.name=='PLAN.md':shutil.copyfile(f,ev/('f9-'+f.name))
def host9(test,poses):
    return once(program(test),'mode=="validate" ? ["base"]:["high","rack","fp"]',json.dumps(poses))
def variants9():
    from make9 import penumbra,smith,project,edge
    from volume import volumetric
    shutil.copyfile(here9/'volume.json',ev/'f9-volume.json')
    return dict(W=y8,A=penumbra(y8),B=smith(y8,True),F=smith(y8,False),C=project(y8),H=edge(y8),R=edge(y8,True),U=volumetric(y8))
def time9(test,s,poses,seed,depth=False):
    names=list(test)
    s=once(s,'["high","rack","fp"]',json.dumps(poses))
    src=driverSource[driverSource.index("(ev/'main.swift').write_text"):].replace("['base','turn','low','high','rack']",repr(poses))
    refHash={k:json.loads(load8(k+'-time.json'))['images']['Y'] for k in ['base']+poses}
    src=once(src,"json.loads(frozen(pose+'-time.json'))['images']['W']",repr(refHash)+'[pose]')
    if depth:
        src=once(src,"assert item['images']['W']=="+repr(refHash)+'[pose]',"assert item['balls']==json.loads(load8(pose+'-time.json'))['balls']")
        src=once(src,"ref=pixels('W');out[pose]={}", """ref=pixels('W');out[pose]={}
        def counts(a):
            v=(a[:,:,3]-1.)*4
            assert (v>=0).all() and (v<=4).all() and (v==np.rint(v)).all()
            return np.bincount(v.astype('i').ravel(),minlength=5).tolist()
        coverage={'W':counts(ref)}""")
        src=once(src,"assert np.array_equal(ref[:,:,3],y[:,:,3])","""coverage[k]=counts(y)
            if k not in ('V','K'):assert np.array_equal(ref[:,:,3],y[:,:,3])
            (ev/(pose+'-covered.json')).write_text(json.dumps(coverage))""")
    rng=random.Random(seed);orders=[]
    for i in range(6):
        rest=names[1:];rng.shuffle(rest)
        pos=len(names)//2
        seq=['W','W']+rest[:pos]+['W']+rest[pos:]+['W']
        orders.extend([seq,seq[::-1]])
    (ev/'orders.json').write_text(json.dumps(orders))
    exec(src.replace('range(120)','range(180)').replace("else:raise RuntimeError('No quiet window')","else:(ev/'busy.txt').write_text('exploratory')"),dict(globals(),s=s,names=names))
