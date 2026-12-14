"""Recompute all accuracy summaries from retained Metal results. No new GPU work."""
from sources import here,Path,json,sealed
import sys,numpy as np
sys.path.insert(0,str(here/'light'))
import surface15 as src
jobs=['711fa3b7875140018bdf672761b26499','c7e73b3ddf3e47389f17baf4534ff29d']
ref=json.loads(sealed('result.json',jobs[0]))
final=json.loads(sealed('result.json',jobs[1]))
for job,file in zip(jobs,['axis.py','precision.py']):
    assert (here/file).read_bytes()==sealed(file,job)
    assert json.loads((Path('output/local-test-runs')/job/'run.json').read_bytes())['state']=='reclaimed'
    for f in ['range.bin','value.bin','index.bin','row.bin']:
        assert sealed(f,job)==sealed(f,'9c22b9e811b544b9b8af72c359d72c84')
assert sealed('eyes.bin',jobs[0])==sealed('eyes.bin',jobs[1])
eyes=np.frombuffer(sealed('eyes.bin',jobs[0]),'<f4').reshape(-1,4)
assert len(eyes)==52

def cases():
    yield from src.inputs()
    for i,p in enumerate([[0,.885,.32],[0,.93,-.47],[0,1.02,.22],[1e-5,.96,0],[-1e-5,.97,.37],[.12,.89,0],[-.55,.918,.25],[1.75,1.075,-.7]]):
        e=np.array(p)
        yield 'fresh',str(i),e,src.stress(e,617883+i)

out=dict(jobs=jobs,base=ref['base'],arms={})
arms=ref['cases']|final
for mode in arms:
    assert 'Validation Enabled' in sealed(mode+'.log',jobs[int(mode in final)]).decode()
    assert len(arms[mode])==(3 if mode in ('sampler','recurrence')else 52)
for i,(group,key,eye,x) in enumerate(cases()):
    assert ref['labels'][i]==[group,key,len(x)]
    assert np.array_equal(eye.astype('f'),eyes[i,:3])
    target=src.truth(x,src.L8)
    for mode,data in arms.items():
        if str(i) not in data:continue
        job=jobs[int(mode in final)]
        actual=np.frombuffer(sealed(mode+'-'+str(i),job),'<f4')
        err=abs(target-actual)
        record=data[str(i)]
        assert len(err)==record['n'] and int((err>1e-4).sum())==record['over'] and abs(err.max()-record['peak'])<1e-12
        a=out['arms'].setdefault(mode,dict(n=0,over=0,peak=0,groups={}))
        b=a['groups'].setdefault(group,dict(n=0,over=0,peak=0))
        for d in (a,b):
            d['n']+=len(x);d['over']+=record['over'];d['peak']=max(d['peak'],err.max())
        if record['over']:b.setdefault('fail',{})[key]=record['over']
for k,a in out['arms'].items():print(k,a['n'],a['over'],a['peak'])
(here/'axis.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
