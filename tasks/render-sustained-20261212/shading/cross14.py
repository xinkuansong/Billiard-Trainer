"""Test the 16-site solution on A's original archives and stress distributions."""
from subspace14 import train,design,error,stress,truth,L8,np,json,Path
from outgoing14 import scenes,unit,dot
data=json.loads(Path(__file__).with_name('outgoing14.json').read_bytes())
_,v=train()
model=design(v,16)
out={}
def check(name,x,eye,old):
    assert len(x)==old['samples']
    if len(x):
        out[name]=dict(n=len(x),**error(eye,x,truth(x,L8),model))
for name,raw,k,bed,balls,y in scenes():
    p,n,v,r=raw[:,:3],unit(raw[:,4:7]),unit(raw[:,8:11]),raw[:,11]
    old=data['archive'][name]
    if not old['samples']:continue
    eye=np.array(old['eye'])
    valid=bed&(abs(p[:,1]-.8)<2e-5)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.985)&(abs(r-.8)<=.05)
    valid&=(1-n[:,1]+4*(r-.8)**2<=.015)&(v[:,1]>=.05)&(dot(n,v)[:,0]>.001)&(np.linalg.norm(eye-p,axis=1)>=.5)&(y[:,3]==0)
    assert not y[valid,7].any()
    check('archive/'+name,np.c_[p,n,v,r][valid],eye,old)
for section in ('boundary','holdout'):
    for key,r in data[section].items():
        eye=np.array(r['eye'])
        if key=='near':
            out['boundary/near']=json.loads(Path(__file__).with_name('subspace14.json').read_bytes())['holdout']['0']['tests']['16']|dict(n=r['samples'])
            continue
        check(section+'/'+key,stress(eye,20261214 if section=='boundary' else 73314+int(key)),eye,r)
print(json.dumps(out,indent=1,allow_nan=False))
