"""Read-only audit. Run python3 -B tasks/render-sustained-20261212/adaptive/history11.py from repo root.
Outputs JSON to stdout. Archived GPU traces only, no timing or GPU commands.
"""
from pathlib import Path
import json,numpy as np,hashlib
task=Path('tasks/render-sustained-20261212')
def load(path):return json.loads(path.read_bytes())
jobs=['motion','cross','holdout','boundary','incidence']
groups=[('low','moving'),('low16','normal5'),('near','far'),('open','tight'),('open','tight')]

# One deterministic decision per source frame. A forward and its mirrored
# traversal must make the same choice. Column 0 in rules corresponds to j=0.
rules=((np.arange(4096)[:,None]>>np.arange(12))&1).astype(float)
def by_median(candidate,ref):
    g=(ref-candidate)/ref.sum(1,keepdims=True)
    point=g[:,:12]+g[:,::-1][:,:12]
    score=rules@point.T
    choose=lambda z:int(np.argmax(np.median(z,axis=1)))
    best=choose(score)
    fixed=0 if np.median(score[-1])<0 else -1
    cv=[];CVfixed=[];choices=[]
    for p in range(6):
        train=(np.arange(12)//2)!=p
        idx=choose(score[:,train])
        choices.append(idx)
        cv.extend(score[idx,~train])
        CVfixed.extend(score[-1 if np.median(score[-1,train])>0 else 0,~train])
    constant=float(np.median(score[fixed]))
    optimum=float(np.median(score[best]))
    return dict(fixed=constant,ceiling=optimum,extra=optimum-constant,states=np.where(rules[best])[0].tolist(),
                testMedian=float(np.median(cv)),testIncrement=float(np.median(cv)-np.median(CVfixed)),
                testFixed=float(np.median(CVfixed)),distinctFoldChoices=int(len(set(choices))),
                medianFirst6=float(np.median(score[63])),clairvoyant=float(np.median(g.clip(min=0).sum(1))))

def gainStats(q):
    return dict(median=float(np.median(q)),sides=[float(np.median(q[i::2])) for i in (0,1)],
                faster=int((q>0).sum()),leavePairMin=float(min(np.median(np.delete(q,[i,i+1])) for i in range(0,12,2))))
def margins(v,l):
    return dict(W=gainStats(1-v),L=gainStats(1-v/l))
def duplicate(l):
    return dict(median=float(np.median(1-l)),madFromZero=float(np.median(abs(1-l))),
                extremes=np.percentile(1-l,[0,100]).tolist())
def tails(G,H,cut):
    flat=G.reshape(-1,24)
    cpu=H.reshape(-1,24)
    out={}
    for name,ticks in {'switch':[6,18],'mirror':[17,5],'rest':[i for i in range(24) if i not in (5,6,17,18)]}.items():
        z=flat[:,ticks]
        out[name]=dict(n=int(z.size),overW95=int((z>cut).sum()),ms=np.percentile(z,[50,95,100]).tolist(),
                       encodeMs=np.percentile(cpu[:,ticks],[50,95]).tolist())
    out['switchToMirror']=float(np.median(flat[:,[6,18]]/flat[:,[17,5]]))
    out['overall']=dict(n=int(flat.size),overW95=int((flat>cut).sum()),ms=np.percentile(flat,[50,95,100]).tolist())
    return out
out=dict(notes=[
    'No cross-job absolute comparisons. Fractions are unitless gains; positive is faster. GPU and encode values in ms, never added together.',
    'All repeated #0..11 forward/reverse states remain paired. W is linearly interpolated between the same-round adjacent baseline groups at the same tick. Aggregate via ratio of sums per round, then median across 12 rounds.',
    'L comparison divides the alternative/W ratio by L/W using each arm’s own adjacent anchors. Extra sensitivity bar max(original,2*median(abs(1-L/W))). Stable requires positive both orders and minimum median after deleting any entire forward/reverse round pair above this bar against both W and L. Not a confidence interval.',
    'Ceiling exhausts 4096 masks selecting W or one alternative from current state only, no transition cost. Sum differences per round at matched ticks, divide by sum W, then maximize median. Observed arithmetic model only. M and J never ran together. L is a same-shader placebo.',
    'Held-out score uses the best mask on the other five pairs to predict the sixth; testIncrement subtracts the analogously trained best constant. Folds reuse inputs, not independent scenes. Clairvoyant takes the faster individual tick, including noise, not deployable.',
    'mixed sums all 48 ticks in the job, one policy per 24-tick segment. Numbers reconstructed from fixed arms, except recordedT. Unknown real user distribution, scheduling and switching costs.',
    'boundary switch = first tick after a T switch. Mirror maps the same input in reverse, where T did not just switch. W,L,M are non-switch controls at the same ticks. W95 comes from all W frames of this 24-tick segment. Same test cutoff across arms within that segment only.',
    'All repeated GPU times and outliers kept. Baseline drift or capture mismatch precludes claiming exact restoration. No inference to whole-scene or on-device speed.'
],jobs={})
digests={}
for job,names in zip(jobs,groups):
    rep=load(task/'angular'/(job+'.json'))
    folder=Path('output/local-test-runs')/rep['job']/'evidence'
    order=load(folder/'orders.json')
    run=load(folder/'sweep-time.json')
    rows=run['rows']

    manifest=load(folder.parent/'run.json')
    assert manifest['state']=='reclaimed'
    files=['orders.json','sweep-time.json','main.swift']+[k+'.metal' for k in sorted(set(order[0]))]
    hashes={k:hashlib.sha256((folder/k).read_bytes()).hexdigest() for k in files}
    assert all(manifest['evidence_sha256'][k]==v for k,v in hashes.items())
    assert hashes['L.metal']==hashes['W.metal']
    for k,v in hashes.items():
        if k in ['W.metal','M.metal']:assert digests.setdefault(k,v)==v
    swift=(folder/'main.swift').read_text()
    assert 'Array(0..<12)+Array((0..<12).reversed())+Array(12..<24)+Array((12..<24).reversed())' in swift
    assert 'tick=0;_=try t.batch(48)' in swift and 'frames=try t.batch(48)' in swift
    if job=='boundary':
        assert '==(j<6),"selection"' in swift
        boundaryInputs=run['views'],run['balls']
    if job=='incidence':assert boundaryInputs==(run['views'],run['balls'])
    rec=out['jobs'][job]=dict(job=rep['job'],sha256=hashes,frames=48*len(rows),drift=len(run['drift']),
                             duplicatePixels=rep['duplicate_pixels'],segments={})
    sets=[]
    seq=np.array(order)
    assert seq.shape[0]==12 and np.array_equal(seq[::2],seq[1::2,::-1])
    assert [(r['round'],r['index'],r['arm']) for r in rows]==[(i,j,a) for i,s in enumerate(seq) for j,a in enumerate(s)]
    full=lambda field:np.array([r[field] for r in rows]).reshape(*seq.shape,48)
    arr,enc=full('gpu'),full('encode')
    assert np.all(arr>0) and np.isfinite(arr).all()
    ids=np.arange(12)
    pos=np.stack([np.where(s=='W')[0] for s in seq])
    assert pos.shape==(12,4)
    arms=sorted(set(seq[0])&set('LMTJ'))
    for i,name in enumerate(names):
        y=arr[:,:,24*i:24*i+24]
        w=y[ids[:,None],pos]
        e=enc[:,:,24*i:24*i+24]
        ew=e[ids[:,None],pos]
        V={'W':w}
        B={}
        R={}
        E={'W':ew}
        m=rep['metrics'][name]
        for k in arms:
            j=np.argmax(seq==k,axis=1)
            lo=(pos*(pos<j[:,None])).max(1)
            hi=np.where(pos>j[:,None],pos,99).min(1)
            u=((j-lo)/(hi-lo))[:,None]
            B[k]=(1-u)*y[ids,lo]+u*y[ids,hi]
            V[k]=y[ids,j]
            E[k]=e[ids,j]
            R[k]=V[k].mean(1)/B[k].mean(1)
            assert np.allclose(1-R[k],m['tests'][k+'-W']['pairs'])
        bar=max(m['threshold'],2*np.median(abs(1-R['L'])))
        candidate='J' if 'J' in arms else 'M'
        sets.append((B[candidate],V[candidate],B['L'],V['L'],B.get('T'),V.get('T')))
        detail=rec['segments'][name]=dict(limit=m['threshold'],sensitivityBar=float(bar),sameShader=duplicate(R['L']),
            gpuP95={k:float(np.percentile(v,95)) for k,v in V.items()},
            fixed={},ceiling={k:by_median(V[k],B[k]) for k in ('L',candidate)})
        for k in arms:
            if k=='L':continue
            info=detail['fixed'][k]=margins(R[k],R['L'])
            if k==candidate:assert np.isclose(max(0,info['W']['median']),detail['ceiling'][k]['fixed'])
            info['stable']=bool(all(z['leavePairMin']>bar and min(z['sides'])>0 for z in info.values()))
        if job=='boundary':
            detail['arrival']={k:tails(V[k],E[k],detail['gpuP95']['W']) for k in V}
    WB,X,LB,L=map(lambda r:np.stack(r,axis=1),zip(*[pair[:4] for pair in sets]))
    def ratio(A,B):return A.sum((1,2))/B.sum((1,2))
    l=ratio(L,LB)
    mixed=rec['mixed']=dict(arm=candidate,first=names[0],second=names[1],L=duplicate(l))
    wmean=arr[ids[:,None],pos].mean(2)
    drift=np.abs(1-wmean[:,1:]/wmean[:,:-1])[np.diff(pos,axis=1)==1]
    mixed['sensitivityBar']=float(max(.05,2*np.median(drift),2*np.median(abs(1-l))))
    for k,mask in [('firstOnly',[1,0]),('secondOnly',[0,1]),('always',[1,1])]:
        alt=np.where(np.asarray(mask)[None,:,None],X,WB)
        mixed[k]=margins(ratio(alt,WB),l)
    if 'T' in arms:
        TB,T=map(lambda r:np.stack(r,axis=1),zip(*[pair[4:] for pair in sets]))
        mixed['recordedT']=margins(ratio(T,TB),l)
    for k in ('firstOnly','secondOnly','always','recordedT'):
        if k in mixed:
            mixed[k]['stable']=bool(all(z['leavePairMin']>mixed['sensitivityBar'] and min(z['sides'])>0 for z in mixed[k].values()))
out['frames']=sum(v['frames'] for v in out['jobs'].values())
print(json.dumps(out,indent=2,allow_nan=False))
