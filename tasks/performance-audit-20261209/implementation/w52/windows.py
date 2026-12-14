"""W52B: keep the original whole-burst rejection. Report only separately established metrics."""
from trace52 import *
import math
home=Path(sys.argv[1])
suffix='-c' if len(sys.argv)>3 else ''
old=Path(sys.argv[2])
raw=read(home/'direct/state.json')
display=read(home/'direct/display.json')
control=read(old/'direct/state.json')
fixed=read(prior/'result.json')
assert display['pid']==raw['pid'] and display['raw']==sha(home/'direct/state.json')
assert read(home/'direct/args.json')==read(old/'direct/args.json')
assert sha(old/'direct/state.json')==fixed['direct']['raw']
assert raw['status']=='done' and raw['direct'] and not raw['native'] and len(raw['samples'])==3
assert all(raw[k]==control[k] for k in ('msaa','bounds','scale','rate','closeup'))
source=(prior/'compare.py').read_text()
exec(source[source.index('def ms('):source.index('people=')])
data={'pid':raw['pid'],'hash':display['raw'],'samples':[],'unconfirmedBeforeRelease':[],'comparison':{}}
full=collections.defaultdict(list)
for a,s in zip(control['samples'],raw['samples']):
    x=s['inputs']
    n=s['n']
    assert len(x)==30 and len({tuple(i['pose'])for i in x})==30 and all(i['free'] and i['drag'] and i['first']for i in x)
    compare={k:sum(i[k]==j[k]for i,j in zip(a['inputs'],x))for k in ('aim','pose','first','free','drag')}
    t0=x[2]['planned'];t1=t0+.450
    fs=[f for f in display['frames']if f['n']==n and f['will']<s['release']]
    def index(f):
        return next((i['index'] for i in x if i['pose']==f['m'] and f['m'][12:15]==f['p'][12:15] and i['arrival']<=f['will']),None)
    def valid(f):return f.get('confirmed')and f['swapTime']>=f['gpuEnd']and f['will']<f['swapTime']
    assert all(f['m']==f['didM'] and f['p']==f['didP']for f in fs)
    for f in fs:
        if not valid(f):
            data['unconfirmedBeforeRelease'].append(dict(n=n,idx=f['idx'],input=index(f),afterWindow=ms(f['will'],t1),will=ms(f['will'],x[0]['sent']),receipt=ms(f['receipt'],x[0]['sent']),surface=f['surface'],cmd=f['cmd']))
    # Every possible contributor to the 450 ms window must be confirmed, even one drawn before it.
    prefix=[f for f in fs if f['will']<t1]
    assert all(valid(f)for f in prefix)
    assert all(j['swapTime']>i['swapTime']for i,j in zip(prefix,prefix[1:]))
    indices=[index(f) for f in prefix]
    first,second=(prefix[indices.index(i)] for i in (1,2))
    assert all(i==1 for i in indices[:indices.index(2)])
    active=[f for f in prefix if t0<=f['swapTime']<t1]
    intervals=gaps([f['swapTime']for f in active])
    # Strict contiguous coverage from the first frame through the first display of the last input.
    stop=next(i for i,f in enumerate(fs)if valid(f)and index(f)==30 and f['swapTime']<s['release'])
    prefix30=fs[:stop+1]
    assert all(valid(f)for f in prefix30)
    assert all(j['swapTime']>i['swapTime']for i,j in zip(prefix30,prefix30[1:]))
    assert all(index(f)in (None,30)for f in fs[stop+1:])
    seen={}
    for f in prefix30:
        k=index(f)
        if k and k>=3:seen.setdefault(k,f)
    assert all(i<j for i,j in zip(list(seen),list(seen)[1:]))
    timings={str(k):ms(f['swapTime'],x[k-1]['sent'])for k,f in seen.items()}
    row=dict(n=n,before=a['before']==s['before'],after=a['after']==s['after'],matches=compare,solved=s['solved'],rest=s['rest'],env=s['env'],
             routed=[l-k for k,l in zip(s['routedBefore'],s['routedAfter'])],
             shown=[ms(first['swapTime'],x[0]['sent']),ms(second['swapTime'],x[1]['sent'])],
             secondAt=second['idx'],through30=prefix30[-1]['idx'],lastShown=ms(prefix30[-1]['swapTime'],x[0]['sent']),active=len(active),long=sum(i>25 for i in intervals),
             visibleIndices=[index(f)for f in active],unknown=sum(index(f)==None for f in active),firstShown=timings)
    data['samples'].append(row)
    full['frameGaps']+=intervals
    full['queue']+=[ms(i['arrival'],i['sent'])for i in x[2:]]
    full['handler']+=[ms(i['end'],i['arrival'])for i in x[2:]]
    full['directions']+=list(timings.values())
    full['first'].append(row['shown'][0]);full['second'].append(row['shown'][1])
refs=[('native',fixed['native']),('direct',fixed['direct']),('trialA',read(base/'result.json')['direct'])]
if suffix:refs.append(('trialB',read(base/'windows.json')))
for k,v in refs:
    delta=[round(b['firstShown'][i]-a['firstShown'][i],4)for a,b in zip(v['samples'],data['samples'])for i in set(a['firstShown'])&set(b['firstShown'])]
    data['comparison'][k]={'earlier':sum(q<0 for q in delta),'paired':stats(delta)}
data['stats']={k:stats(v)for k,v in full.items()}
data['wholeBurstConfirmed']=not data['unconfirmedBeforeRelease']
(base/('windows'+suffix+'.json')).write_text(json.dumps(data,indent=1))
for x in data['samples']:print({k:v for k,v in x.items()if k not in ['env','visibleIndices','firstShown']},len(x['firstShown']))
print({k:v for k,v in data.items()if k!='samples'})
