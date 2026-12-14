"""Independent R20-03 reconstruction from the signed-off archive, excluding the original reducer."""
from pathlib import Path
import hashlib, json, zlib
import numpy as np
if not __debug__: raise ValueError('checks required')
here=Path(__file__).resolve().parent
run=Path('output/local-test-runs/1543aab53b734b9cb1cdc7a32e6aecac')
seal=json.loads((run/'run.json').read_bytes())['evidence_sha256']
sha=lambda b:hashlib.sha256(b).hexdigest()
def raw(f):
    b=(run/'evidence'/f).read_bytes()
    assert sha(b)==seal[f]
    return b
def read(f):return json.loads(raw(f))
pid=read('launch.json')['result']['process']['processIdentifier']
def lamp(f):
    r=read('Lamps/'+f+'.json')
    assert r['pid']==pid and r['thermal']==0
    return r
assert lamp('done')['status']=='complete' and b'uninstalled' in raw('remove.txt')
assert b'com.youbilliards.lampcheck1212' not in raw('after.txt') and b'com.youbilliards.cuephys ' in raw('after.txt')
prepared=json.loads((here/'prepared20.json').read_bytes())
for f,h in prepared['generatedSHA256'].items():assert sha(raw(f))==h
assert read('identity0.json')['base']==sha(raw('before.json'))
fixture=read('ResponseProbe.bin')
w=read('w65.json')
assert sha(raw('w65.json'))==fixture['source']==prepared['inputSHA256']
s=lamp('setup')
r=lamp('result')
assert s['sha']==w['referenceSHA256']==sha(fixture['shaders']['N'].encode())
assert [s[k] for k in ('format','samples','w','h')]==[81,4,1640,2360]
assert s['stickHidden'] and sorted(s['keys'])==fixture['keys']
def floats(x):return np.array(x,'<u4').view('<f4').astype(float)
assert abs(s['fov']-w['selected']['solvedFOVdeg'])<1e-5
eye=floats(s['camera']).reshape(4,4).T
assert np.max(abs(eye-w['selected']['cameraToWorldRows']))<5e-6
err=[]
for key,(x,y,z) in s['points'].items():
    X,Y,Z,_=np.linalg.solve(eye,np.r_[w['selected']['worldXYZ'][key],1])
    err.extend([x-820+1180*X/Z/np.tan(np.deg2rad(s['fov']/2)),y-1180+1180*Y/Z/np.tan(np.deg2rad(s['fov']/2))])
assert max(map(abs,err))<1
summary=dict(pid=pid,run=run.name,maxProjectionError=max(map(abs,err)),layouts={})
samples=r['samples']
assert len(samples)==128
clock=np.array([v['time'] for v in samples]).reshape(512,4)
t0,t1,host,done=clock.T
assert (host<=t0).all() and (t0<t1).all() and (t1<=done).all() and (done[:-1]<=host[1:]).all()
assert {v['thermal'] for v in samples}=={0}
summary['gpuSpanSeconds']=t1[-1]-t0[0]
def picture(name,tag):
    stem=name+'-'+tag
    data=zlib.decompress(raw('Lamps/'+stem+'.deflate'),-15)
    assert sha(data)==r['hashes'][stem]
    return np.frombuffer(data,'u1').reshape(2360,1640,4)
for name in ('full','sparse'):
    binding=lamp(name+'-binding')
    assert s['projection']==binding['projection'] and s['camera']==binding['camera']
    slots=[w['reconstructedSlots'][name][fixture['keys'].index(key)] for key in s['keys']]
    gap=float(np.max(abs(np.array(slots)-binding['rows'])))
    assert gap<5e-6
    active=[k for k,row in zip(s['keys'],binding['rows']) if row[3]>0]
    assert sorted(active)==(fixture['keys'] if name=='full' else w['sparseKeys'])
    a=picture(name,'A')
    for tag in ['restored','final','N']:assert np.array_equal(a,picture(name,tag))
    b=picture(name,'B').astype('i2')
    k=picture(name,'K')
    m=picture(name,'M').astype('i2')
    blue,g,red,_=m.transpose(2,0,1)
    signal=np.minimum(blue,red)-g
    marker=(signal>64)&(abs(m[:,:,:3]-a[:,:,:3]).max(2)>32)
    count=int(marker.sum())
    assert count==r['counts'][name]
    y=abs(a-b).max(2)
    out=(~marker)&(y>1)
    oracle=abs(k-b)
    assert int(oracle.max())<=1 and np.count_nonzero(oracle)<=387
    assert np.array_equal(a[:,:,3],b[:,:,3])
    points=[]
    for i,j in zip(*np.where(out)):
        points.append(dict(x=int(j),y=int(i),maxDelta=int(y[i,j]),marker=m[i,j].tolist(),
            ref=a[i,j].tolist(),trial=b[i,j].tolist(),adjacent=bool(marker[i-1:i+2,j-1:j+2].any())))
    res=dict(active=active,slotMaxError=gap,marker=count,screenPct=100*count/y.size,changed=int((y>0).sum()),
        insideChanged=int((y[marker]>0).sum()),maxDelta=int(y.max()),outsideChanged=int((y[~marker]>0).sum()),
        outsideOver1=points,oraclePixels=int((oracle.max(2)>0).sum()),oracleChannels=int((oracle>0).sum()),
        oracleMax=int(oracle.max()),alphaEqual=True,restorationByteExact=True)
    summary['layouts'][name]=res
for trim in [0,1]:
    table={}
    diffs={}
    for name in ('full','sparse'):
        table[name]={}
        for tag in 'BN':
            data=np.zeros((8,2,2,4-trim))
            orders=[]
            for i in range(8):
                group=[v for v in samples if (v['layout'],v['tag'],v['round'])==(name,tag,i)]
                order=''.join(v['arm'] for v in group)
                assert order in ('A'+tag*2+'A',tag+'AA'+tag) and [v['side'] for v in group]==list(range(4))
                orders.append(order[0]=='A')
                for j,key in enumerate(['A',tag]):
                    a=np.array([v['time'] for v in group if v['arm']==key])[:,trim:,:]
                    data[i,j]=(a[:,:,1]-a[:,:,0])*1000
            assert sum(orders)==4
            ms=data.mean((2,3))
            delta=ms[:,0]-ms[:,1]
            diffs[name,tag]=delta
            pct=100*delta/ms[:,0]
            table[name][tag]=dict(medianMs=float(np.median(delta)),pairedPct=float(np.median(pct)),minPct=float(pct.min()),
                byOrder=[float(np.median(pct[np.array(orders)==k])) for k in (True,False)],
                drift=float(np.median(abs(pct))),median=np.median(data,axis=(0,2,3)).tolist(),
                p95=np.quantile(data,.95,axis=(0,2,3),method='inverted_cdf').tolist())
    extra=np.median(diffs['full','B']-diffs['sparse','B'])
    nf,ns=diffs['full','N'],diffs['sparse','N']
    noise=max(np.median(abs(d)) for d in [nf,ns,nf-ns])
    B=table['full']['B']
    gates=[B['pairedPct']>max(5,table['full']['N']['drift']*2),min(B['byOrder'])>0,
           all(v['B']['p95'][0]>=v['B']['p95'][1] for v in table.values()),extra>2*noise]
    key='withoutFirst' if trim else 'primary'
    summary[key]=dict(table,extraMs=float(extra),noiseMs=float(noise),passed=bool(all(gates)))
    ref=read('summary20.json')[key]
    for name in table:
        for tag,v in table[name].items():
            assert abs(ref[name][tag]['medianPct']-v['pairedPct'])<1e-8
    assert abs(extra-ref['extraMs'])<1e-8 and abs(noise-ref['noiseMs'])<1e-8 and all(gates)==ref['passed']
(here/'review20.json').write_text(json.dumps(summary,indent=2)+'\n')
print(summary['layouts']['full']['outsideOver1'])
for key in ['primary','withoutFirst']:
    t=summary[key]
    print(key,t['extraMs'],t['noiseMs'],t['passed'])
    for name in ('full','sparse'):print(name,t[name]['B'],t[name]['N']['drift'])
