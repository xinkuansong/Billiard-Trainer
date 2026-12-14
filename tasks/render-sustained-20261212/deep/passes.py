"""C independent trace reconciliation plus a boundary falsifier for quantization."""
from inputs import *
import itertools,collections
path=here.parent/'w27'
scope={}
exec((path/'map_capture.py').read_text().split('passes=[')[0],scope)
stamp=json.loads((path/'map.json').read_bytes())
assert all(stamp['inputs'][k]==h for k,h in scope['provenance'].items())
cmd,u,block,readname,counters=[scope[k] for k in ('cmd','u','block','name','counters')]
out=[]
for start,post,k in [(593,950,6),(1278,1635,10)]:
    scene=scope['inspect_pass'](start,counters[k],False)
    rt=u(block(readname(cmd[start][3])),56)
    assert u(cmd[start][3])==u(cmd[post][3]) and rt==u(cmd[post+5][3],8) and cmd[post+5][1]==-16261
    assert cmd[post+7][1]==-16250
    draws=[];sets=[]
    for _,tag,_,v in cmd[start+1:post]:
        if tag==-16279:sets.append(u(v,8))
        if tag==-16248:draws.append((sets[-1],*[u(v,j) for j in (8,16,24,32,40)]))
    counts=collections.Counter(draws)
    a,b=[float(counters[i]['GPU Time']) for i in (k,k+1)]
    out.append(dict(index=k,postShare=b/(a+b),resolveID=rt,draws=len(draws),pso=len(set(sets)),sets=len(sets),
        unique=len(counts),adjacent=len(list(itertools.groupby(draws))),repeat16=sum(n for n in counts.values() if n==16),
        repeatedTris=sum(d[2]//3*n for d,n in counts.items() if n==16),tris=sum(d[2]//3 for d in draws),
        maxTris=max(d[2]//3 for d in draws),fragmentCalls=int(counters[k]['FS Invocations'])))
# Search for an actual source Float32 point whose rounded X,Z cross the threshold in Float32.
def classify(p,b):
    delta=p-b[:2]
    top=b[2]+np.float32(.028575)
    r=np.float32(.028575)+top/(np.float32(2.2)-top)*(np.sqrt((b[:2]**2).sum())+np.float32(3.0931346330254206))
    return (delta**2).sum(1)<=r*r
ball=np.array([0,0,.028575,.85],dtype='f4')
x=np.linspace(.110,.112,100001,dtype='f4')
p=np.stack([x,np.zeros_like(x)],axis=1)
q=(np.rint((p/[4.,2.]+.5)*(2**23-1))/(2**23-1)-.5)*[4.,2.]
q=q.astype('f4')
a,b=map(lambda v:classify(v,ball),(p,q))
j=np.flatnonzero(a!=b)[0]
example=dict(point=p[j].tolist(),decoded=q[j].tolist(),near=[bool(a[j]),bool(b[j])],ball=ball.tolist())
print(json.dumps(dict(trace=out,synthetic=example),indent=2))
