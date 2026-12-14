"""Break the native interval into its three observed segments. No hidden GPU timestamps inferred."""
from pathlib import Path
import sys,json,math,statistics as st,struct,itertools
h=Path(__file__).resolve().parent
p=Path(sys.argv[1])/'device/shot'
q=Path(sys.argv[2])/'rack/device/A'
read=lambda f:json.loads(f.read_bytes())
s=read(p/'state.json')
a=read(q/'state.json')
b=read(p/'block.json')
start,contact,stop=[u['t']for u in b['inputs'][:3]]
t,c=1000*(stop-start),1000*(contact-start)
rows=read(h/'ledger.json')
w=sorted((e for e in b['events']if e['event']=='will'),key=lambda e:e['start'])
assert len(w)==len(rows) and all(r['will']<=r['did']<=r['get']<=r['ready'] and r['sameThread'] for r in rows)
assert all(x['ready']<=y['will'] for x,y in zip(rows,rows[1:]))
def quant(vals):
    z=sorted(vals)
    return dict(n=len(z),median=round(st.median(z),5),p95=round(z[math.ceil(.95*len(z))-1],5),max=round(z[-1],5))
def segment(l,r):
    group=[(x,y)for x,y in zip(rows,rows[1:]) if x['shown'] and l<=x['shown']<r and y['shown'] and l<=y['shown']<r]
    return dict(readSpacing=quant(y['will']-x['will']for x,y in group),
                readToAcquireStart=quant(x['get']-x['will']for x,y in group),
                acquiring=quant(x['ready']-x['get']for x,y in group),
                readyToNextRead=quant(y['will']-x['ready']for x,y in group),
                readyToShown=quant(x['shown']-x['ready']for x,y in group),
                over20ReadyToNextRead=sum(y['will']-x['ready']>20 for x,y in group),
                intervalsBetween=quant(y['shown']-x['shown'] for x,y in group))
def delta(k,axis=0):
    decode=lambda v:struct.unpack('>f',struct.pack('>I',int(v)))[0]
    return dict(delta=decode(s[k]['time'])-decode(a[k]['time']),events=[(x,y) for x,y in itertools.zip_longest(a[k]['events'],s[k]['events']) if x!=y])
tail=[(x,y) for x,y in zip(rows,rows[1:]) if x['shown']>=t]
motion=[(x,y)for x,y in tail if w[x['index']]['p']!=w[y['index']]['p']]
z=next(i for i,(x,y)in enumerate(reversed(tail))if y['shown']-x['shown']<20)
indices=[x['index'] for x,y in tail[-z:]]+[tail[-1][1]['index']]
out=dict(stroke=segment(0,c),steadyStroke=segment(200,c),roll=segment(c,t),steadyRoll=segment(c+200,t),
  comparisons={k:delta(k) for k in ['solved','next']},allPhasesOrder='will did get ready [next will]',
  firstMovingBallPastContactMs=next(x['shown']-c for x,y in zip(rows,w) if x['shown']>c and any(m[12:15]!=n[12:15] for m,n in zip(y['poses'][:16],s['initial'][:16]))),
  firstChildTranslationMs=next(x['shown'] for x,y in zip(rows,w) if x['shown'] and not y['hidden'] and y['poses'][17][12:15]!=s['initial'][17][12:15]),
  tailCameraChanges=len(motion),stableCameraChanges=sum(x['stable']and y['stable']for x,y in motion),
  tailLastCameraChange=motion[-1][1]['shown']-t,tailLastRun=dict(n=z,start=rows[indices[0]]['shown']-t,end=rows[indices[-1]]['shown']-t,
    sampledSame=all(w[k]['poses']==w[indices[0]]['poses'] and w[k]['p']==w[indices[0]]['p'] and w[k]['hidden']==w[indices[0]]['hidden'] for k in indices)))
print(out)
(h/'stages.json').write_text(json.dumps(out,indent=1)+'\n')
