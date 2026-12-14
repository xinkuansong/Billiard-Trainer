from frames20 import *
def blocks(shot,minn=12,stable=True):
    groups=[]
    def key(f):
        if f['readphase']!=(shot,f['part']) or (stable and not f['slot']):return None
        return (f['part'],f['pose'],f['slot'] if stable else None)
    for k,it in itertools.groupby(windows[shot-1],key):
        a=list(it)
        if not k:continue
        for _,seq in itertools.groupby(enumerate(a),lambda x:x[1]['i']-x[0]):
            g=[f for _,f in seq]
            if len(g)>=minn:groups.append(g)
    return groups
def summary(g):
    a=g[0];p=eye(a['pose'])
    return dict(shot=a['shot'],part=a['part'],start=round(a['r']-t0,3),end=round(g[-1]['r']-t0,3),balls=len(a['slot']or ()),eye=list(p[12:15]),axis=list(p[8:11]),**stats(g))
def diff(x,y):
    a=eye(x[0]['pose']);b=eye(y[0]['pose'])
    def unit(p):return [q/math.hypot(*p)for q in p]
    u,v=map(unit,(a[8:11],b[8:11]))
    return math.dist(a[12:15],b[12:15]),math.degrees(2*math.asin(min(1,math.dist(u,v)/2)))
def pairings(groups,dist=.5,angle=10):
    return [(a,b)for a in groups for b in groups if a[0]['shot']<=8<b[0]['shot'] and a[0]['part']==b[0]['part'] and diff(a,b)[0]<=dist and diff(a,b)[1]<=angle]
def flatten(gs):return [f for g in gs for f in g]
def full(n=12,stable=True):return [g for i in range(1,14)for g in blocks(i,n,stable)]
def comparison(gs,part=None):
    return [stats(flatten([g for g in gs if (g[0]['shot']<=8)==a and (not part or g[0]['part']==part)])) for a in (True,False)]
def verify():
    job=Path('output/local-test-runs/145853ca6f7d4ec4a2422a556bf71e45')
    rec=json.loads((job/'run.json').read_bytes())['evidence_sha256']
    def checked(f):
        p=job/'evidence'/f
        assert sha(p)==rec[f]
        return p.read_bytes()
    before=json.loads(checked('before.json'));delta=json.loads(checked('delta.json'))
    base=json.loads(checked('manifest.json'))['w62']
    patch=prior.parent.parent/'w62/joint.patch'
    assert sha(patch)==base['combined']
    files=[f'CuePhys/Core/Scene/{name}.swift' for name in ('MobileTableRendering','MobileReferenceLighting','DailyClothSupportExperiment','StaticClothIrradiance','AngleTrainingScene')]+['CuePhys/Features/PositionPlay/Views/FreePlayView.swift']
    for f in files:
        assert sha(Path(f))==before[f]['sha256']
        if f in delta:assert base['source'][f]==sha(Path(f))
    assert not set(files[:4])&delta.keys()
    for f in ('manual.py','build.py','rack.py','app.json'):checked(f)
    args=json.loads((root.parent/'args.json').read_bytes())
    assert args==[a for a in json.loads(checked('args.json')) if not a.startswith('-dailyClearance.fixture')]+['-manual63']
    surface=Path('output/local-test-runs/2d8c258a1b5f4254a69884a1d8257059/evidence/W30-W.surface')
    assert sha(surface)==json.loads((prior.parent.parent/'w62/third.json').read_bytes())['recipe']['sha']
    text=surface.read_text()
    assert all(k in text for k in ['float4 contactBalls[16]','int samplesX=shadowPossible?8:2','int samplesZ=shadowPossible?4:2','if(diagnosticGlobalQuality)','visibility *=','S+=weighted*visibility'])
    assert 'recipe62' not in st
    return dict(job=job.name,hashes={x:rec[x] for x in ('manual.py','rack.py','build.py','manifest.json','before.json','delta.json','app.json')},
      inputs={f:sha(Path(f))for f in files},patch=sha(patch),previousSurface=sha(surface),args=args,game=sha(prior),sourceFiles=prev['sha256'])
def summarize_pairs(gs,d=.5,a=10,back=None,wait=None):
    pairs=pairings(gs,d,a)
    rows=[]
    for x,y in pairs:
        u,v=summary(x),summary(y)
        if back!=None and abs(u['back']-v['back'])>back:continue
        if wait!=None and abs(u['wait']-v['wait'])>wait:continue
        rows.append(dict(early=u,late=v,meters=round(diff(x,y)[0],5),degrees=round(diff(x,y)[1],5),
                         delta={k:round(u[k]-v[k],4) for k in ('span','share','endGap','wait','q','back','cpu')}))
    return rows
def report():
    out={'evidence':verify(),'changes':[[round(a-t0,4),round(b-t0,4),m,n]for a,b,m,n in changes],
         'peakConcurrent':peak,'chainFrames':len(frames),'inputs':len(marks),'dimensions':st['size'],'conditions':prev['conditions']}
    assert {tuple(x['pose'])for g in windows[:8]for x in g}.isdisjoint({tuple(x['pose'])for g in windows[8:]for x in g})
    assert max(map(pending,issued))==314
    assert [len(ids(sample(x)))for x,y,z in shots]==[16,15,14,13,12,12,11,10,9,8,7,6,5]
    out['full']=comparison(windows)
    for k,v in zip(('early','late'),out['full']):
        z=prev[k]['shot']
        assert (v['n'],v['pairs'],v['slow'],v['overlap'],v['span'],v['wait'])==(z['n'],z['intervals'],z['over25'],z['gpuOverlapPairs'],z['gpuSpanMs'],z['drawableWaitMs'])
    # Verify the independently split interval sum on each strictly contiguous sequence.
    gs=full()
    def merged(g):
        high=0;u=0
        for f in sorted(g,key=lambda x:x['s']):
            u+=max(0,f['e']-max(f['s'],high));high=max(high,f['e'])
        return 1000*u
    assert math.isclose(union*1000,merged([dict(s=c['gpuStart'],e=c['gpuEnd'])for c in cmd]),abs_tol=1e-6)
    out['unionPerFrame']=[round(merged(flatten(z))/len(flatten(z)),4)for z in (windows[:8],windows[8:])]
    out['perShot']=[stats(w)|dict(shot=i+1,keys=len(ids(sample(shots[i][0]))))for i,w in enumerate(windows)]
    out['stable']=[summary(g)for g in gs]
    out['cuts']={str(n):{p:comparison(full(n),p)for p in ['stroke','roll']}for n in (8,12,24,36)}
    out['noKeyRestriction']={p:comparison(full(12,False),p)for p in ['stroke','roll']}
    out['matches']=summarize_pairs(gs)
    out['similarLoad']=summarize_pairs(gs,back=20,wait=1)
    out['tight']=summarize_pairs(gs,.25,5)
    out['tightQueue']=summarize_pairs(gs,back=10,wait=1)
    out['overlapMatched']=[r for r in out['similarLoad'] if abs(r['early']['overlap']/r['early']['pairs']-r['late']['overlap']/r['late']['pairs'])<=.1]
    out['maxPending']=max(map(pending,issued))
    out['sampleMaxGap']=max(b-a for a,b in zip(times,times[1:]))
    out['activeKeys']=[list(ids(sample(t)))for t,b,c in shots]
    out['crossPoseMatches']=len({x['pose'] for g in windows[:8]for x in g}&{x['pose']for g in windows[8:]for x in g})
    out['changesWithSameShot']=sum(x[0]['pose']==y[0]['pose']and x[0]['shot']==y[0]['shot']and x[0]['part']==y[0]['part']=='roll' and len(x[0]['slot'])>len(y[0]['slot'])for x in gs for y in gs)
    out['oldCostSHA']=sha(here.parent/'cost/README.md')
    out['samplesVerified']=len(ss)
    out['sameSlot5']=len(set(x['slot']for x in windows[4] if x['slot']))
    out['sameKeys8to9']=any(x['slot'] and x['slot']==y['slot'] for x in windows[7] for y in windows[8])
    print('controls',len(out['tightQueue']),len(out['overlapMatched']),out['sameSlot5'],out['sameKeys8to9'],out['sampleMaxGap'])
    out['fixedWithinShot']=[]
    for x in gs:
        for y in gs:
            if x[0]['shot']==y[0]['shot'] and x[0]['pose']==y[0]['pose'] and x[0]['part']==y[0]['part']=='roll' and len(x[0]['slot'])>len(y[0]['slot']):
                out['fixedWithinShot'].append([summary(x),summary(y)])
    for key in ['full','unionPerFrame','peakConcurrent']:print(key,out[key])
    for key in ['matches','similarLoad','tight']:
        rows=out[key];print(key,len(rows),sorted(set((r['early']['shot'],r['late']['shot'])for r in rows)))
        print('share delta', [r['delta']['share']for r in rows])
    print('same shot drop',[(a['shot'],a['n'],b['n'],a['share'],b['share'])for a,b in out['fixedWithinShot']])
    for n,z in out['cuts'].items():print(n,[r['share']for r in z['roll']])
    return out
if __name__=='__main__':
    (here/'result.json').write_text(json.dumps(report(),indent=1,allow_nan=False)+'\n')
