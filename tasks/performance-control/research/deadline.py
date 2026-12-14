"""What current trajectory could possibly be in each W74 frame, without guessing at pixels?"""
from aim import root,digest,read
from direct import summary
from collections import Counter
import json,statistics as st
if not __debug__:raise RuntimeError('assertions required')
p=root/'output/performance-daily-wave74-20261214/device/direct'
s=read(p/'state.json')
a=summary(p)
e=read(p/'block.json')['events']
def ev(t,key='start'):
    return sorted((v for v in e if v['event']==t),key=lambda v:v[key])
def stages(*names):
    out={}
    for row in s['events71']:
        if row['stage'] in names:
            assert row['g'] not in out
            out[row['g']]=row
    return out
req=stages('request')
q=stages('queue')
r=stages('return')
w=stages('routeEnd','applyEnd')
assert len(q)==len(r)==len(w)==31 and list(q)==list(r)==list(w)
assert len(set(tuple(v['aim'])for v in s['steps']))==79
assert all(r[g]['end']<=r[g]['delivery']<=r[g]['t']<=w[g]['t'] for g in w)
assert all(tuple(req[j]['aim'])==tuple(s['steps'][j-6]['aim']) for j in range(6,85))
display={v['id']:v['time'] for v in ev('shown','cb')}
poses={tuple(v['pose'][12:15]):v['index'] for v in s['steps']}
cut=ev('will')[0]['start']+.300
def ms(t):return round(t*1000,5)
def bound():
    frames=[]
    for a,b,c,d in zip(ev('will'),ev('did'),ev('get'),ev('gpu74','encode'),strict=True):
        shown=display[c['id']]
        if a['start']<cut or not shown:continue
        end=d['beforePresent']
        assert c['drawable']==d['drawable'] and d['encode']<=a['start']<=b['end']<=end<=d['gpuEnd']<=shown
        i=poses[tuple(a['p'][12:15])]
        g=i+5
        assert req[g]['n']==i and req[g]['t']<=a['start']
        def phase(t):
            if g not in q:return 'unselected'
            if q[g]['queued']>t:return 'notQueued'
            if r[g]['start']>t:return 'waiting'
            if r[g]['end']>t:return 'computing'
            if r[g]['delivery']>t:return 'returnPending'
            if w[g]['t']>t:return 'delivered'
            return 'written'
        recent=max(h for h in r if r[h]['delivery']<=end)
        frames.append(dict(camera=i,request=g,latestPossibleInput=req[recent]['n'],
             minimumLag=i-req[recent]['n'],drag=shown<s['lift'],liftMS=ms(shown-s['lift']),
             fromRequestToRenderMS=ms(d['encode']-req[g]['t']),fromRequestToEndMS=ms(end-req[g]['t']),
             fromQueueToEndMS=ms(end-q[g]['queued']) if g in q else None,
             returnAfterEndMS=ms(r[g]['delivery']-end) if g in r else None,
             displayAfterEndMS=ms(shown-end),atEnd=phase(end),atPresentation=phase(shown)))
    return frames
frames=bound()
items=[v for v in frames if v['drag']]
assert len(items)==len(set(v['camera']for v in items))==59
def stats(group,k):
    nums=[v[k]for v in group if v[k] is not None]
    return [len(nums),min(nums),st.median(nums),max(nums)] if nums else []
result=dict(source={name:digest(p/name) for name in ['state.json','block.json']},
     end=Counter(v['atEnd']for v in items),shown=Counter(v['atPresentation']for v in items),
     latestLag=Counter(v['minimumLag'] for v in items),
     times={k:stats(items,k)for k in items[0] if k.endswith('MS') and k!='liftMS'},
     frames=frames)
if __name__=='__main__':print(json.dumps(result,indent=1,allow_nan=False))
