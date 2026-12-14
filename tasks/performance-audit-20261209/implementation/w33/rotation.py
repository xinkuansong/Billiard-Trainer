"""Texture reuse and input cadence, for W33's two actual-device app records."""
import json,sys
from pathlib import Path
from collections import Counter
from wake import stats,read

def inspect(root):
    r=read(root/'motion.json')
    ev=r['events']
    result={}
    shown={e['j']:e['t'] for e in ev if e['k']=='on'}
    for n in sorted({e['i']//72 for e in r['inputs']}):
        inputs=[e for e in r['inputs'] if e['i']//72==n]
        a=inputs[0]['wake']; b=inputs[-1]['end']
        def take(k):
            return sorted([x for x in ev if x['k']==k and a<=x['t']<=b],key=lambda x:x['t'])
        g=take('get')
        w=take('will')
        last={}; repeat=[]
        for i,x in enumerate(g):
            texture=x['texture']
            if texture in last:
                ix=last[texture]
                prev=shown[g[ix]['j']]; successor=shown[g[ix+1]['j']]
                assert prev>0 and successor>0
                repeat.append(dict(distance=i-ix,ms=(x['end']-x['t'])*1000,oldStart=(x['t']-prev)*1000,
                                   oldEnd=(x['end']-prev)*1000,nextEnd=(x['end']-successor)*1000))
            last[texture]=i
        long=[e for e in repeat if e['ms']>5]
        result[['A1','B1','B2','A2'][n]]=dict(
            getCount=len(g),textureCount=len(last),reuse=Counter(x['distance'] for x in repeat),
            firstMS=[round((x['end']-x['t'])*1000,3) for x in g[:4]],
            slow=len(long),startedBeforeOld=sum(x['oldStart']<0 for x in long),
            nearSame=sum(abs(x['oldEnd'])<=1 for x in long),nearNext=sum(abs(x['nextEnd'])<=1 for x in long),
            nearEither=sum(min(abs(x['oldEnd']),abs(x['nextEnd']))<=1 for x in long),
            mainGets=sum(x.get('main',False) for x in g) if all('main' in x for x in g) else None,
            mainWills=sum(x.get('main',False) for x in w) if all('main' in x for x in w) else None,
            ticks=len(take('tick')), requests=len(take('request')), requestModeTicks=sum(t['manual'] for t in take('tick')),
            modeTransitions=[x for x in ev if x['k']=='mode' and x['n']==n],
            requestIntervals=stats((v['t']-u['t'])*1000 for u,v in zip(take('request'),take('request')[1:])),
            inputIntervals=stats((v['wake']-u['wake'])*1000 for u,v in zip(inputs,inputs[1:])),
            scheduledGap=stats((v['wake']-u['end'])*1000 for u,v in zip(inputs,inputs[1:])),
            repeats=sum(x['pose']==y['pose'] for x,y in zip(w,w[1:])),
            distinctWill=len({tuple(x['pose']) for x in w}),rawInputPoseMatches=sum(any(y['pose']==x['pose'] for y in inputs) for x in w))
    return result

if __name__=='__main__':print(json.dumps(inspect(Path(sys.argv[1])),indent=2))
