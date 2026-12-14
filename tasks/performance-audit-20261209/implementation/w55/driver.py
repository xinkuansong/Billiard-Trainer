"""Use only cached driver tables. No extrapolation to opaque backboard work or a hardware clock rate."""
from pathlib import Path
import sys,statistics as st,json
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'w52'))
from trace52 import read,sha,group,xml,val,fmt
reference=read(here/'composite.json')
rows=[]
for case in ['stills','core']:
    d=Path(sys.argv[1])/case/'gesture'
    p=read(d/'pipeline.json')
    identity=read(here.parent/'w54/startup.json')[case]['hashes']
    def load(n):
        path=d/(n+'.xml')
        assert sha(path)==identity[path.name]
        return list(xml(path))
    gpu=group(load('metal-gpu-intervals'),'cmdbuffer-id')
    driver=[z for z in load('metal-driver-intervals') if fmt(z,'event-type')=='Command Buffer'and fmt(z,'event-label').startswith('Compositor (com.apple.coreanimation.display.primary ')]
    states=load('gpu-performance-state-intervals')
    def t(z):return (val(z,'start')-p['origin'])*1e-6
    def length(z):return val(z,'duration')*1e-6
    def span(x,y):return max(0,min(t(x)+length(x),t(y)+length(y))-max(t(x),t(y)))
    for a in reference['rows']:
        if a['kind']!=case or a['passes']!=35 or a['targetDeferred'] or (not a['full'] and a['k']!=2):continue
        r=p['rows'][a['k']-1]
        start=min(t(z) for c in r['commands']for z in gpu[c])
        # Require a single screen compositor buffer starting between generation and first work, overlapping that work.
        matches=[z for z in driver if fmt(z,'process')==r['owner'] and r['generation']<=t(z)<=start<=t(z)+length(z)]
        assert len(matches)==1,(case,r['k'],len(matches))
        enter=t(matches[0])
        frags=sorted([z for c in r['commands']for z in gpu[c] if fmt(z,'channel-name')=='Fragment'],key=t)
        assert len(frags)==35 and all(t(x)+length(x)<=t(y)+1e-6 for x,y in zip(frags,frags[1:]))
        assert 'Read Surface:' in fmt(frags[17],'event-label')
        assert abs(t(frags[33])-r['sampled'])<0.001
        v=dict(case=case,k=r['k'],miss=r['miss'],generationToDriver=enter-r['generation'],driverToGPU=start-enter,
            driverSpan=length(matches[0]),gpuToRoot=t(frags[17])-start,rootToTable=t(frags[33])-t(frags[17]),
            tableToDone=r['compComplete']-t(frags[33]),slack=a['margin'],preRoot=sum(map(length,frags[:17])),
            afterRoot=sum(map(length,frags[17:33])),last=sum(map(length,frags[33:])))
        for state in ('Minimum','Medium','Maximum'):
            v[state]=sum(span(x,y)for x in frags for y in states if fmt(y,'gpu-performance-state')==state)
        nxt=p['rows'][r['k']]
        nextFragments=[z for z in gpu[nxt['table']]if fmt(z,'channel-name')=='Fragment']
        v['nextStartsRelativeToRoot']=min(map(t,nextFragments))-t(frags[17])
        v['preRootOverlap']=sum(span(x,y)for x in frags[:17]for y in nextFragments)
        v['preRootFree']=v['preRoot']-v['preRootOverlap']
        rows.append({k:round(x,5)if type(x)==float else x for k,x in v.items()})
out=dict(rows=rows)
for name,test in [('onTime',0),('missed',1)]:
    sample=[z for z in rows if z['k']!=2 and z['miss']==test]
    out[name]={k:round(st.median(z[k]for z in sample),4)for k in rows[0] if k not in ("case","k","miss")}
    out[name]['n']=len(sample)
    print(name,out[name])
for z in rows:
    if z['k']==2:print(z)
(here/'driver.json').write_text(json.dumps(out,indent=1)+'\n')
