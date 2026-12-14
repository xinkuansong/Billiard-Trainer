"""Read W68-style packets. A=N=R21, B=single blocker, M=the B branch marked magenta."""
from pathlib import Path
import sys,zlib,json
import numpy as np
if not __debug__:raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
if not (here/'reduce21.py').exists():sys.path.insert(0,str(here.parent/'clear21'))
from reduce21 import compare,order,timing,sha,load

def phase(report,sl):
    out={}
    for tag in 'BN':
        y=np.array(report[tag]['allMs'])[:,:,sl]
        a,b=y[:,[0,3]],y[:,[1,2]]
        gain=100*(1-b.sum((1,2))/a.sum((1,2)))
        out[tag]=dict(paired=gain.tolist(),median=float(np.median(gain)),drift=float(np.median(abs(gain))),
             order=[float(np.median(gain[i])) for i in [[0,2,5,7],[1,3,4,6]]],
             p95=[float(np.quantile(g,.95,method='inverted_cdf')) for g in (a,b)],
             medianMs=[float(np.median(g)) for g in (a,b)])
    b=out['B']
    out['pass']=b['median']>max(5,2*out['N']['drift']) and min(b['order'])>0 and b['p95'][1]<=b['p95'][0]
    return out

def checkImage(a,b,m,prev):
    result,diff=compare(a,b,m,prev)
    # M changes the contribution only inside the new branch. Count all M/B differences
    # separately from strongly magenta responses and keep out-of-marker deltas.
    blue,g,r,_=m.astype('i2').transpose(2,0,1)
    mask=(np.minimum(blue,r)-g>64)&(abs(m[:,:,:3].astype('i2')-b[:,:,:3]).max(2)>32)
    changed=(diff!=0).any(2)
    outside=int((changed&~mask).sum())
    stats={k:result[k] for k in ['changed','peak','alpha','temporalPeak','withinScreen','firstChanged']}
    stats.update(magenta=int(mask.sum()),markerDelta=int((m!=b).any(2).sum()),outside=outside,
                 samePlace=int((changed&(prev!=0).any(2)).sum()) if prev is not None else None)
    stats['pass']=stats['withinScreen'] and stats['magenta']>0 and outside==0
    return stats,diff

def reduce(folder):
    root=folder.parent
    for k,h in load(root/'inputs23.json').items():assert sha((root/k).read_bytes())==h
    x=load(root/'ResponseProbe.bin')
    tags={k:sha(v.encode()) for k,v in x['shaders'].items()}
    assert tags['A']==tags['N']=='029ad2fb2a1e3866c1b30f747172a8bb9905183dd4d6d08cd34a8a92ffcc51c0'
    assert tags['B']=='896f7ba6348c18b5d8cd0f31737137829f7916bfc607b73dad99bb5c07296cb7'
    assert tags['M']=='a9344a877c1b9c6a3957d60f234d9354d9a43373e602925378c318cad05bb99d'
    pid=load(root/'launch.json')['result']['process']['processIdentifier']
    def get(k):
        v=load(folder/(k+'.json'))
        assert v['pid']==pid and v['thermal']<2
        return v
    assert get('done')['status']=='complete'
    s,images,data,first=[get(k) for k in ('scene21','images','result','first23')]
    assert s['source']==x['source'] and s['lights']==x['rig'] and sorted(s['keys'])==x['keys']
    assert s['mode']==x['mode']=='stroke-roll' and s['sha']==tags['A'] and s['hdr']
    assert s['initial']=='8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6'
    assert first['initial']==data['restored'] and set(first['first'])==set(tags)
    assert [s[k] for k in ('w','h','format','samples')]==[1640,2360,81,4]
    assert abs(s['fov']-x['fov'])<.0001 and len(s['projection'])==16
    f={row['id']:row for row in x['frames']}
    assert list(f)==[2,14,29,42,46,47,48,49]
    hashes=images['hashes']
    assert hashes==data['hashes'] and len(hashes)==len(images['frames'])==48
    slots=[x['keys'].index(k) for k in s['keys']]
    bits=lambda a:np.array(a,'<u4').view('<f4')
    seen=set()
    for row in images['frames']:
        stage,i=row['stage'],row['id']
        fr=f[i]
        key=stage+'-'+str(i)
        assert key not in seen and row['hash']==hashes[key]
        seen.add(key)
        assert row['surface']==tags['A' if stage in ('restored','final') else stage]
        assert min(row['errors'])<1 and row['projection']==s['projection']
        poses=[fr['bits'][k] for k in x['keys']+['cueStick.rootNode','cueStickModel']]+[fr['camera']]
        assert np.max(abs(bits(row['nodes'])-bits(poses)))<.000005 and row['pose']==row['nodes'][-1]
        assert np.max(abs(np.array(fr['values'])[slots].reshape(-1)-row['slots']))<.000005
    result={};prev=None
    for i in f:
        key=lambda tag:tag+'-'+str(i)
        assert all(hashes[key(a)]==hashes[key('A')] for a in ['N','restored','final'])
        def image(tag):
            raw=zlib.decompress((folder/(key(tag)+'.deflate')).read_bytes(),-15)
            assert sha(raw)==hashes[key(tag)]
            return np.frombuffer(raw,'u1').reshape(2360,1640,4)
        if i==46:prev=None
        result[i],prev=checkImage(image('A'),image('B'),image('M'),prev)
    for start in [2,46]:
        assert len({hashes['A-'+str(i)] for i in f if f[i]['phase']==f[start]['phase']})==4
    report=timing(data['samples'],list(f))
    phases={'stroke':phase(report,slice(0,4)),'roll':phase(report,slice(4,8))}
    cold={k:dict(gpuMs=(v[1]-v[0])*1000,wallMs=(v[3]-v[4])*1000) for k,v in first['first'].items()}
    checks=dict(report['checks'],pixels=all(v['pass'] for v in result.values()),phases=all(v['pass'] for v in phases.values()),
                hardware=s['gpu']=='Apple A16 GPU',unplugged=s['battery']==1)
    return dict(pid=pid,first=cold,images=result,timing=report,phases=phases,checks=checks,screenOnly=all(checks.values()))

def selftest():
    a=np.zeros((100,100,4),'u1');m=a.copy();b=a.copy()
    b[0,0,2]=1;m[0,0,:3]=[255,0,255]
    good,d=checkImage(a,b,m,None)
    assert good['pass'] and checkImage(a,b,m,d)[0]['samePlace']==1
    assert not checkImage(a,b,a,None)[0]['pass']
    b[0,0,2]=2
    assert not checkImage(a,b,m,d)[0]['pass']
    b[0,0]=0;b[0,1,0]=1
    assert not checkImage(a,b,m,d)[0]['pass']
    t=1.;rows=[];ids=list(range(8))
    for r,p,s,arm in order():
        times=[]
        for i in ids:
            ms=(7 if i<4 else 11) if arm=='B' else 10
            times.append([t,t+ms/1000,t-.0002,t+.012,t-.001]);t+=.02
        rows.append(dict(round=r,pair=p,side=s,arm=arm,ids=ids,thermal=0,time=times))
    report=timing(rows,ids)
    assert report['checks']['speed'] and phase(report,slice(0,4))['pass'] and not phase(report,slice(4,8))['pass']
    print('R23 marker, 1-code boundary, spatial and phase reversal checks passed')
if __name__=='__main__':
    if sys.argv[1:]==['--selftest']:selftest()
    else:
        p=Path(sys.argv[1]);r=reduce(p)
        (p.parent/'summary23.json').write_text(json.dumps(r,indent=2,allow_nan=False))
        print(r['checks'])
