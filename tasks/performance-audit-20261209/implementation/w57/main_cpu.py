"""Look up the main-thread samples between input callbacks, separately from the input's dispatch delay."""
from pathlib import Path
from collections import Counter
import json,sys
h=Path(__file__).resolve().parent
gate=Path(sys.argv[1]).name=='gate'
outDir=h/'gate' if gate else h
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import read,sha,xml,val,fmt,et
t=Path(sys.argv[1])
app=['FreePlayView.','PoolBallFace.','LivePress57','DailyTemplateHeader','WatchBusy57','DailyLayoutMetrics','ShotPlayerCameraButtons','BTShotInstrumentColumn','LiveAimWheel','PositionPlayViewModel.','CameraRig.','AngleSceneView.','DailyClearanceController.','DailyStatusCluster','MobileTableRendering.','AngleTrainingScene.','DailyHUD','TableFPSReadout','BTPlayerViewGlyph']
def analyze(p,source,group):
    f=p/'timing'
    timing=read(outDir/source)
    prior=read(outDir/'delivery.json')[group]
    assert sha(outDir/source)==prior['input'] and timing['source']==sha(f/'state.json')
    tree=et.parse(f/'time-profile.xml')
    idx={x.get('id'):x for x in tree.iter()if x.get('id')}
    def at(x):return idx[x.get('ref')]if x.get('ref')else x
    waits=list(xml(f/'ca-client-buffer-wait-interval.xml'))
    loops=list(xml(f/'runloop-events.xml'))
    out=[]
    for burst,obs in zip(timing['runs'],prior['rows'],strict=True):
        t0=burst['origin']
        def ms(time):return round((time-t0)/1e6,5)
        threads={at(row[1]).get('fmt','')for row in tree.iter('row')}
        thread,=[k for k in threads if 'Main Thread' in k and ('pid: '+str(timing['pid'])+')') in k]
        assert all(z['thread']==thread for z in obs['roots'])
        assert 'Main Thread' in thread and str(timing['pid'])in thread
        a,b,c=obs['firstEnd'],obs['secondSent'],obs['secondReceived']
        events=[dict(t=ms(val(z,'timestamp')),type=fmt(z,'interval-type'),event=fmt(z,'event-type'))for z in loops
        if fmt(z,'thread')==thread and a<=ms(val(z,'timestamp'))<c]
        rows=[]
        for row in tree.iter('row'):
            x=ms(int(at(row[0]).text))
            if not a<=x<c or at(row[1]).get('fmt')!=thread:continue
            stack=[at(k).get('name','?')for k in at(row[-1])]
            visible=[v for v in stack if any(k in v for k in app)]
            def hit(*keys):return any(any(k in v for k in keys)for v in stack)
            tag='commit' if hit('CA::Transaction::commit(')else 'view' if hit('ViewRendererHost','GraphHost','ViewGraph','SwiftUI','AG::Graph','AttributeGraph','ViewBodyAccessor','GraphRoot','updateGraph')else 'other'
            hits=[k for k in app if hit(k)]
            rows.append(dict(t=x,afterSend=x>=b,state=at(row[4]).get('fmt'),weightNs=int(at(row[5]).text),tag=tag,hits=hits,
                 top=stack[0][:115],application=[z[:140]for z in visible[:4]],context=[z[:115] for z in stack if any(k in z for k in ('GraphHost','ViewRendererHost','ViewGraph','AG::Graph','CA::Transaction::commit('))][:3]))
        def summarize(samples):
            return dict(n=len(samples),states=dict(Counter(x['state']for x in samples)),category=dict(Counter(x['tag']for x in samples)),
                        hits=dict(Counter(k for x in samples for k in x['hits'])))
        wait=[dict(start=ms(val(z,'start')),duration=val(z,'duration')/1e6)for z in waits if fmt(z,'thread')==thread and ms(val(z,'start'))<c and ms(val(z,'start')+val(z,'duration'))>a]
        first=summarize(rows)
        second=summarize([x for x in rows if x['afterSend']])
        out.append(dict(mode=burst['mode'],gapMs=round(c-a,4),all=first,queued=second,mainBufferWait=wait,events=events,samples=rows))
        print(burst['mode'],round(c-a,2),first['n'],first['category'],second,wait,[(k['t'],k['event'])for k in events if k['type']=='individual_iteration'][:6])
    return dict(xml={n:sha(f/(n+'.xml'))for n in ['time-profile','runloop-events','ca-client-buffer-wait-interval']},runs=out)
result=dict(delivery=sha(outDir/'delivery.json'),press=analyze(t,'timing.json','press'))
(outDir/'main.json').write_text(json.dumps(result,indent=1,ensure_ascii=False)+'\n')
