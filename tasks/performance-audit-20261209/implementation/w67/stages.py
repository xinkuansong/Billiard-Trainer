"""W67-02. Positive app receipts define the W66 comparable windows. Keep all system-only swaps distinct."""
import collections,statistics as st,bisect,hashlib,sys,json,math
from pathlib import Path
h=Path(__file__).resolve().parent
p=Path(sys.argv[1])
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import xml,fmt,val,read,sha
receipt,d,b=[read(h/(k+'.json'))for k in ('receipt','timeline','threads')]
raw=read(p/'block.json')
app=read(p/'state.json')
assert all(sha(p/k)==v for k,v in (receipt['sha256']|d['source']|{k+'.xml':v for k,v in b['source'].items()}).items())
assert b['origin']==d['origin'] and receipt['pid']==d['pid']
rows=d['rows']
assert len(rows)==receipt['audit']['events']['will'] and all(r['i']==i and r['candidates']==1 and r.get('complete')for i,r in enumerate(rows))
assert all(r['will']<=r['did']<=r['get']<=r['ready']<=r['commit'] for r in rows)
assert len(set(r['swap'] for r in rows if 'swap'in r))==sum('swap'in r for r in rows)
assert not any(r.get('agrees') is False for r in rows)
c,t=d['contact'],d['stop']
vs=sorted(set((val(r,'timestamp')-d['origin'])/1e6 for r in xml(p/'display-vsyncs-interval.xml')))
def dist(xs):
    xs=sorted(xs)
    if not xs:return dict(n=0)
    return dict(n=len(xs),mean=st.mean(xs),p50=st.median(xs),p95=xs[math.ceil(.95*len(xs))-1],min=xs[0],max=xs[-1])
def state(w,l,u):
    time=collections.Counter()
    sync=[]
    for x in b['states'][w]:
        if x['a']>=u:break
        dt=min(u,x['b'])-max(l,x['a'])
        if dt<=0:continue
        time[x['state']]+=dt
        if x['state']!='Blocked':continue
        stack=b['stacks'][x['stack']]
        if not stack:time['noStack']+=dt
        if '-[SCNMTLRenderContext beginFrame:]' in stack and 'semaphore_wait_trap' in stack:
            time['begin']+=dt
            sync.append(x)
        if '-[CAMetalLayer nextDrawable]'in stack:time['drawable']+=dt
    time['unaccounted']=u-l-sum(time[k]for k in ('Running','Blocked','Idle','Runnable','Preempted','Interrupted'))
    return time,sync
pairs=[]
for x,y in zip(rows,rows[1:]):
    i=x['i']
    # This is the worker *entering* the next frame. Count changes of worker separately.
    time,sync=state(y['thread'],x['ready'],y['will'])
    r=dict(i=i,sameWorker=x['thread']==y['thread'],start=x['ready'],end=y['will'],duration=y['will']-x['ready'],states=time,
           waits=len(sync),blockedTicks=[a['a'] for a in sync])
    if len(sync)==1 and i>=2:
        z=sync[0]
        prev=rows[i-2]
        r.update(release=z['b'],switches=z['blocked'] and z['resumed'],completedIndex=prev['i'],
                 wakeAfterComplete=z['b']-prev['complete'],wakeAfterEnd=z['b']-prev['gpuEnd'],
                 willAfterWake=y['will']-z['b'],completionInWait=z['a']<=prev['complete']<=z['b'],
                 inFlight=sum(v['commit']<z['a']<v['complete']for v in rows))
    if y['display'] and x['display'] and x.get('agrees') and y.get('agrees'):
        first=vs[bisect.bisect_right(vs,x['swap'])]
        r.update(nextSync=first,desiredLead=first-y['target'],appVsDesired=y['gpuEnd']-y['target'],
            compositeVsDesired=y['compositionEnd']-y['target'],compositeVsNext=y['compositionEnd']-first)
    if y['display'] and x['display'] and y['display']-x['display']>20:
        if x.get('agrees') and y.get('agrees'):
            first=vs[bisect.bisect_right(vs,x['swap'])]
            assert first<y['swap']
            r.update(missed=first,appEndDelta=y['gpuEnd']-first,composerEndDelta=y['compositionEnd']-first,
                reason='appGPU' if y['gpuEnd']>first else ('composer' if y['compositionEnd']>first else 'beforeSync'))
        else:r['reason']='noSwap'
    pairs.append(r)
frags=collections.defaultdict(list)
for r in xml(p/'metal-gpu-intervals.xml'):
    if fmt(r,'channel-name')=='Fragment':
        start=val(r,'start')
        frags[val(r,'cmdbuffer-id')].append((start,start+val(r,'duration')))
def phase(l,u):
    f=[x for x in rows if x['display'] and l<=x['display']<u]
    assert f==rows[f[0]['i']:f[-1]['i']+1]
    pp=pairs[f[0]['i']:f[-1]['i']]
    synced=[r for r in pp if 'release'in r]
    exch=[x for x in f if x.get('agrees')]
    insideGaps=[round(x['fragEnd']-x['fragStart']-x['fragment'],6) for x in f]
    assert min(insideGaps)>=0
    spans=sorted(v for x in f for v in frags[x['cmd']])
    total=0
    finish=spans[0][0]
    for a,z in spans:
        total+=max(0,z-max(a,finish))
        finish=max(z,finish)
    elapsed=finish-spans[0][0]
    def target(m):
        g=[x for x in pp if 'nextSync'in x and ('reason'in x)==m]
        return dict(n=len(g),lateGPU=sum(r['appVsDesired']>0 for r in g),lateComposite=sum(r['compositeVsDesired']>0 for r in g),
                    stats={k:dist(r[k]for r in g) for k in ('desiredLead','appVsDesired','compositeVsDesired','compositeVsNext')})
    delay=lambda k,j:dist(x[j]-x[k] for x in f if x.get(k) is not None and x.get(j) is not None)
    gaps=[y['fragStart']-x['fragEnd']for x,y in zip(f,f[1:])]
    return dict(range=[f[0]['i'],f[-1]['i']],n=len(f),duration=u-l,
        spacing={k:dist(y[k]-x[k]for x,y in zip(f,f[1:]))for k in ['will','commit','gpuEnd','complete','display']},
        stages={k:delay(*v.split()) for k,v in dict(willReady='will ready',get='get ready',readyCommit='ready commit',
          commitStart='commit gpuStart',commitFragment='commit fragStart',span='gpuStart gpuEnd',driver='gpuEnd complete',
          displayDelay='gpuEnd display',waitSample='gpuEnd sampled',composite='sampled compositionEnd',
          toSwap='compositionEnd swap',frameAge='will display').items()},
        fragment=dist(x['fragment'] for x in f),vertex=dist(x['vertex'] for x in f),union=dist(x['gpuUnion'] for x in f),
        fragOverBudget=sum(x['fragment']>1000/60 for x in f),
        fragGaps=dist(gaps),fragmentContiguous=sum(x==0 for x in gaps),intraFragmentGaps=dist(insideGaps),coverage=total/elapsed,uncoveredMs=(elapsed-total)/1e6,
        verifiedSwaps=len(exch),slowTarget=target(True),normalTarget=target(False),slow=collections.Counter(r['reason'] for r in pp if 'reason'in r),
        timingBefore=dist(-r['appEndDelta']for r in pp if r.get('reason')=='beforeSync'),
        cpu=dict(readyNext=dist(r['duration']for r in pp),changed=sum(not r['sameWorker']for r in pp),
            aggregates={k:dist(r['states'][k]for r in pp)for k in ('Running','Blocked','Idle','Runnable','Preempted','Interrupted','noStack','begin','unaccounted')},
            beginTotalPct=100*sum(r['states']['begin']for r in pp)/sum(r['duration']for r in pp),
            waits=collections.Counter(r['waits'] for r in pp),count=len(synced),switchMatch=sum(r['switches']for r in synced),
            inside=sum(r['completionInWait']for r in synced),inFlight=collections.Counter(r['inFlight'] for r in synced),
            ms={k:dist(r[k]for r in synced)for k in ('wakeAfterComplete','wakeAfterEnd','willAfterWake')}))
marks=sorted((e for e in raw['events']if e['event']=='will'),key=lambda q:q['start'])
initial=[]
for x,m in zip(rows[:4],marks):
    before=app['initial'][17]
    initial.append(dict(i=x['i'],drawableWait=state(x['thread'],x['get'],x['ready'])[0],
        translated=m['poses'][17][12:15]!=before[12:15],hidden=m['hidden'],camera=m['p']==app['samples'][0]['pose']))
out=dict(pid=d['pid'],initial=initial,positiveWithoutSwap=[x['i'] for x in rows if x['display']and not x.get('agrees')],
    swapsWithoutPositive=[x['i'] for x in rows if not x['display'] and x.get('swap')],matched=dist(abs(x['swap']-x['display'])for x in rows if x.get('agrees')),
    contact=c,stop=t,source={k:sha(h/(k+'.json')) for k in ('receipt','timeline','threads')})
for name,l,u in [('stroke',0,c),('roll',c,t),('steadyStroke',200,c),('steadyRoll',c+200,t)]:
    out[name]=phase(l,u)
(h/'intervals.json').write_text(json.dumps(pairs,ensure_ascii=False,separators=(',',':'))+'\n')
(h/'summary.json').write_text(json.dumps(out,indent=1,ensure_ascii=False)+'\n')
print(initial,out['matched'])
for k in ['steadyStroke','steadyRoll']:
    q=out[k];print(k,q['slow'],q['cpu']['waits'],q['cpu']['ms'],q['fragment'],q['fragGaps'])
