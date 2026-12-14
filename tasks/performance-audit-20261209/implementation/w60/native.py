"""Separate the very first rendered frame from the first direction actually shown."""
from callbacks import h,old,prior,read,sha,ms
from pathlib import Path
import json,sys
root=Path(sys.argv[1])
out={}
for wave,base in [(59,prior),(60,root)]:
    for branch in ('baseline','cached'):
        d=base/branch
        if not (d/'timing/delivery.json').exists():continue
        spec=f'{wave}-{branch}'
        g=read(old/'gesture.json')[branch] if wave==59 else read(h/(branch+'-gesture.json'))
        score=read(old/'delivery.json')[branch] if wave==59 else read(h/(branch+'-display.json'))
        r=read(d/'state.json')
        a=read(d/'timing/display.json')
        assert r['pid']==a['pid']==g['pid']==score['pid']
        assert g['sha']==sha(d/'state.json')
        assert a['raw']==sha(d/'timing/state.json')
        assert score['source']==sha(d/'timing/pipeline.json')
        rows=read(d/'timing/delivery.json')
        start=r['events'][0]['t']
        aims=[v for v in r['events'] if v['type']=='aim']
        def frame(i):
            z=a['frames'][i-1]
            v=next(y for y in rows if y['k']==i)
            t={k:ms(z[k],start) for k in ['will','did','commit','gpuStart','gpuEnd']}
            assert abs(t['will']-v['will'])<.001
            return dict(idx=i,old=z['m']==r['before']['pose'],
                model=[j for j,y in enumerate(aims,1)if y['pose']==z['m']],
                position=[j for j,y in enumerate(aims,1)if y['pose'][12:15]==z['p'][12:15]],
                shown=v['shown'],accepted=v['input'],agreement=v['matched'],**t)
        first=score['systemFirst'][0]
        shown=frame(first[0])
        assert shown['shown']==first[2] and shown['accepted']==first[1]
        prev=read(prior/branch/'state.json')
        prevs=[v for v in prev['events'] if v['type']=='aim']
        common=0
        for v,y in zip(aims,prevs):
            if any(v[k]!=y[k] for k in ('aim','pose','delta')):break
            common+=1
        res=out[spec]=dict(pid=r['pid'],state=g['sha'],display=sha(d/'timing/display.json'),pipeline=score['source'],
            first=frame(1),second=frame(2),firstShown=shown,firstTwo=[v['delta']for v in aims[:2]],
            firstCallback=g['inputs'][0]['panToAccepted'],sameBeforeAs59=r['before']==prev['before'],samePrefixAs59=common,
            accepted=len(aims),directions=score['directions'],dual=score['dualDirections'],over25=score['over25'],
            steadyLag=score['steadyLag'],noApp=score['noApp'],conflicts=score['conflicts'],joined=score['joined'],
            dualFirst=score['dualFirst'][0],lastShown=g['lastShown'],lastKept=g['lastKept'],solved=g['solved'],rest=g['rest'])
        print(spec,res['first'],res['second']['model'],res['second']['position'],first,res['directions'],res['dual'],res['steadyLag'])
(h/'native.json').write_text(json.dumps(out,indent=1)+'\n')
