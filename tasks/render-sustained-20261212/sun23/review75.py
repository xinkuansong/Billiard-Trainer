"""Independent W75 review using raw archives, no reducer import, device or build."""
from pathlib import Path
import numpy as np
import json,sys,zlib
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'radiance'))
from sources import sealed,digest
if not __debug__:raise RuntimeError('assertions required')
job='2590fb1c33ee47baa5bed3896ecdce7d'
raw=lambda k:sealed(k,job)
load=lambda k:json.loads(raw(k))
bits=lambda v:np.array(v,'<u4').view('f')
pid=load('launch.json')['result']['process']['processIdentifier']
def lamp(k):
    r=load('Lamps/'+k+'.json')
    assert r['pid']==pid and r['thermal']==0
    return r
def identity():
    manifest=load('inputs23.json')
    assert manifest==json.loads((here/'prepared23.json').read_bytes())
    for k,h in manifest.items():assert digest(raw(k))==h
    assert lamp('done')['status']=='complete' and b'uninstalled' in raw('remove.txt')
    assert b'com.youbilliards.cuephys ' in raw('after.txt') and b'lampcheck1212' not in raw('after.txt')
    x=load('ResponseProbe.bin');s=lamp('scene21')
    assert [s[k] for k in ['gpu','w','h','samples','format','hdr','battery']]==['Apple A16 GPU',1640,2360,4,81,True,1]
    assert s['lights']==x['rig'] and s['source']==x['source'] and abs(x['fov']-s['fov'])<1e-4
    assert sorted(s['keys'])==x['keys'] and len(s['keys'])==16
    a=x['shaders'];sha={k:digest(t.encode()) for k,t in a.items()}
    assert s['sha']==sha['A']==sha['N']=='029ad2fb2a1e3866c1b30f747172a8bb9905183dd4d6d08cd34a8a92ffcc51c0'
    assert sha['B']=='896f7ba6348c18b5d8cd0f31737137829f7916bfc607b73dad99bb5c07296cb7'
    assert a['M'].replace('E=float3(0.f);S=float3(1.f,0.f,1.f);\n','')==a['B']
    assert lamp('result')['restored']==lamp('first23')['initial']
    return x,s,sha

def pictures(x,s,sha):
    frames=lamp('images');rows=frames['frames']
    assert frames['hashes']==lamp('result')['hashes'] and len(rows)==48
    out=[];prev={}
    for frame in x['frames']:
        i=frame['id']
        if i==46:prev={}
        images={r['stage']:r for r in rows if r['id']==i}
        assert set(images)=={'A','B','M','N','restored','final'}
        assert len(set(images[k]['hash'] for k in ['A','N','restored','final']))==1
        for tag,item in images.items():
            assert item['surface']==sha.get(tag,sha['A']) and item['projection']==s['projection'] and min(item['errors'])<1
            expected=[frame['bits'][k] for k in x['keys']+['cueStick.rootNode','cueStickModel']]+[frame['camera']]
            assert np.max(abs(bits(expected)-bits(item['nodes'])))<5e-6
            assert item['pose']==item['nodes'][-1]
            v=[frame['values'][x['keys'].index(k)] for k in s['keys']]
            assert np.max(abs(np.ravel(v)-item['slots']))<5e-6
        def color(t):
            key=t+'-'+str(i)
            rawBGRA=zlib.decompress(raw('Lamps/'+key+'.deflate'),-15)
            assert digest(rawBGRA)==frames['hashes'][key]==images[t]['hash']
            return np.frombuffer(rawBGRA,'u1').reshape(2360,1640,4)
        a,b,m=map(color,'ABM')
        dif=b.astype('i2')-a
        mask=(dif!=0).any(2)
        magenta=(np.minimum(m[:,:,0],m[:,:,2]).astype(int)>64+m[:,:,1].astype(int))&(np.max(abs(m[:,:,:3].astype('i2')-b[:,:,:3]),2)>32)
        assert magenta.any() and not (mask&~magenta).any() and not dif[:,:,3].any() and abs(dif).max()<=1
        rgb=dif[:,:,2::-1]
        changes={(int(u),int(y)):rgb[y,u].tolist() for y,u in zip(*np.where(mask))}
        rep=prev.keys()&changes.keys()
        out.append(dict(id=i,marked=int(magenta.sum()),outside=int((mask&~magenta).sum()),
            changed=len(changes),pixels=[[u,y,*v] for (u,y),v in changes.items()],
            signedRGB=rgb.sum((0,1)).tolist(),sameXY=len(rep),flip=sum(int(np.any(np.array(prev[k])*changes[k]<0)) for k in rep)))
        prev=changes
    return out

def describe(v):
    return np.array([np.min(v),np.median(v),np.sort(v)[int(np.ceil(.95*len(v)))-1],np.max(v)]).tolist()
def timing(x):
    rows=lamp('result')['samples']
    assert lamp('progress')['samples']==rows and len(rows)==64
    ids=[f['id'] for f in x['frames']]
    assert ids==[2,14,29,42,46,47,48,49]
    pair=[];arm=[];order=[];sw=[];last=None
    for j,row in enumerate(rows):
        r=j//8;side=j%4;tag=('BN' if r in (0,1,4,5) else 'NB')[j%8//4]
        asc=r in (0,2,5,7)
        k=('AxxA' if asc else 'xAAx')[side].replace('x',tag)
        assert [row[a] for a in ['ids','round','pair','side','arm','thermal']]==[ids,r,tag,side,k,0]
        pair.extend([tag]*8);arm.extend([k]*8);order.extend([asc]*8)
        sw.extend([k!=last]+[False]*7);last=k
    pair,arm,sw=map(np.array,[pair,arm,sw])
    start,end,issue,done,before=np.array([r['time'] for r in rows]).reshape(512,5).T
    assert ((before<=issue)&(issue<=start)&(start<end)&(end<=done)).all() and (done[:-1]<=before[1:]).all()
    cost=(end-start)*1000
    lead=(start-issue)*1000
    wall=(done-before)*1000
    first=int(np.argmax(cost>30));idx=np.arange(512);rnd=idx//64
    assert ((cost>30)==(idx>=first)).all()
    parts={}
    for name,mask in [('all',idx>=0),('stroke',idx%8<4),('roll',idx%8>=4),('first6',rnd<6),('last2',rnd>=6)]:
        parts[name]={}
        for tag in 'BN':
            ref=mask&(pair==tag)&(arm=='A');cand=mask&(pair==tag)&(arm==tag)
            pct=[];byOrder=[[],[]]
            for i in np.unique(rnd[mask]):
                a,b=ref&(rnd==i),cand&(rnd==i)
                assert a.sum()==b.sum()>0
                gain=100*(1-cost[b].sum()/cost[a].sum())
                pct.append(float(gain));byOrder[0 if order[64*i] else 1].append(gain)
            parts[name][tag]=dict(paired=pct,median=float(np.median(pct)),absDrift=float(np.median(np.abs(pct))),
                wins=sum(p>0 for p in pct),orders=[float(np.median(v)) for v in byOrder],
                ms=[describe(cost[t]) for t in [ref,cand]],wall=[describe(wall[t]) for t in [ref,cand]])
    intervals={}
    for title,mask in [('before',idx<first),('after',idx>=first)]:
        d={}
        for code in ('BA','BB','NA','NN'):
            t=mask&(pair==code[0])&(arm==code[1])
            d[code]=dict(n=int(t.sum()),gpu=describe(cost[t]),preGPU=describe(lead[t]),wall=describe(wall[t]),
                switched=int((sw&t).sum()),steady=describe(cost[t&~sw]),over40=int((cost[t]>40).sum()))
        intervals[title]=d
    cold={k:[(v[1]-v[0])*1000,(v[3]-v[4])*1000] for k,v in lamp('first23')['first'].items()}
    return dict(groups=parts,window=intervals,firstSlow=int(first+1),startSeconds=start[first]-start[0],
        enteredSeconds=start[first]-lamp('started')['time'],gpuAtBoundary=cost[first-3:first+3].tolist(),
        firstGPUAndWall=cold,slowNotSwitch=int(((idx>=first)&~sw).sum()),slowCount=int((idx>=first).sum()),
        gtBudget=int((cost>1000/60).sum()),firstFrameCost=float(cost[0]))
def main():
    x,s,h=identity()
    result=dict(job=job,pid=pid,hashes=h,scene=s,frames=pictures(x,s,h),timing=timing(x))
    t=result['timing'];ref=load('summary23.json')
    for k,group in [('all',ref['timing']),('stroke',ref['phases']['stroke']),('roll',ref['phases']['roll'])]:
        for tag in 'BN':
            y=t['groups'][k][tag]
            assert np.allclose(y['paired'],group[tag]['roundPct' if k=='all' else 'paired'])
            assert np.allclose(np.array(y['ms'])[:,2],group[tag]['p95'])
    for row in result['frames']:
        assert row['marked']==ref['images'][str(row['id'])]['magenta']
    (here/'review75.json').write_text(json.dumps(result,indent=2,allow_nan=False)+'\n')
    print({k:v for k,v in t.items() if k not in ['window','groups','firstGPUAndWall']})
    for k,g in t['groups'].items():print(k,[(round(v['median'],3),v['wins'],np.round(v['orders'],2),np.round(np.array(v['ms'])[:,2],3),round(v['absDrift'],3)) for v in g.values()])
    print([v['pixels'] for v in result['frames']])
if __name__=='__main__':main()
