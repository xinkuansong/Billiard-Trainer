"""Compare native and direct in the same-input window. Never substitute the issue index for rendered content."""
import sys,math,hashlib,json,statistics,collections
from pathlib import Path
home=Path(sys.argv[1])
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def ms(x,y=0):return round((x-y)*1000,4)
def stats(v):
    v=sorted(v)
    if not v:return dict(n=0)
    return dict(n=len(v),p50=round(statistics.median(v),3),p95=round(v[math.ceil(.95*len(v))-1],3),max=round(max(v),3))
def gaps(times):return [ms(b,a)for a,b in zip(times,times[1:])]
people=['native','direct']
data=[read(home/role/'state.json') for role in people]
assert data[0]['native'] and data[1]['direct'] and data[0]['pid']!=data[1]['pid']
assert read(home/'native/args.json')+['-daily.directRenderingTrial']==read(home/'direct/args.json')
report={'build':read(home/'summary.json'),'sameSettings':{k:data[0][k]==data[1][k] for k in ('bounds','msaa','rate','closeup','end')}}
checks=[]
for a,b in zip(*[d['samples'] for d in data]):
    compare={k:sum(x[k]==y[k] for x,y in zip(a['inputs'],b['inputs'])) for k in ('aim','pose','first','free','drag')}
    checks.append(dict(n=a['n'],startEqual=a['before']==b['before'],envEqual=a['env']==b['env'],inputEqual=compare,
                       endEqual=a['after']==b['after'],solved=a['solved'] and b['solved'],sleep=a['rest'] and b['rest']))
report['pairs']=checks
for role,r in zip(people,data):
    d=home/role
    pair=read(d/'display.json')
    assert pair['raw']==sha(d/'state.json') and pair['pid']==r['pid']
    frames=pair['frames']
    records={'raw':pair['raw'],'linked':sha(d/'display.json'),'pid':r['pid'],'settings':{k:r[k]for k in ('bounds','msaa','rate','scale','closeup','end')},'samples':[]}
    records['joins']=dict(receipts=sum(bool(z.get('receipt'))for z in frames),confirmed=sum(z.get('confirmed',False) for z in frames),
           directLabel=sum(z.get('matchesApp',False) for z in frames),chainOnlyMismatch=sum(1 for z in frames if z.get('system') and z.get('receipt') and abs(z['system']-z['receipt'])>=.00001),
           unstable=sum(z.get('didM')!=z['m'] or z.get('didP')!=z['p']for z in frames if 'didM'in z))
    full=collections.defaultdict(list)
    for s in r['samples']:
        x=s['inputs']
        assert len(x)==30 and all(i['free'] and i['drag'] and i['first'] for i in x)
        assert len(set(tuple(i['pose']) for i in x))==len(x)
        a,b=x[:2]
        # A common 450 ms interval, starting at the scheduled start of the sustained series.
        t0=x[2]['planned'];t1=t0+.450
        fs=[f for f in frames if f['n']==s['n'] and f['will']<s['release']]
        assert all(f.get('confirmed') and f['swapTime']>=f['gpuEnd'] and f['will']<f['swapTime'] for f in fs)
        assert all(j['swapTime']>i['swapTime'] for i,j in zip(fs,fs[1:]))
        assert all(f['m']==f['didM'] and f['p']==f['didP'] for f in fs)
        def index(f):
            return next((i['index'] for i in x if i['pose']==f['m'] and f['m'][12:15]==f['p'][12:15] and i['arrival']<=f['will']),None)
        indices=[index(f) for f in fs]
        first,second=(fs[indices.index(i)] for i in [1,2])
        assert all(i==1 for i in indices[:indices.index(2)])
        row=dict(n=s['n'],env=s['env'],fromSent=[ms(f['swapTime'],i['sent'])for f,i in [(first,a),(second,b)]],
            fromMain=[ms(f['swapTime'],i['arrival'])for f,i in [(first,a),(second,b)]],
            issueGap=ms(b['sent'],a['sent']),gap=ms(second['swapTime'],first['swapTime']),
            secondAt=second['idx'],secondAcquire=ms(second['ready'],second['get']),
            secondToRead=ms(second['will'],b['sent']),secondToCommit=ms(second['commit'],b['sent']),
            secondCommitToSwap=ms(second['swapTime'],second['commit']),secondGPU=ms(second['gpuEnd'],second['gpuStart']),
            secondAfterGPU=ms(second['swapTime'],second['gpuEnd']))
        active=[f for f in fs if t0<=f['swapTime']<t1]
        matched=[f for f in active if index(f)]
        seen={}
        for f in fs:
            k=index(f)
            if k and k>=3 and f['swapTime']<s['release']:seen.setdefault(k,f)
        assert all(i<j for i,j in zip(list(seen),list(seen)[1:]))
        values=dict(queue=[ms(i['arrival'],i['sent']) for i in x[2:]],handler=[ms(i['end'],i['arrival']) for i in x[2:]],
          schedule=[ms(i['sent'],i['planned']) for i in x[2:]],drawableWait=[ms(f['ready'],f['get'])for f in active],
          commitToSwap=[ms(f['swapTime'],f['commit'])for f in active],gpuSpan=[ms(f['gpuEnd'],f['gpuStart'])for f in active],
          fragment=[f['fragmentMS'] for f in active],afterGPU=[ms(f['swapTime'],f['gpuEnd'])for f in active],
          frameGaps=gaps([f['swapTime']for f in active]),newGaps=gaps([f['swapTime']for f in seen.values()]),
          changedDelay=[ms(f['swapTime'],x[k-1]['sent'])for k,f in seen.items()],
          age=[ms(f['swapTime'],x[index(f)-1]['sent'])for f in matched if index(f)>=3])
        row.update(activeCount=len(active),knownIndices=[index(f) for f in active],
            activeUnmapped=len(active)-len(matched),changedCount=len(seen),
            firstShown={k:ms(f['swapTime'],x[k-1]['sent']) for k,f in seen.items()},
            unknownBeforeRelease=sum(not index(f) and f['swapTime']<s['release'] for f in fs),
            longGaps=sum(v>25 for v in values['frameGaps']),stats={k:stats(v)for k,v in values.items()})
        for k,v in values.items():full[k]+=v
        records['samples'].append(row)
    records['stats']={k:stats(v) for k,v in full.items()}
    report[role]=records
for n,p in enumerate(checks):
    a,b=(report[k]['samples'][n]for k in people)
    common=set(a['firstShown'])&set(b['firstShown'])
    p['sameIndices']=sorted(common)
    p['nativeMS']=stats([a['firstShown'][k]for k in common])
    p['directMS']=stats([b['firstShown'][k]for k in common])
    p['pairedDelta']=stats([b['firstShown'][k]-a['firstShown'][k]for k in common])
    p['directEarlier']=sum(b['firstShown'][k]<a['firstShown'][k]for k in common)
print(json.dumps(report,indent=1))
