"""Check the last explicit wake separately from active ticks, including zero receipts."""
from pathlib import Path
import json,sys,hashlib
h=Path(__file__).resolve().parent
prior=json.loads((h/'result.json').read_bytes())
out={}
for arm in ('A','B'):
    p=Path(sys.argv[1])/arm
    for name in ['state.json','block.json']:
        assert hashlib.sha256((p/name).read_bytes()).hexdigest()==prior['sha256'][arm+'/'+name]
    state=json.loads((p/'state.json').read_bytes())
    data=json.loads((p/'block.json').read_bytes())
    stop=next(x['t'] for x in data['inputs'] if x['action']=='stop')
    source=sorted(data['events'],key=lambda x:x['id'])
    group=lambda k:[x for x in source if x['event']==k]
    stamps={x['id']:x['time'] for x in group('shown')}
    gpu={x['drawable']:x for x in group('gpu53')}
    rows=[(gpu[x['drawable']],stamps[x['id']],w) for x,w in zip(group('get'),group('will'))]
    last=next(w for c,t,w in reversed(rows) if t>0)
    def delta(w):
        return [k for k in ('m','p','poses65') if last[k]!=w[k]]
    def span(a,b):
        return dict(calls=sum(a<=t<b for t,_ in state['calls']),
                    encoded=sum(a<=c['encode']<b for c,_,_ in rows),
                    shown=sum(a<=t<b for _,t,_ in rows),
                    unmatchedPoseVsLast=sum(a<=c['encode']<b and bool(delta(w)) for c,t,w in rows))
    latest=max(t for t,tick in state['calls'] if tick)
    final,receipt,w=rows[-1]
    assert state['calls'][-1][1]==0 and final['issued']>=state['calls'][-1][0]
    out[arm]=dict(stopTo7=span(stop,stop+7),oneToSeven=span(stop+1,stop+7),
         lastOrdinary=latest-stop,finalExplicit=final['issued']-stop,finalGPU=final['gpuEnd']-stop,
         finalShown=receipt-stop if receipt else None,finalPoseDiff=delta(w),
         zeroReceiptsAtEncodeSecondsAfterStop=[c['encode']-stop for c,t,w in rows if t==0],
         afterLastMotion=max(t-stop for c,t,w in rows if t and delta(w)),
         positiveWithFinalPoseAfterOne=sum(stop+1<=t<stop+7 and not delta(w) for c,t,w in rows),
         motionCameraOrNodesVsPrevious=sum(t>stop and (u['poses65'],u['p'])!=(v['poses65'],v['p'])
                for (_,_,u),(_,t,v) in zip([x for x in rows if x[1]],[x for x in rows if x[1]][1:])))
print(out)
(h/'tail.json').write_text(json.dumps(out,indent=2)+'\n')
