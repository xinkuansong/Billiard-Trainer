"""R22 complete-image qualification before any comparison of GPU costs."""
from pathlib import Path
import hashlib,json,sys,zlib
import numpy as np
if not __debug__:raise RuntimeError('assertions required')
read=lambda p:json.loads(p.read_bytes())
sha=lambda b:hashlib.sha256(b).hexdigest()
def ordered():
    for r in range(8):
        for tag in ('CN' if r%4<2 else 'NC'):
            for i,k in enumerate(('AxxA' if r in (0,2,5,7) else 'xAAx').replace('x',tag)):
                yield r,tag,i,k
def dist(x):
    return dict(n=len(x),median=float(np.median(x)),p95=float(np.quantile(x,.95,method='inverted_cdf')),
                min=float(min(x)),max=float(max(x)))
def cost(data,setup):
    cold=np.array(data['cold'])
    hot=np.array(data['hot'])
    assert cold.shape==(6,) and hot.shape==(8,6) and len(data['samples'])==64
    def interval(row):
        s,e,*_=row
        assert 0<s<e
        return (e-s)*1000
    coldGPU=interval(cold)
    assert list(cold)==setup['cold']
    warm=np.array([interval(v) for v in hot])
    def wall(v):return float(1000*(v[-1]-v[2]))
    result=dict(firstRenderGPU=interval(setup['firstA']),firstReadGPU=interval(setup['firstC']),
        setupMS=setup['setupMS'],coldGPU=coldGPU,coldWall=wall(cold),warmGPU=dist(warm),
        warmWall=dist([wall(r) for r in hot]),warmEach=warm.tolist())
    previous=setup['firstC'][1]
    tags={k:{arm:np.zeros((2,43)) for arm in ('A',k)} for k in 'CN'}
    cpu={k:[] for k in 'ACN'}
    for (r,tag,side,arm),row in zip(ordered(),data['samples']):
        assert [row[k] for k in ('round','tag','side','arm')]==[r,tag,side,arm]
        lo=r*43//8;hi=(r+1)*43//8
        assert (row['lo'],row['hi'],len(row['times']))==(lo,hi,hi-lo) and row['thermal']<2
        if side==0 and tag==('C' if r%4<2 else 'N'):
            s,e,begin,enc,submit,end=hot[r]
            assert previous<=begin<=enc<=submit<=s<e<=end
            previous=end
        n=0 if side<2 else 1
        for j,v in enumerate(row['times']):
            s,e,issue,done,begin,path,finish=v
            assert previous<=begin<=issue<=s<e<=done<=finish and path==int(arm!='A')
            tags[tag][arm][n,lo+j]=interval(v)
            cpu[arm].append(1000*(issue-begin))
            previous=finish
    result['beforeRenderMS']={k:dist(v) for k,v in cpu.items()}
    for tag in 'CN':
        a,b=tags[tag]['A'],tags[tag][tag]
        assert a.min()>0 and b.min()>0
        totals=[v.mean(0).sum() for v in [a,b]]
        blocks=[]
        for i in range(8):
            ix=slice(i*43//8,(i+1)*43//8)
            blocks.append(100*(1-b[:,ix].sum()/a[:,ix].sum()))
        result[tag]=dict(ref=dist(a.ravel()),trial=dist(b.ravel()),totals43=totals,
            roundPct=blocks,paired=float(np.median(blocks)),drift=float(np.median(np.abs(blocks))),
            order=[float(np.median(np.array(blocks)[idx])) for idx in [[0,2,5,7],[1,3,4,6]]],
            byPosition=(a-b).mean(0).tolist(),readOnlyPct=100*(1-totals[1]/totals[0]))
    a,b=tags['C']['A'].mean(0),tags['C']['C'].mean(0)
    def scenario(seed,initial):
        # Per-position paired sum, not an uninterrupted trace. seed is paid once.
        v=b.copy();v[:initial]=a[:initial]
        total=v.sum()+seed
        gains=np.cumsum(a-v)-seed
        hits=np.flatnonzero(gains>0)
        return dict(gpuMS=float(total),pct=float(100*(1-total/a.sum())),firstNetWin=int(hits[0]+1) if len(hits) else None)
    result['cost43']={k:scenario(v,i) for k,v,i in [('hot',np.median(warm),0),('cold',coldGPU,0),
        ('hotOriginalFirst',np.median(warm),1),('coldOriginalFirst',coldGPU,1)]}
    # First actual read can also be slower than a hot read.
    result['coldSeedPlusFirstReadMS']=float(coldGPU+result['firstReadGPU']+b[1:].sum())
    limit=max(5,2*result['N']['drift'])
    result['hotScreenOnly']=bool(result['cost43']['hotOriginalFirst']['pct']>limit and
        min(result['C']['order'])>0 and result['C']['trial']['p95']<=result['C']['ref']['p95'])
    return result

def diff(a,b):
    y=abs(a.astype('i2')-b).max(2)
    return dict(changed=int((y>0).sum()),peak=int(y.max()),firstYX=np.argwhere(y>0)[:20].tolist())
def evaluate(folder,rejected=False):
    ev=folder.parent
    for name,h in read(ev/'inputs22.json').items():assert sha((ev/name).read_bytes())==h
    fixture=read(ev/'ResponseProbe.bin')
    pid=read(ev/'launch.json')['result']['process']['processIdentifier']
    def get(f):
        a=read(folder/(f+'.json'))
        assert a['pid']==pid
        return a
    def image(k):
        data=zlib.decompress((folder/(k+'.deflate')).read_bytes(),-15)
        return np.frombuffer(data,'u1').reshape(2360,1640,4)
    s=get('setup');q=get('qualification')
    assert get('seed')['valid']>100000 and get('seed')['hash']==s['seedHash']
    assert s['sha']==sha(fixture['shaders']['N'].encode()) and s['input']==fixture['source']
    assert s['samples']==4 and s['format']==81 and [s['w'],s['h']]==[1640,2360] and min(s['errors'])<1
    assert sha(image('unready'))==s['initial'] and s['firstA'][5]==0 and s['firstC'][5]==1
    expected=[fixture['slots']['full'][fixture['keys'].index(k)] for k in s['keys']]
    assert len(set(s['keys']))==16 and np.max(abs(np.array(expected).flatten()-s['slots']))<5e-6
    out=dict(pid=pid,source=fixture['source'],status=get('done')['status'],qualified=False)
    if rejected:
        out['last']=q['frames'][-1] if q['frames'] else None
        for k in ['C','N','restore']:
            if (folder/('reject-'+k+'.deflate')).exists() and k!='A':
                out['difference']=diff(image('reject-A'),image('reject-'+k))
        return out
    assert out['status']=='complete'
    d=get('result');rows=q['frames']
    assert len(rows)==43*3+5 and rows==d['frames'] and all(i['ok'] and i['sha']==i['ref'] for i in rows)
    assert [i['stage'] for i in rows[-5:]]==['contact','ball','camera','onlyBalls','onlyCamera']
    for i in range(43):
        group=rows[i*3:i*3+3]
        assert [q['stage'] for q in group]==['N','C','A']
        for row in group:
            assert row['index']==i and row['ref']==group[0]['ref']
            bits=lambda v:np.asarray(v,'<u4').view('<f4')
            assert np.max(abs(bits(row['child'])-bits(fixture['frames'][i]['nodes'][17])))<5e-6
    assert rows[0]['ref']==s['initial']
    hidden=image('uncovered-A')
    visible=[]
    for i in [0,fixture['peak'],42]:
        a=image(str(i)+'-A')
        assert sha(a)==rows[3*i]['ref']
        m=image(str(i)+'-M').astype('i2')
        blue,g,red,_=m.transpose(2,0,1)
        mask=(np.minimum(blue,red)-g>64)&(abs(m[:,:,:3]-a[:,:,:3]).max(2)>32)
        visible.append(dict(index=i,marked=int(mask.sum()),cueChangedVsHidden=diff(a,hidden)['changed']))
    assert [v['marked'] for v in visible]==get('marks')['counts'] and min(v['marked'] for v in visible)>100000
    assert len(set(i['ref'] for i in rows[:129]))>=2 and visible[0]['cueChangedVsHidden']>0
    states=d['states']
    assert all(e['active'] and e['thermal']<2 and not e['lowPower'] for e in states)
    assert np.all(np.diff([e['time'] for e in states])>=0)
    out.update(qualified=True,visibility=visible,conditions=states,cost=cost(d,s))
    return out
def selftest():
    def test(readCost,noise):
        seed=lambda t,ms:[t,t+ms/1000,t-.004,t-.003,t-.001,t+ms/1000+.001]
        data=dict(samples=[],hot=[],cold=seed(.2,60))
        setup=dict(cold=data['cold'],firstA=[.1,.12],firstC=[.3,.32],setupMS=2)
        t=1.
        for r,tag,side,arm in ordered():
            if len(data['samples'])%8==0:
                data['hot'].append(seed(t,10));t+=.1
            times=[]
            lo,hi=r*43//8,(r+1)*43//8
            for i in range(lo,hi):
                times.append([t,t+{'A':20,'C':readCost,'N':20+noise}[arm]/1000,t-.001,t+.03,t-.002,int(arm!='A'),t+.031])
                t+=.04
            data['samples'].append(dict(round=r,tag=tag,side=side,arm=arm,times=times,lo=lo,hi=hi,thermal=0))
        return data,setup
    d,s=test(15,0)
    result=cost(d,s)
    assert abs(result['cost43']['hotOriginalFirst']['gpuMS']-660)<1e-6 and result['hotScreenOnly']
    assert not cost(*test(19,0))['hotScreenOnly'] and not cost(*test(15,4))['hotScreenOnly']
    d['samples'][1]['times'][0][5]=0
    try:cost(d,s)
    except AssertionError:pass
    else:raise ValueError('miss accepted')
    print('R22 synthetic timing, first-frame cost, drift and miss gates passed')
if __name__=='__main__':
    if sys.argv[1:]==['--selftest']:selftest()
    else:
        path=Path(sys.argv[1])
        output=evaluate(path,'--rejected' in sys.argv[2:])
        (path.parent/'summary22.json').write_text(json.dumps(output,indent=2,allow_nan=False))
        print('R22 qualified:',output['qualified'])
