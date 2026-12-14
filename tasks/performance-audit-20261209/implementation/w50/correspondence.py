"""Trace a changed model pose to its own renderer callbacks and drawable.
This is a separate attribution test, not a tolerance or an override for strict equality.
"""
from pathlib import Path
import json,struct,sys,statistics,hashlib
home=Path(sys.argv[1])
path=home/'probe/state.json'
doc=json.loads(path.read_bytes())
strict=json.loads((Path(__file__).parent/'summary.json').read_bytes())
assert hashlib.sha256(path.read_bytes()).hexdigest()==strict['rawSHA'] and doc['status']=='done'
stages={s['name']:s for s in doc['stages']}
transitions={}
for a,b in [('entry','back2D'),('direct','return3D'),('return3D','staleFailure'),('beforeFailure','fallback3D'),('fallback3D','fallbackReturn')]:
    transitions[a+'-'+b]={k:stages[a][k]==stages[b][k] for k in ('pose','center')}
frames=doc['frames']
models,poses,positions={},{},{}
def values(v):return struct.unpack('<16f',struct.pack('<16I',*v))
def ms(end,start):return round((end-start)*1000,3)
def unique(d,k,v):
    assert d.setdefault(k,v)==v
maxdiff=0
diff=set()
exact=0
for i,f in enumerate(frames):
    assert f['id']==i+1 and 0<f['issue']<=f['encode']<=f['willAt']<=f['didAt']<=f['submit']<=f['gpuStart']<=f['gpuEnd']<=f['present']
    if i:assert frames[i-1]['present']<f['present']
    m,p=tuple(f['willModel']),tuple(f['will'])
    assert len(m)==len(p)==16 and list(m)==f['didModel'] and list(p)==f['did']
    assert m[12:15]==p[12:15]
    unique(models,m,p)
    unique(poses,p,m)
    unique(positions,p[12:15],p)
    exact+=m==p
    diff.update(j for j in range(16) if m[j]!=p[j])
    maxdiff=max(maxdiff,max(abs(x-y) for x,y in zip(values(m),values(p))))
result=[]
for s in doc['samples']:
    group=[f for f in frames if f['sample']==s['n']]
    a,b=s['changes']
    t=b['time']
    assert a['aim']!=b['aim'] and a['pose']!=b['pose'] and s['before']!=a['pose'] and s['before']!=b['pose']
    # Match all bits in a single space. Never infer contents from the request tag.
    def find(model,after):
        frame=next(f for f in group if f['willModel']==model)
        assert frame['willAt']>=after and frame['present']<s['release']
        assert models[tuple(model)]==tuple(frame['will'])
        assert all(f['will']!=frame['will'] for f in group if f['id']<frame['id'])
        return frame
    first=find(a['pose'],a['time'])
    second=find(b['pose'],t)
    held=find(s['held'],t)
    assert all(f['willModel']==a['pose'] for f in group if f['id']<second['id'])
    # Keep failures after release too. Commands enqueued during the drag can still render later.
    mismatches=[dict(id=f['id'],willFromRelease=ms(f['willAt'],s['release']),presentFromRelease=ms(f['present'],s['release']),
                     matchesImmediate=f['willModel']==b['pose'])
                for f in group if f['id']>=held['id'] and f['willModel']!=s['held']]
    assert all(s[k] for k in ('rest','released','solvedCurrent'))
    pair=[(f['id'],f['input'],1 if f['willModel']==a['pose'] else 2 if f['willModel']==b['pose'] else 'held') for f in group if f['id']<=held['id']]
    previous=group[group.index(second)-1]
    row=dict(n=s['n'],requestInputPose=pair,secondFrameOrdinal=group.index(second)+1,
        inputGap=ms(t,a['time']),firstMS=ms(first['present'],a['time']),secondMS=ms(second['present'],t),
        beginToSecond=ms(second['present'],s['begin']),heldMS=ms(held['present'],t),
        displayedGap=ms(second['present'],first['present']),
        issueRelativeToInput=ms(second['issue'],t),issueToEncode=ms(second['encode'],second['issue']),
        encodeAfterFirstDisplay=ms(second['encode'],first['present']),
        encodeToSubmit=ms(second['submit'],second['encode']),gpuStartAfterSubmit=ms(second['gpuStart'],second['submit']),
        gpuSpan=ms(second['gpuEnd'],second['gpuStart']),presentAfterGpu=ms(second['present'],second['gpuEnd']),
        inputToEncode=ms(second['encode'],t),inputToWill=ms(second['willAt'],t),inputToSubmit=ms(second['submit'],t),
        submitToPresent=ms(second['present'],second['submit']),prevPoseStillDisplayedAt=ms(previous['present'],t),
        heldMaxModelChange=max(abs(x-y) for x,y in zip(values(b['pose']),values(s['held']))),
        immediatePoseFrames=sum(f['willModel']==b['pose'] for f in group))
    row['heldUnchangedThroughAllQueuedFrames']=not mismatches
    row['heldMismatches']=mismatches
    result.append(row)
summary=dict(rawSHA=strict['rawSHA'],switchPairEqual=transitions,
    frames=len(frames),positive=sum(f['present']>0 for f in frames),distinctModels=len(models),
    distinctPresentations=len(poses),distinctPositions=len(positions),strictEqual=exact,differentIndices=sorted(diff),
    maxComponentDifference=maxdiff,rows=result,
    medians={k:statistics.median(s[k] for s in result) for k in result[0] if k not in ('n','heldMismatches','heldUnchangedThroughAllQueuedFrames','requestInputPose','heldMaxModelChange','immediatePoseFrames')})
print(json.dumps(summary,indent=1))
