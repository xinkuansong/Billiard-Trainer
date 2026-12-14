"""Adversarial synthetic arrangements, no new physics simulation."""
from inputs12 import *
from horizon12 import horizon
def cluster(cx,n):
    y=np.zeros((12,16,4),'<f4')
    m=[]
    for i in range(12):
        for j in range(n):
            y[i,j]=[cx+(j%2-.5)*.062,-.21+(j//2-.5)*.062+.01*(i-5.5),.028575,.85]
        a=y[i,:n,:2].astype(float)
        assert np.all(abs(a)<[1.27-.028575,.635-.028575])
        assert (np.linalg.norm(a[:,None]-a,axis=2)+np.eye(n)).min()>.05715
        m.append(horizon(a,i,True))
    return dict(job='synthetic',cx=cx,n=n,measures=m),y
if __name__=='__main__':
    x=[cluster(-.90,4),cluster(-1.18,6)]
    g=dict(segments=[v for v,y in x],balls=np.concatenate([y for v,y in x]).tolist())
    (root12/'sight.json').write_text(json.dumps(g,separators=(',',':'))+'\n')
    for v,y in x:
        print(v['n'],[sum(m[k]>=t for m in v['measures']) for k,t in [('visible',.03),('cap',.025)]])
    s=(root12/'choice.swift').read_text()
    s=s.replace('if abs(q.x)', '''let cut=q+(SIMD2(eye.x,eye.z)-q)*(0.036594/h)
                if !capped && (abs(cut.x)>=1.27 || abs(cut.y)>=0.635) {continue}
                if abs(q.x)''')
    (root12/'sight.swift').write_text(s)
