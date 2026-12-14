from pathlib import Path
from statistics import mean,median
import sys,math,json,hashlib
b=Path(__file__).resolve().parent
def pct(a,z=.95):
    return sorted(a)[math.ceil(len(a)*z)-1] if a else None
def nums(a):
    return dict(count=len(a),mean=mean(a) if a else None,p50=median(a) if a else None,p95=pct(a),maximum=max(a) if a else None,total=sum(a))
def frames(e):
    w=sorted([r for r in e if r['k']=='will'],key=lambda x:x['t'])
    g=sorted([r for r in e if r['k']=='get'],key=lambda x:x['t'])
    on={r['j']:r['t'] for r in e if r['k']=='on'}
    assert len(on)==sum(r['k']=='on' for r in e)
    if any(r.get("custom") for r in w+g):
        # Custom pass acquires its drawable before touching SceneKit. Associate both
        # records using the tick's unique command encoding interval, not ordinal order.
        intervals=[r for r in e if r['k']=='submit']
        result=[]
        for s in intervals:
            us=[u for u in w if u['custom'] and s['start']<=u['t']<=s['encoded']]
            vs=[v for v in g if v['custom'] and s['t']<=v['t']<=v['end']<=s['start']]
            assert len(us)==len(vs)==1,(s,len(us),len(vs))
            u,v=us[0],vs[0]
            result.append((u,v,on.get(v['j'],0)))
        assert len(set(v['j'] for u,v,o in result))==len(result)==sum(v['custom'] for v in g)==sum(u['custom'] for u in w)
        assert len(intervals)==len([r for r in e if r['k']=='gpu' and r['status']==4 and not r['error']])
        assert not any(r['k']=='failed' or (r['k']=='threadEnd' and not r['stopped']) for r in e)
        return sorted(result,key=lambda row:row[0]['t'])
    assert len(w)==len(g) and all(u['t']<=v['t']<=v['end']<=s['t'] for u,v,s in zip(w,g,w[1:]+[dict(t=math.inf)]))
    return [(u,v,on.get(v['j'],0)) for u,v in zip(w,g)]
def match(x,wg,end):
    samples=[];noWill=0;noMatch=0
    for r,s in zip(x,x[1:]+[dict(start=end)]):
        visible=[(u,v,o) for u,v,o in wg if r['end']<=u['t']<s['start']]
        hit=next(((u,v,o) for u,v,o in visible if u['pose'][12:15]==r['pose'][12:15] and o>=max(u['t'],v['end'])),None)
        if not hit:
            if not visible:noWill+=1
            else:noMatch+=1
            continue
        u,v,o=hit
        samples.append(dict(i=r['i'],j=v['j'],startToDisplay=1000*(o-r['start']),startToEnd=1000*(r['end']-r['start']),endToWill=1000*(u['t']-r['end']),willToGet=1000*(v['t']-u['t']) if not v['custom'] else None,get=1000*(v['end']-v['t']),getToDisplay=1000*(o-v['end'])))
    return {'noWill':noWill,'noMatch':noMatch,'stats':{k:nums([r[k] for r in samples if r[k] is not None]) for k in ['startToDisplay','startToEnd','endToWill','willToGet','get','getToDisplay']},'samples':samples}
def run(f):
    e=json.loads(f.read_text())['events']
    wg=frames(e)
    out={'raw':str(f),'sha256':hashlib.sha256(f.read_bytes()).hexdigest(),'frameCount':len(wg),'modes':[]}
    for n in (0,1):
        x=[r for r in e if r['k']=='input' and r['n']==n]
        assert len(x)==72 and all(r['enabled'] for r in x)
        a=x[0]['wake'];z=next(r['t'] for r in e if r['k']=='release' and r['n']==n)
        active=[(u,v,o) for u,v,o in wg if a<=u['t']<z]
        assert all(o>v['end'] for u,v,o in active)
        s=match(x,wg,z)
        s['ms']=1000*(z-a)
        s['willToDisplay']=nums([1000*(o-u['t']) for u,v,o in active])
        s['willToGet']=nums([1000*(v['t']-u['t']) for u,v,o in active])
        s['get']=nums([1000*(v['end']-v['t']) for u,v,o in active])
        s['getToDisplay']=nums([1000*(o-v['end']) for u,v,o in active])
        s['sameEye']=sum(u['pose'][12:15]==v['pose'][12:15] for (u,_,_),(v,_,_) in zip(active,active[1:]))
        s['inputWall']=nums([1000*(r['end']-r['start']) for r in x])
        out['modes'].append(s)
        print(f.parent.name,n,'active',len(active),'unseen',s['noWill'],s['noMatch'],'input-p50,p95',*[round(s['stats']['startToDisplay'][k] or 0,2) for k in ['p50','p95']],'wait,pre,get,post',*[round(s[k]['mean'],2) for k in ['willToDisplay','willToGet','get','getToDisplay']])
    return out
if __name__=='__main__':
    p=Path(sys.argv[1])
    (b/'history.json').write_text(json.dumps({k:run(p/k/'motion.json') for k in ('A1','B1','B2','A2')},indent=1))
