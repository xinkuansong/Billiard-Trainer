"""Join both full-display composites and separately scanned planes.
A reused surface is insufficient. Require its latest table command, unique compositor read and writer, and exact hardware swap.
"""
from pathlib import Path
import sys,bisect,collections,statistics as st,json
H=Path(__file__).resolve().parent
sys.path.insert(0,str(H.parent/'w52'))
from trace52 import *
d=Path(sys.argv[1]).resolve()
q=Trace(d.parent,d.parent,d.name,trial=True)
ds=q.d['frames']
p=read(d/'pan.json')
assert sha(d/'direct.json')==p['sha'] and p['pid']==q.n
assert q.e['frames']==read(d/'direct.json')['frames']
t0=q.stamp(ds[0]['will'])
rel=lambda t:round((t-t0)/1.e6,5) if t is not None else None
io=list(q.rows('metal-io-surface-access'))
commands=group(io,'cmdbuffer-id')
gpu=group(q.rows('metal-gpu-intervals'),'cmdbuffer-id')
complete=group(q.rows('metal-command-buffer-completed'),'cmdbuffer-id')
writers=group([i for i in io if val(i,'access-type')==1],'surface-id')
readers=group([i for i in io if val(i,'access-type')==0],'surface-id')
swapRows=list(q.rows('display-surface-swap'))
swaps=sorted((val(z,'timestamp'),val(z,'surface-id'),val(z,'generation-time'),q.queues.get(val(z,'swap-id')),val(z,'desired-presentation-time'),val(z,'layer1-surface-id'))for z in swapRows if fmt(z,'display-name')=='Built-In Display')
def lastGPU(c):
    return max((val(z,'start')+val(z,'duration') for z in gpu.get(c,[])),default=None)
def final(c):
    return max((val(z,'timestamp') for z in complete.get(c,[])),default=None)
def fragment(c):
    return [z for z in gpu.get(c,[])if fmt(z,'channel-name')=='Fragment']
def reads(c,s):
    return [val(z,'start')for z in fragment(c) if 'Read Surface:'in fmt(z,'event-label')and str(s) in fmt(z,'event-label').split(' ->')[0].split()]
def latestWrite(s,t):
    prior=[(val(i,'timestamp'),val(i,'cmdbuffer-id'))for i in writers[s] if val(i,'timestamp')<=t]
    return max(prior)[1] if prior else None
rows=[]
for f in ds:
    if not f.get('cmd') or f['will']>q.e['release']:continue
    src,cmd=f['surface'],f['cmd']
    k=f['idx']
    ref=q.stamp(f['receipt']) if f.get('receipt') else None
    targetEnd=lastGPU(cmd)
    assert abs(rel(targetEnd)-p['rows'][k-1]['end'])<.05
    res=dict(k=k,buffer=src,table=cmd,ready=rel(q.stamp(f['ready'])),will=rel(q.stamp(f['will'])),submit=rel(q.stamp(f['commit'])),end=rel(targetEnd),done=rel(final(cmd)),present=rel(q.stamp(f['req'])),receipt=rel(ref))
    candidates=[]
    for t,s,g,u,goal,layer in swaps:
        if not g or not u or not goal or t not in q.v or t<targetEnd or t>targetEnd+120000000:continue
        # Full-display and direct scan use different surfaces for the compositor.
        dest=layer if layer and s==src else s
        same=[val(z,'cmdbuffer-id')for z in writers.get(dest,[])if g<=val(z,'timestamp')<=u]
        same=list(dict.fromkeys(same))
        pair=[c for c in same if any(val(r,'access-type')==0 and val(r,'surface-id')==src for r in commands[c])]
        if len(pair)!=1:continue
        c=pair[0]
        tracks=[i for i in commands[c] if val(i,'access-type')==0 and val(i,'surface-id')==src]
        if latestWrite(src,min(val(i,'timestamp')for i in tracks))!=cmd: continue
        stamps=reads(c,src)
        if not stamps or not targetEnd<=min(stamps)<=t: continue
        if not all(lastGPU(a) and final(a) for a in same):continue
        if max(lastGPU(a)for a in same)>t:continue
        row=dict(output=s,plane=layer,generation=rel(g),queued=rel(u),goal=rel(goal),swap=rel(t),composer=c,commands=same,
                 targetRefresh=rel(q.v[bisect.bisect_left(q.v,goal)]),
                 owner=fmt(tracks[0],'process'),sampled=rel(min(stamps)),compEnd=rel(max(lastGPU(a)for a in same)),
                 compComplete=rel(max(final(a)for a in same)),passes=sum(len(fragment(a))for a in same),
                 appMatch=abs(t-ref)<10000 if ref else None)
        candidates.append(row)
    res['candidates']=len(candidates)
    if len(candidates)==1:
        res.update(candidates[0])
        extra=[]
        for r in readers.get(src,[]):
            c=val(r,'cmdbuffer-id')
            if c==res['composer'] or latestWrite(src,val(r,'timestamp'))!=cmd: continue
            readsAt=reads(c,src)
            if not readsAt: continue
            surfaces=sorted({val(a,'surface-id') for a in commands[c]if val(a,'access-type')==1})
            extra.append(dict(c=c,read=rel(min(readsAt)),end=rel(lastGPU(c)),owner=fmt(r,'process'),targets=surfaces))
        res['extra']=extra
        res['age']=round(res['swap']-res['will'],4)
        res['plannedAge']=round(res['targetRefresh']-res['will'],4)
        res['miss']=round((res['swap']-res['targetRefresh'])*.06)
    rows.append(res)
ok=[a for a in rows if a['candidates']==1]
assert len({z['swap'] for z in ok})==len(ok)
print('n,joined/receipt,conflict,miss,extra',len(rows),len(ok),sum(z['appMatch']is True for z in ok),sum(z['appMatch']is False for z in ok),collections.Counter(z['miss']for z in ok),sum(bool(a['extra'])for a in ok))
for z in rows[:8]:print(z['k'],*[round(z.get(key,0) or 0,2)for key in ('will','end','generation','queued','goal','targetRefresh','sampled','compEnd','swap','age')],z.get('output'),z.get('plane'),len(z.get('extra',[])))
steady=[z for z in ok if z['will']>=300 and z['appMatch'] and z['swap']<=1000*(q.e['release']-ds[0]['will'])]
print('steady',len(steady),[round(st.median(z[k]-z[l]for z in steady),3) for k,l in [('end','will'),('compEnd','end'),('swap','compEnd'),('goal','will'),('swap','will')]]if steady else None)
(d/'pipeline.json').write_text(json.dumps(dict(source=p['sha'],xml=q.files,origin=t0,rows=rows,steady=[a['k']for a in steady]),indent=1))
