"""Rebuild W75 trial groups by program and receipts from raw records; independent from reduce23."""
from pathlib import Path
import json, zlib, hashlib, math, statistics as st, sys
import numpy as np
if not __debug__:raise RuntimeError("assertions required")
def read(f):return json.loads(f.read_bytes())
def sha(b):return hashlib.sha256(b).hexdigest()
def stats(a):
    s=sorted(a)
    return [round(st.median(s),5),round(s[math.ceil(.95*len(s))-1],5)]
def run(root):
    d=root/'Lamps'
    src=read(root/'ResponseProbe.bin')
    H={k:sha(v.encode())for k,v in src['shaders'].items()}
    assert H['A']==H['N']=='029ad2fb2a1e3866c1b30f747172a8bb9905183dd4d6d08cd34a8a92ffcc51c0'
    assert H['B']=='896f7ba6348c18b5d8cd0f31737137829f7916bfc607b73dad99bb5c07296cb7'
    data=read(d/'result.json')
    assert read(d/'first23.json')['initial']==data['restored']
    ids=[2,14,29,42,46,47,48,49]
    assert read(d/'done.json')['status']=='complete'
    by={};last=-1
    for item in data['samples']:
        q,roundNo,arm,order=(item[k] for k in ('pair','round','arm','side'))
        assert q in ('B','N') and arm in ('A',q) and item['thermal'] in (0,1)
        assert item['ids']==ids and len(item['time'])==8
        for i,(begin,end,sent,done,setup) in zip(ids,item['time']):
            assert last<=setup<=sent<=begin<end<=done and math.isfinite(done)
            last=done
            by.setdefault((roundNo,q,arm,i),[]).append((order,(end-begin)*1000,(done-setup)*1000))
    assert sum(map(len,by.values()))==512
    def performance(sub):
        total={}
        for q in ('B','N'):
            gains=[];first=[];second=[]
            med={'A':[],q:[]};wall={'A':[],q:[]}
            for n in range(8):
                sums={}
                for tag in med:
                    arr=[row for i in sub for row in by[n,q,tag,i]]
                    positions={v[0] for v in arr}
                    assert len(arr)==2*len(sub) and positions in ({0,3},{1,2})
                    if tag=='A':starts=0 in positions
                    else: assert starts!=(0 in positions)
                    sums[tag]=sum(row[1] for row in arr)
                    med[tag].extend(row[1] for row in arr)
                    wall[tag].extend(row[2] for row in arr)
                pct=(1-sums[q]/sums['A'])*100
                gains.append(pct)
                (first if starts else second).append(pct)
            assert len(first)==len(second)==4
            total[q]=dict(gpu=[stats(v)for v in med.values()],rounds=[round(v,5) for v in gains],
                wall=[stats(v)for v in wall.values()],percent=round(st.median(gains),6),
                absDrift=round(st.median(map(abs,gains)),6),order=[round(st.median(v),6)for v in (first,second)])
        x=total['B']
        total['passed']=x['percent']>max(5,total['N']['absDrift']*2) and min(x['order'])>0 and x['gpu'][0][1]>=x['gpu'][1][1]
        return total
    imgs={}
    hashes=data['hashes']
    assert hashes==read(d/'images.json')['hashes'] and len(hashes)==48
    for i in ids:
        def load(tag):
            k=tag+'-'+str(i)
            raw=zlib.decompress((d/(k+'.deflate')).read_bytes(),-15)
            assert sha(raw)==hashes[k]
            return np.frombuffer(raw,'u1').reshape(2360,1640,4).astype('i2')
        assert len({hashes[t+'-'+str(i)] for t in ('A','N','final','restored')})==1
        a,b,m=map(load,'ABM')
        changed=np.any(a!=b,axis=2)
        sign=(np.minimum(m[:,:,0],m[:,:,2])-m[:,:,1]>64)&(np.abs(m[:,:,:3]-b[:,:,:3]).max(2)>32)
        elsewhere=changed&~sign
        imgs[i]=dict(hit=int(sign.sum()),changed=int(changed.sum()),elsewhere=int(elsewhere.sum()),
            peak=int(abs(a-b).max()),alpha=int(np.count_nonzero((b-a)[:,:,3])),
            points=[[int(x),int(y),a[y,x].tolist(),b[y,x].tolist(),bool(sign[y,x])]for y,x in np.argwhere(changed)[:400]])
    qual=all(0<v['hit'] and v['changed']<=387 and v['elsewhere']==v['alpha']==0 and v['peak']<=1 for v in imgs.values())
    costs={k:performance(t) for k,t in [('all',ids),('stroke',ids[:4]),('roll',ids[4:])]}
    return dict(source=H,resultSHA=sha((d/'result.json').read_bytes()),images=imgs,costs=costs,perPose={i:performance([i]) for i in ids},imagesPass=qual,timingPass=all(v['passed'] for v in costs.values()))
if __name__=='__main__':
    print(json.dumps(run(Path(sys.argv[1])),indent=1,allow_nan=False))
