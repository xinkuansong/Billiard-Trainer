"""Timing between positive receipts with changed centres. Excludes static lead and tail, retains intervening holds."""
import sys,json,math,statistics as st
from observed import folder,read,sha
if not __debug__:raise RuntimeError('assertions required')
def changed(folder,tag):
    p=folder/tag/'block.json'
    b=read(p)
    assert [v['action']for v in b['inputs']]==['strike','contact','stop','toThird']
    a,c,t=[x['t']for x in b['inputs'][:3]]
    def events(k):
        return sorted([v for v in b['events']if v['event']==k],key=lambda v:v['start'])
    times={v['id']:v['time']for v in b['events']if v['event']=='shown'}
    w,g=events('will'),events('get')
    assert len(w)==len(g)==len(times)
    pairs=[(times[j['id']],i)for i,j in zip(w,g) if times[j['id']]>0]
    assert [x for x,_ in pairs]==sorted(set(x for x,_ in pairs))
    def segment(start,stop,club):
        r=[(x,v)for x,v in pairs if start<=x<stop]
        obs=[]
        for (x,u),(y,v) in zip(r,r[1:]):
            if club and (u['hidden'] or v['hidden']):continue
            if any(u['poses'][i][12:15]!=v['poses'][i][12:15]for i in ([17]if club else range(16))):
                obs.append((y,x))
        changes=[y for y,x in obs]
        d=[1000*(z-y) for y,z in zip(changes,changes[1:])]
        repeats=sum(1 for (_,prev),(cur,_) in zip(obs[1:],obs)if prev!=cur)
        return dict(n=len(r),changes=len(d)+1,repeatsBetween=repeats,
            firstFromWindow=1000*(changes[0]-start),lastToEnd=1000*(stop-changes[-1]),
            share=100*sum(dt<=20 for dt in d)/len(d),slow=sum(dt>20 for dt in d),
            p95=sorted(d)[math.ceil(.95*len(d))-1],max=max(d),
            timeMs=[round((v-start)*1000,3)for v in changes])
    return dict(sha=sha(p),stroke=segment(a,c,True),early=segment(c,c+2,False),
        roll=segment(c,t,False),late=segment(c+2,t,False))
if __name__=='__main__':
    out={tag:changed(folder,tag) for tag in ['A1','B1','B2','A2']}
    print(json.dumps(out,indent=1,allow_nan=False))
