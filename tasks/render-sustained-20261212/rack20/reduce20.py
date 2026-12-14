"""R20 paired full-scene diagnostics. Input is a pulled Lamps directory, never an FPS estimate."""
import hashlib,json,math,statistics,sys,zlib
from pathlib import Path
import numpy as np
if not __debug__: raise RuntimeError('assertions required')
med=statistics.median
sha=lambda b: hashlib.sha256(b).hexdigest()
load=lambda p:json.loads(p.read_bytes())
def quantile(v,q):return sorted(v)[math.ceil(len(v)*q)-1]
def schedule():
    for r in range(8):
        for name in (['full','sparse'] if r%2==0 else ['sparse','full']):
            for tag in ('BN' if (r//2)%2==0 else 'NB'):
                for side,ch in enumerate(('AxxA' if r in [0,2,5,7] else 'xAAx').replace('x',tag)):
                    yield r,name,tag,side,ch

def stats(rows):
    assert len(rows)==128
    groups={}
    end=0
    for s,e in zip(rows,schedule()):
        assert tuple(s[k] for k in ('round','layout','tag','side','arm'))==e
        r,name,tag,side,arm=e
        assert s['thermal'] in [0,1] and len(s['time'])==4
        item=groups.setdefault((name,tag,r),{'A':[],tag:[],'first':arm})
        for start,stop,issued,done in s['time']:
            assert all(map(math.isfinite,[start,stop,issued,done]))
            assert end<=issued<=start<stop<=done
            end=done
            item[arm].append((stop-start)*1000)
    def series(name,tag,drop):
        pairs=[groups[name,tag,r] for r in range(8)]
        v=lambda p,k:[x for i,x in enumerate(p[k]) if i%4>=drop]
        deltas=[statistics.mean(v(p,'A'))-statistics.mean(v(p,tag)) for p in pairs]
        pct=[100*(1-sum(v(p,tag))/sum(v(p,'A'))) for p in pairs]
        byStart={k:med([g for p,g in zip(pairs,pct) if p['first']==k]) for k in ('A',tag)}
        def tail(k):
            x=[z for p in pairs for z in v(p,k)]
            return dict(n=len(x),median=med(x),p95=quantile(x,.95))
        return dict(roundMs=deltas,roundPct=pct,medianMs=med(deltas),medianPct=med(pct),
                    absDriftPct=med(list(map(abs,pct))),absDriftMs=med(list(map(abs,deltas))),
                    startPct=byStart,ref=tail('A'),trial=tail(tag))
    def decide(drop):
        v={name:{tag:series(name,tag,drop) for tag in 'BN'} for name in ('full','sparse')}
        b,n=v['full']['B'],v['full']['N']
        def diff(tag):
            return [x-y for x,y in zip(v['full'][tag]['roundMs'],v['sparse'][tag]['roundMs'])]
        extra=med(diff('B'))
        noise=max(n['absDriftMs'],v['sparse']['N']['absDriftMs'],med(list(map(abs,diff('N')))))
        checks=dict(full=b['medianPct']>max(5,2*n['absDriftPct']),bothOrders=min(b['startPct'].values())>0,
                    p95=all(v[k]['B']['trial']['p95']<=v[k]['B']['ref']['p95'] for k in v),
                    increment=extra>2*noise)
        return dict(v,extraMs=extra,noiseMs=noise,checks=checks,passed=all(checks.values()))
    return dict(primary=decide(0),withoutFirst=decide(1))

def evidence(folder):
    root=folder.parent
    inputs=load(root/'inputs20.json')
    for f,h in inputs.items():assert sha((root/f).read_bytes())==h
    args=load(root/'ResponseProbe.bin')
    assert sha((root/'w65.json').read_bytes())==args['source']
    pid=load(root/'launch.json')['result']['process']['processIdentifier']
    def get(name):
        d=load(folder/(name+'.json'))
        assert d['pid']==pid and d['thermal']<2
        return d
    assert get('done')['status']=='complete'
    setup,result=get('setup'),get('result')
    assert setup['sha']==sha(args['shaders']['N'].encode())==load(root/'w65.json')['referenceSHA256']
    assert [setup[k] for k in ('w','h','format','samples')]==[1640,2360,81,4]
    assert setup['input']==args['source'] and sorted(set(setup['keys']))==args['keys']
    assert abs(setup['fov']-args['fov'])<.0001 and setup['stickHidden']
    assert len(setup['projection'])==16 and min(setup['errors'])<1
    residuals=[]
    for flip in [False,True]:
        residuals.append(max(max(abs(setup['points'][k][0]-x),abs(setup['points'][k][1]-(2360-y if flip else y)))
                              for k,(x,y) in args['pixels'].items()))
    assert min(residuals)<1
    def pose(d):
        actual=np.array(d['camera'],dtype='<u4').view('<f4')
        target=np.array(args['camera'],dtype='<u4').view('<f4')
        assert np.max(abs(actual-target))<.000005 and d['projection']==setup['projection']
    pose(setup)
    def verify(name):
        d=get(name+'-binding')
        pose(d)
        slots=np.array(d['rows'])
        expected=np.array([args['slots'][name][args['keys'].index(k)] for k in setup['keys']])
        assert slots.shape==(16,4) and np.max(abs(slots-expected))<.000005
        active=int((slots[:,3]>0).sum())
        assert active==(16 if name=='full' else 5)
        def image(key):
            label=name+'-'+key
            raw=zlib.decompress((folder/(label+'.deflate')).read_bytes(),-15)
            assert sha(raw)==result['hashes'][label]
            return np.frombuffer(raw,'u1').reshape(-1,4)
        a=image('A')
        for code in ['restored','N','final']:assert np.array_equal(image(code),a)
        m=image('M')[:,:3].astype('i2')
        mask=(m[:,0]-m[:,1]>64)&(m[:,2]-m[:,1]>64)&(abs(m-a[:,:3]).max(1)>32)
        count=int(mask.sum())
        assert count==result['counts'][name] and count>0
        b=image('B')
        delta=abs(b.astype('i2')-image('K'))
        assert delta.max()<=1 and np.count_nonzero(delta)<=a.size//40000
        change=np.max(abs(b.astype('i2')-a),axis=1)
        assert change.max()>0 and (mask & (change>0)).any()
        return dict(active=active,marked=count,markedPct=count*100/len(a),changed=int((change>0).sum()),
                    outsideMarkerOver1=int(((change>1)&~mask).sum()),oracleChangedChannels=int((delta>0).sum()))
    coverage={k:verify(k) for k in ('full','sparse')}
    assert coverage['full']['marked']>coverage['sparse']['marked']
    report=stats(result['samples'])
    return dict(report,coverage=coverage,pid=pid,meaning='diagnostic only; review scope and tails before qualification')

def selftest():
    def mock(full=8,sparse=9.5,noise=0,tail=False,reverse=False):
        t=100.
        rows=[]
        for r,name,tag,side,ch in schedule():
            times=[]
            for i in range(4):
                ms={'A':10,'N':10+noise,'B':full if name=='full' else sparse}[ch]
                if ch=='B' and name=='full' and tail and r==0:ms=11
                if ch=='B' and name=='full' and reverse and r in [1,3,4,6]:ms=10.1
                times.append([t,t+ms/1000,t-.0001,t+.012])
                t+=.02
            rows.append(dict(round=r,layout=name,tag=tag,side=side,arm=ch,thermal=0,time=times))
        return rows
    for params,expected in [({},None),({'noise':1.2},'full'),({'full':9.6},'full'),
                            ({'sparse':8},'increment'),({'tail':True},'p95'),({'reverse':True},'bothOrders')]:
        test=stats(mock(**params))['primary']
        if expected:assert not test['passed'] and not test['checks'][expected]
        else:assert test['passed'] and abs(test['extraMs']-1.5)<1e-8
    for i in range(3):
        rows=mock()
        if i==0:rows.pop()
        if i==1:rows[0],rows[1]=rows[1],rows[0]
        if i==2:rows[1]['time'][0]=rows[0]['time'][0]
        try:stats(rows)
        except AssertionError:continue
        raise ValueError('accepted invalid sequence')
    print('synthetic only: 6 decision cases and 3 invalid schedules passed')
if __name__=='__main__':
    if sys.argv[1:]==['--selftest']:selftest()
    else:
        folder=Path(sys.argv[1])
        report=evidence(folder)
        (folder.parent/'summary20.json').write_text(json.dumps(report,indent=2,allow_nan=False))
        print(json.dumps(report['primary']['checks']))
