"""CPU only. From repo root run python3 -B tasks/render-sustained-20261212/workload/validate12.py.
Stdout is the JSON report. Does not invoke any measurement or GPU program.
"""
from pathlib import Path
import json,numpy as np
d=Path('tasks/render-sustained-20261212/adaptive')
def read(k):return json.loads((d/(k+'.json')).read_bytes())
c=read('cost11')
import sys,hashlib
sys.path.insert(0,str(d))
from cost11 import grid
samples=[]
series={}
outRows={}
for key,z in c.items():
    case,k=key.rsplit('-',1)
    job=read(case)
    data=read(job['stream'])
    seg=(k=='second')
    shot=(data['segments'][seg] if 'segments'in data else data)['job']
    m=job['metrics'][k]; t=m['tests']
    g=np.array(t['R-W']['pairs']);l=np.array(t['L-W']['pairs']);v=1-(1-g)/(1-l)

    robust=min([np.median(np.delete(x,[j,j+1])) for x in (g,v) for j in range(0,12,2)])
    tested=min(min(np.median(x[j::2]) for j in range(2)) for x in (g,v))
    label=bool(robust>m['stress'] and tested>0)
    assert np.isclose(np.median(g),z['gain'])
    assert np.isclose(np.median(g),t['R-W']['gain'])
    if case not in series:
        folder=Path('output/local-test-runs')/job['job']/'evidence'
        manifest=json.loads((folder.parent/'run.json').read_bytes())
        for filename in ('sweep-time.json','main.swift','W.metal','L.metal','R.metal'):
            assert hashlib.sha256((folder/filename).read_bytes()).hexdigest()==manifest['evidence_sha256'][filename]
        assert manifest['evidence_sha256']['W.metal']==manifest['evidence_sha256']['L.metal']
        assert 'Array(0..<12)+Array((0..<12).reversed())+Array(12..<24)+Array((12..<24).reversed())' in (folder/'main.swift').read_text()
        raw=(folder/'sweep-time.json').read_bytes()
        assert hashlib.sha256(raw).hexdigest()==manifest['evidence_sha256']['sweep-time.json']
        run=json.loads(raw)
        assert run['balls']==hashlib.sha256(np.array(data['balls'],'<f4').tobytes()).hexdigest()
        ordered=[ [q for q in run['rows'] if q['round']==j] for j in range(12) ]
        paired=[]
        for line in ordered:
            ids=[q['index'] for q in line if q['arm']=='W']
            i=next(q['index'] for q in line if q['arm']=='R')
            left=max(k for k in ids if k<i);right=min(k for k in ids if k>i)
            get=lambda j:np.array(line[j]['gpu'])
            anchor=((right-i)*get(left)+(i-left)*get(right))/(right-left)
            paired.append([anchor,get(i)])
        series[case]=np.array(paired)
    W,R=series[case][:,:,24*seg:24*seg+24].transpose(1,0,2)
    assert np.allclose(g,1-R.sum(1)/W.sum(1))
    points=np.array(data['balls'])[12*seg:12*seg+12]

    profiles={}
    for scale in ('0.003','0.006'):
        # Stored cost11.json has segment averages only. Build the missing per-state
        # series, verify every averaged column, never use the mean as a live input.
        stats=[grid(a[a[:,3]>0,:2],j,z['low'],float(scale)) for j,a in enumerate(points)]
        features={col:np.array([s[col] for s in stats]) for col in stats[0]}
        features['slotReduction']=features['allSlots']-features['slotColumns']
        for feature in features:
            assert np.isclose(features[feature].mean(),z[scale][feature],atol=1.e-14,rtol=0)
        features['T']=np.array([r['T'] for r in job['pressure'][12*seg:12*seg+12]])
        features['F']=np.array([r['F'] for r in job['pressure'][12*seg:12*seg+12]])
        features['T-F']=features['T']-features['F']
        profiles[scale]=features
    outRows[key]=dict(physicalShot=shot,job=job['job'],rotated=case in ('edge','continuous'),
        sparseControl=key=='second-second',low=z['low'],gain=z['gain'],gainL=float(np.median(v)),
        worstRound=float(g.min()),P95ratio=m['gpu']['R'][1]/m['gpu']['W'][1],
        stress=m['stress'],minSide=float(tested),minDeletedPair=float(robust),accepted=label)
    samples.append((key,shot,profiles,W,R))

keys=list(outRows)
groups=np.array([r['physicalShot'] for r in outRows.values()])
Y=np.array([r['accepted'] for r in outRows.values()])
G=np.array([r['gain'] for r in outRows.values()])
assert len(set(groups))==3 and len(keys)==10

def validate(scale,col,includeSparse=True):
    # A group is one original physics shot across all cameras, time ranges,
    # artificial slot removals and the pi rotation. A frame is not a new shot.
    feat=np.stack([s[2][scale][col] for s in samples])
    avg=feat.mean(1)
    keep=np.array([includeSparse or k!='second-second' for k in keys])
    estimate=np.zeros(len(samples))
    chosen=np.zeros(len(samples),dtype=bool)
    simulated=np.zeros(len(samples))
    worst=np.zeros(len(samples))
    folds={}
    decisions={}
    for shot in sorted(set(groups)):
        train=keep&(groups!=shot)
        test=keep&(groups==shot)
        lo=avg[train&~Y].max()
        hi=avg[train&Y].min()
        cut=.5*(lo+hi)
        # If training classes overlap, report that inversion instead of optimizing a split.
        slope,intercept=np.polyfit(avg[train],G[train],1)
        estimate[test]=slope*avg[test]+intercept
        chosen[test]=avg[test]>cut
        folds[shot]=dict(negMax=float(lo),posMin=float(hi),cut=float(cut),overlap=bool(lo>=hi),
                         slope=float(slope),intercept=float(intercept))
        for i in np.where(test)[0]:
            key,_,_,W,R=samples[i]
            use=feat[i]>cut
            select=np.r_[use,use[::-1]]
            byRound=((W-R)*select).sum(1)/W.sum(1)
            simulated[i]=np.median(byRound)
            worst[i]=byRound.min()
            decisions[key]=dict(value=float(avg[i]),predicted=float(estimate[i]),segmentR=bool(chosen[i]),
                stateMask=''.join('R' if t else 'W' for t in use),statesR=int(use.sum()),
                spliceGain=float(simulated[i]),spliceWorstRound=float(worst[i]))
    err=abs(estimate-G)
    def worstCase(x):
        i=int(np.where(keep)[0][x[keep].argmax()])
        return dict(key=keys[i],loss=float(x[i]))
    def mae(x):
        return float(np.mean([x[(groups==s)&keep].mean() for s in sorted(set(groups))]))
    mistakes=np.where(keep&(chosen!=Y))[0]
    report=dict(segmentErrors=[keys[i] for i in mistakes],shotsWithError=len(set(groups[mistakes])),
        regressionMAE=float(err[keep].mean()),equalShotMAE=mae(err),worstRegression=worstCase(err),
        maxSegmentLossVsW=worstCase(-G*chosen),maxSpliceLossVsW=worstCase(-simulated),
        maxSpliceLossVsBetterFixed=worstCase(np.maximum(G,0)-simulated),
        maxSingleRoundLossVsW=worstCase(-worst),cutByShot=folds,segments=decisions)
    return report

table={q:{k:validate(q,k) for k in ('slotReduction','skipped','multi','allSlots','skipSlots','area','F','T','T-F')}
       for q in ('0.003','0.006')}
control={k:validate('0.003',k,False) for k in ('slotReduction','multi','skipped','T-F')}
for x in table.values():
    for r in x.values():
        for s in r['segments'].values():
            assert 0<=s['statesR']<=12
result=dict(notes=[
    'Fractions are unitless gains vs within-job W. No absolute times compared across jobs. W is the research shader, not the production view.',
    'Target is the 12-round median paired R-W gain. Accepted additionally requires both orders positive and dropping any matched order pair leaves both R/W and normalized R/L above the archived stress threshold. Not a significance test.',
    'One physical-shot leave-out fold holds all windows, rotations and its sparse manipulation together. Three source shots, ten windows. Also exclude the artificial sparse window entirely. Some jobs contain one window from each of two shots so baseline noise may be shared.',
    'One linear fit with intercept per feature on training segment means. Equal weighting per segment. EqualShotMAE averages absolute errors per held-out shot then averages the three shots. No calibration on held-out rows.',
    'Separate classification cut at midpoint of largest rejected and smallest accepted training means. Overlap flags a nonseparable training set. Segment decisions see an entire 12-state window and are diagnostic only.',
    'Splice applies the training cut to current-state values individually, including reverse playback. At a W decision use the same-tick W anchor interpolated at R. Sum paired deltas, divide by anchor sum within round, then take median. No rule search or actual switching. No estimate of selector overhead, sequence dependence or transition cost.',
    'Planar cost11 omits occlusion, material gates and SIMD. The largest observed losses are sample extrema only. Three related, non-random shots cannot bound future risk. Even for three independent random shots and a frozen zero-error rule the exact one-sided 95% upper bound would be 1-.05^(1/3).'
],illustrativeUpperIfIID=1-.05**(1/3),segments=outRows,grouped=table,withoutSparse=control)
print(json.dumps(result,allow_nan=False,indent=2))
