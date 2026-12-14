"""Full-resolution BGRA and frame-aligned, serial GPU review. Never estimate display FPS."""
from pathlib import Path
import hashlib,json,sys,zlib
import numpy as np
if not __debug__:raise ValueError('assertions required')
sha=lambda b:hashlib.sha256(b).hexdigest()
load=lambda f:json.loads(f.read_bytes())
def order():
    for r in range(8):
        for pair in ('BN' if r in (0,1,4,5) else 'NB'):
            labels=('AxxA' if r in [0,2,5,7] else 'xAAx').replace('x',pair)
            for side,arm in enumerate(labels):yield r,pair,side,arm

def timing(rows,ids):
    assert len(rows)==64 and len(set(ids))==8
    gpu=np.zeros((2,8,4,8))
    wall=np.zeros_like(gpu)
    end=0.
    for row,(r,pair,side,arm) in zip(rows,order()):
        assert (row['round'],row['pair'],row['side'],row['arm'])==(r,pair,side,arm)
        assert row['ids']==ids and row['thermal'] in (0,1) and len(row['time'])==8
        for t,(start,stop,issued,done,before) in enumerate(row['time']):
            assert end<=before<=issued<=start<stop<=done and np.isfinite(done)
            end=done
            key=('BN'.index(pair),r,side,t)
            gpu[key]=1000*(stop-start)
            wall[key]=1000*(done-before)
    def describe(x):
        first=np.array([0,2,5,7])
        last=np.array([1,3,4,6])
        y=x.copy()
        y[last]=x[last][:,[1,0,3,2]]
        a=y[:,[0,3],:];b=y[:,[1,2],:]
        pct=100*(1-b.sum((1,2))/a.sum((1,2)))
        tail=lambda z:float(np.quantile(z,.95,method='inverted_cdf'))
        return dict(roundPct=pct.tolist(),pairedPct=float(np.median(pct)),absPct=float(np.median(abs(pct))),
            orderPct=[float(np.median(pct[i])) for i in (first,last)],median=[float(np.median(z)) for z in (a,b)],
            p95=[tail(z) for z in (a,b)],byFrameMedianMs=np.median(a-b,axis=(0,1)).tolist(),
            byFrameP95=[[tail(z[:,:,j]) for j in range(8)] for z in [a,b]],allMs=y.tolist())
    result={tag:describe(v) for tag,v in zip(('B','N'),gpu)}
    b=result['B']
    result['checks']=dict(speed=b['pairedPct']>max(5,2*result['N']['absPct']),
                          order=min(b['orderPct'])>0,p95=b['p95'][1]<=b['p95'][0])
    result['wallMedianMs']=describe(wall[0])['median']
    return result

def compare(a,b,m,previous):
    assert a.shape==b.shape==m.shape
    diff=b.astype('i2')-a
    delta=abs(diff).max(2)
    blue,g,r,_=m.astype('i2').transpose(2,0,1)
    change=np.max(abs(m[:,:,:3].astype('i2')-a[:,:,:3]),axis=2)>32
    near=(np.minimum(blue,r)-g>64)&change
    far=(g-np.maximum(blue,r)>64)&change
    n=int((delta>0).sum())
    alpha=int((diff[:,:,3]!=0).sum())
    result=dict(changed=n,peak=int(delta.max()),alpha=alpha,changedOutside=int(((delta>0)&~(near|far)).sum()),
        marker8=int(far.sum()),marker64=int(near.sum()),firstChanged=np.argwhere(delta>0)[:16].tolist(),
        temporalPeak=int(abs(diff-previous).max()) if previous is not None else 0)
    result['withinScreen']=bool(alpha==0 and result['peak']<=1 and n<=delta.size//10000)
    return result,diff

def reduce(folder):
    root=folder.parent
    for f,h in load(root/'inputs21.json').items():assert sha((root/f).read_bytes())==h
    x=load(root/'ResponseProbe.bin')
    pid=load(root/'launch.json')['result']['process']['processIdentifier']
    def get(f):
        a=load(folder/(f+'.json'))
        assert a['pid']==pid and a['thermal']<2
        return a
    assert get('done')['status']=='complete'
    s,images,data=get('scene21'),get('images'),get('result')
    assert s['keys'] and sorted(s['keys'])==x['keys'] and s['source']==x['source']
    assert s['sha']==sha(x['shaders']['N'].encode()) and s['mode']==x['mode']
    assert [s[k] for k in ('w','h','format','samples')]==[1640,2360,81,4]
    assert abs(s['fov']-x['fov'])<.0001 and len(s['projection'])==16
    assert images['hashes']==data['hashes'] and len(images['frames'])==48
    frames={v['id']:v for v in x['frames']}
    assert len(frames)==8
    slots=[x['keys'].index(k) for k in s['keys']]
    bits=lambda a:np.array(a,'<u4').view('<f4')
    for row in images['frames']:
        fr=frames[row['id']]
        assert row['hash']==data['hashes'][row['stage']+'-'+str(row['id'])]
        assert min(row['errors'])<1 and row['projection']==s['projection']
        assert np.max(abs(bits(fr['camera'])-bits(row['pose'])))<.000005
        assert np.max(abs(np.array(fr['values'])[slots].reshape(-1)-row['slots']))<.000005
    previous=None
    result={}
    for i in frames:
        key=lambda tag:tag+'-'+str(i)
        for name in ['N','restored','final']:assert data['hashes'][key(name)]==data['hashes'][key('A')]
        def image(tag):
            raw=zlib.decompress((folder/(key(tag)+'.deflate')).read_bytes(),-15)
            assert sha(raw)==data['hashes'][key(tag)]
            return np.frombuffer(raw,'u1').reshape(2360,1640,4)
        result[i],previous=compare(image('A'),image('B'),image('M'),previous)
    report=timing(data['samples'],list(frames))
    report['checks']['scope']=all(v['marker8']>0 and v['marker64']>0 for v in result.values())
    report['checks']['pixels']=all(v['withinScreen'] for v in result.values())
    return dict(mode=x['mode'],pid=pid,images=result,timing=report,screenOnly=all(report['checks'].values()))

def selftest():
    ids=list(range(8))
    def mock(ms,noise=0,tail=False):
        t=9.
        rows=[]
        for r,pair,side,arm in order():
            times=[]
            for i in ids:
                cost={'A':10,'B':ms,'N':10+noise}[arm]
                if arm=='B' and tail and i==7:cost=11
                times.append([t,t+cost/1000,t-.0002,t+.012,t-.001]);t+=.02
            rows.append(dict(round=r,pair=pair,side=side,arm=arm,ids=ids.copy(),thermal=0,time=times))
        return rows
    ok=timing(mock(9),ids)
    assert all(ok['checks'].values()) and np.allclose(ok['B']['byFrameMedianMs'],1)
    assert not timing(mock(9.6),ids)['checks']['speed']
    assert not timing(mock(9,.6),ids)['checks']['speed']
    assert not timing(mock(9,tail=True),ids)['checks']['p95']
    for i in range(3):
        bad=mock(9)
        if i==0:bad[2]['ids'].reverse()
        if i==1:bad[0]['time'][1]=bad[0]['time'][0]
        if i==2:bad.pop()
        try:timing(bad,ids)
        except AssertionError:continue
        raise RuntimeError('accepted corrupt trace')
    a=np.zeros((100,100,4),'u1');m=a.copy();b=a.copy()
    m[0,0,:3]=[255,0,255];m[2,3,:3]=[0,255,0];b[0,0,2]=1
    stats,d=compare(a,b,m,None)
    assert stats['withinScreen'] and stats['marker64']==stats['marker8']==1
    b[0,0,2]=2
    assert not compare(a,b,m,d)[0]['withinScreen']
    b[0,0]=[0,0,0,1]
    assert not compare(a,b,m,d)[0]['withinScreen']
    print('synthetic frame, drift, tail, alignment, marker and image checks passed')
if __name__=='__main__':
    if sys.argv[1:]==['--selftest']:selftest()
    else:
        p=Path(sys.argv[1])
        r=reduce(p)
        (p.parent/'summary21.json').write_text(json.dumps(r,indent=2,allow_nan=False))
        print(r['timing']['checks'])
