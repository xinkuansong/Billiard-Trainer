"""Compare separately recorded gestures. Account for every input and missing receipt."""
from pathlib import Path
import hashlib,json,sys,statistics as st,collections
from steady import read,stat,sha,ms
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w51'))
from events import match
t=Path('output/performance-daily-wave61-20261214')
old=read(t/'rows.json')
trials={'59-native':(Path('output/performance-daily-wave59-20261214/baseline'),old['59-baseline']),
        '54-core':(Path('output/performance-daily-wave54-20261213/core/gesture'),old['54-core'])}
for k in sys.argv[1:]:
    assert k in ['surface','page']
    trials[k]=t/k,read(h/(k+'.json'))
report={}
keys={}
for k,(d,q) in trials.items():
    assert all(sha(Path(name))==digest for name,digest in q['sources'].items())
    r=read(d/('direct.json'if k=='54-core'else 'state.json'))
    p=d if k=='54-core'else d/'timing'
    display=read(p/'display.json')['frames']
    ref=display[0]['will']
    pan,x,rec,fs,start,seen,on,gaps=match(r)
    assert r['rate']==60 and r['scale']==2 and r['bounds']==[1180,820] and r['msaa'] and not r['closeup']
    assert all(i['first'] and i['free'] and i['drag'] for i in x)
    assert q['summary']['pid']==r['pid']
    last=[a for a in fs if a['n']==len(x)]
    end=next(iter(last),None)
    body=None
    if 'body61'in r:body=r['body61']
    if k=='54-core':body=[v[0]for v in r['observations54'] if v[1]==3]
    eligible=[e for e in q['frames']if 'fromPan'in e]
    assert len(eligible)==len({e['input']for e in eligible})
    shown={}
    for row in eligible:
        i=row['input']
        event=x[i-1]
        pose=(tuple(event['aim']),tuple(event['pose']))
        assert fs and i in seen and seen[i]['frame']==row['k'] and abs(ms(seen[i]['at']-ref)-row['swap'])<.02
        shown.setdefault(pose,[]).append(row)
    keys[k]={key:v[0] for key,v in shown.items()if len(v)==1}
    release=ms(r['release']-ref)
    sel=[e for e in display if e['will']>=ref+.30 and (e.get('receipt') or 0)<=r['release'] and e['will']<=r['release']]
    summary=q['summary']
    result=dict(pid=r['pid'],start=r['environment'],end=r['end'],dragMS=ms(r['release']-start),
        panPoints=[pan[0]['xy'],pan[-1]['xy']],startAim=r['before']['aim'],lastAim=x[-1]['aim'],
        inputs=len(x),seenBeforeRelease=len(seen),strictFirst=len(eligible),
        bodyCount=sum(ref+.30<=u<=r['release'] for u in body)if body!=None else None,
        rest=r['rest'],solved=r['current'],released=not r['after']['drag'],sameLast=r['after']['aim']==x[-1]['aim'],
        steadyMissingReceipt=[e['idx'] for e in sel if not e.get('receipt')],
        beforeReleaseMissingLink=summary['unresolved'],afterReleaseUnassessed=[e['idx']for e in display if e['will']>r['release']],
        lastReceiptFrame=end['frame']if end else None,lastReceiptVsRelease=ms(end['at']-r['release'])if end else None,
        newDirectionsPerSecond=round(len(eligible)*1000/(release-300),2),windowMS=round(release-300,3),
        inputsWithinAndDisplayed=sum(q['inputs'][str(e['input'])]['entry']>=300 for e in eligible),
        stableKeys=len(keys[k]),values={n:summary[n] for n in ('age','get','postRead','toSubmit','gpu','after','cost','prior','fromPan','gap','longInputs','longInside','late','long')},
        receiptAndTrace=sha(p/'pipeline.json'),raw=next(iter(q['sources'].values())))
    report[k]=result
    print(k,r['pid'],'drag',result['dragMS'],'accepted',len(x),'seen',len(seen),'new',len(eligible),'body',result['bodyCount'],'missing',result['steadyMissingReceipt'],summary['unresolved'],'last',result['lastReceiptVsRelease'],'released/current/last/rest',*[result[n]for n in ('released','solved','sameLast','rest')])
paired={}
for a in keys:
    for b in keys:
        if b<=a:continue
        ids=sorted(keys[a].keys()&keys[b].keys())
        data=[(keys[a][i],keys[b][i])for i in ids]
        paired[a+' vs '+b]=dict(n=len(data),events=[[x['input'],y['input']]for x,y in data],
                                   deltaBminusA={n:stat(y[n]-x[n] for x,y in data)for n in ('fromPan','fromEnd','age')})
        print('common aim and pose',a,b,len(data))
if set(trials)=={'59-native','54-core','surface','page'}:
    (h/'compare.json').write_text(json.dumps(dict(results=report,intersections=paired),indent=1)+'\n')
