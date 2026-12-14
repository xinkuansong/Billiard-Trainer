"""Apply B's masks to only D's visible, cone-positive, flat low-view population."""
from pathlib import Path
from collections import Counter
import sys,json,numpy as np
base=Path(__file__).resolve().parent
sys.path[:0]=[str(base/k) for k in ('shadow','scene')]
import shadow16 as B, count as D
def budget(p,b,m,den,flat):
    cone=D.cone(p,m,b)
    tally=Counter(total=8*den+56*len(p),near=len(p),cone=int(cone.sum()),flat=int((flat&cone).sum()))
    pos=np.flatnonzero(flat&cone)
    for j in range(0,len(pos),2048):
        ids=pos[j:j+2048]
        px=p[ids]
        d=B.L-px[:,None]
        v=B.j.visibility(px[:,None],B.unit(d),B.dot(d,d),m[ids],b)
        dark=np.zeros_like(v,bool)
        possible=dark.copy()
        tests=np.zeros_like(v,int)
        for k,(x,z,h,w) in enumerate(b.astype(float)):
            rows=(m[ids]&(1<<k))!=0
            if not rows.any():continue
            assert w>0
            c=np.array([x,.8+h,z],'f')-px[rows]
            f,u=B.masks(px[rows].astype('f'),c.astype('f'))
            if w>=.85:dark[rows]|=f
            possible[rows]|=f|u
            tests[rows]+=u
            tally['scan']+=f.size
        assert (v[dark]==0).all() and (v[~possible]==1).all()
        tally['partial']+=int(tests[~dark].sum())
        tally['affected']+=int((v<1).sum())
        for lanes in [1,2,4]:
            def cost(arr):return arr.reshape(len(px),-1,lanes).any(2).sum(1)
            use=cost(~dark)<cost(possible)
            a,c=cost(v<1),cost(v>0)
            for tag,val in [('loss',a),('selected',np.where(use,c,a)),('direct',use),('ideal',np.minimum(a,c))]:
                tally[tag+str(lanes)]+=int(val.sum())
    return tally
if __name__=='__main__':
    import inspect
    src=inspect.getsource(D.low).split('    return {k:dict')[0]
    assert src.count('append(stats(')==1
    ns=dict(vars(D),budget=budget)
    exec(src.replace('append(stats(','append(budget(')+'    return result\n',ns)
    ref=json.loads((base/'scene/count.json').read_bytes())['2']
    out={}
    for k,frames in ns['low'](2).items():
        x=sum(frames,Counter())
        assert all([x[t]==ref[k]['total'][u] for t,u in [('near','near'),('cone','cone'),('flat','eligibleCone')]])
        assert x['total']==8*ref[k]['total']['all']+56*x['near']
        scale={l:dict(savedOverLoss=(x['loss'+l]-x['selected'+l])*int(l)/x['total'],
                      savedOverAll=(64*x['flat']-x['selected'+l]*int(l))/x['total']) for l in '124'}
        out[k]=dict(totals=x,share=scale,frames=frames)
        print(k,x,scale)
    (base/'cross.json').write_text(json.dumps(out,indent=1)+'\n')
