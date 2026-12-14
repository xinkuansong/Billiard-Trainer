"""Reconstruct direct A-X contrasts. Synthetic colors measure diagnostic cost only."""
from probe import folder,make,codes,prior,digest,sealed
import sys,json,zlib
import numpy as np
tags='NPSITBWOFXU'
def frames(read,label,trial,tags):
    images=trial['images']
    assert ''.join(v['arm']for v in images)=='AA'+tags+'ZA'
    assert len({r['sha']for r in images if r['arm']=='A'})==1
    assert images[0]['sha']==images[2]['sha'],'copy mismatch'
    ref=None;result={}; masks={}
    for r in images:
        tag=r['arm']
        if tag in result:continue
        raw=zlib.decompress(read('Lamps/'+label+'-'+r['sha']+'.deflate'),-15)
        assert digest(raw)==r['sha']
        a=np.frombuffer(raw,'u1').reshape(1640,2360,4)
        if ref is None:ref=a
        diff=np.abs(a.astype('i2')-ref)
        delta=diff.max(2)
        mask=delta>0
        masks[tag]=mask
        result[tag]=dict(count=int(mask.sum()),share=mask.mean(),over1=int((delta>1).sum()),
            peak=int(delta.max()),alpha=int((diff[:,:,3]>0).sum()),over16=int((delta>16).sum()),sha=r['sha'])
        if tag in 'PSITBWOUZLV':
            result[tag]['cells']=np.rint(mask.reshape(41,40,59,40).mean((1,3))*100).astype(int).tolist()
    out={}
    for full,part1,part2 in [('I','P','S'),('F','T','O')]:
        if full not in masks:continue
        a,b=masks[part1],masks[part2]
        out[full]=dict(overlap=int((a&b).sum()),xor=int(((a|b)^masks[full]).sum()))
    return result,out
def contrast(rows,idx,tag):
    controls=[];changes=[];series=[];starts=[];gaps=[]
    for round in range(8):
        g=[r for r in rows if r['round']==round and r['tag']==tag]
        assert len(g)==4 and [r['side'] for r in g]==list(range(4))
        order=''.join(r['arm'] for r in g)
        assert order==('A'+2*tag+'A' if (round+idx)%2==0 else tag+'AA'+tag)
        x=np.array([r['time']for r in g])
        assert x.shape==(4,4,4) and np.isfinite(x).all() and (x[:,:,0]>0).all()
        dt=1000*(x[:,:,1]-x[:,:,0])
        assert np.all(dt>0)
        gaps.append((1000*(x[1:,0,0]-x[:-1,-1,1])).tolist())
        starts.append(1000*(x[0,0,0]-rows[0]['time'][0][0]))
        a,b=[dt[[j for j,k in enumerate(order)if k==name]]for name in ('A',tag)]
        series.append([a,b])
        controls.append(a.mean());changes.append(b.mean())
    a,b=map(np.array,[controls,changes])
    gains=1-b/a
    order=[np.median(gains[(idx+i)%2::2]) for i in (0,1)]
    s=np.asarray(series)
    def split(q):
        at,bt=s[:,:,:,q].reshape(8,2,-1).mean(2).T
        return np.median(1-bt/at)
    return dict(control=a.tolist(),variant=b.tolist(),pairs=gains.tolist(),order=order,
                gain=np.median(gains),win=int((gains>0).sum()),savedMs=np.median(a-b),
                first=split(slice(0,1)),other=split(slice(1,4)),late=np.median(gains[4:]),
                early=np.median(gains[:4]),pcts=[np.percentile(s[:,i],[50,95,99]).tolist()for i in (0,1)],
                removeOne=[np.median(np.delete(gains,i))for i in range(8)],gap=np.percentile(gaps,[50,95,100]).tolist(),start=starts)
def report(job,finish=False):
    poses=("third","first")
    read=lambda k:sealed(k,job)
    get=lambda k:json.loads(read('Lamps/'+k+'.json'))
    from remainder import initial,revised,labels
    if finish:
        from finish import finishLabels as tags,materials
        from low import thirdJob,generate,buildonly
        poses=('third',) if job==thirdJob else ('first',)
        src,blob,dev=materials() if job==thirdJob else generate()
    else:
        tags='NPSITBWOFXU' if job==initial else labels
        src,blob,dev=make() if job==initial else revised()
    assert read('LampBench.swift')==src.encode() and read('device.py')==dev.encode()
    assert read('args.json')==sealed('args.json',prior)
    assert read('run.py')==(buildonly().encode() if poses==('first',) else sealed('run.py',prior))
    assert b'com.youbilliards.cuephys ' in read('after.txt') and b'lampcheck1212' not in read('after.txt')
    start,done=get('started'),get('done')
    assert start['pid']==done['pid']==json.loads(read('launch.json'))['result']['process']['processIdentifier']
    if poses==('third',):
        assert done['status']=='camera, view or thermal' and done['label']=='first'
        assert get('first-start')['time']>get('third')['time']
    else:assert done['status']=='complete'
    out=dict(job=job,seconds=done['time']-start['time'],os=start['os'],identity=json.loads(read('identity0.json')),payload=digest(blob))
    out['end']=done
    for label in poses:
        cfg,inv,scene,trial=[get(label+s)for s in ('-config','-inventory','-start','')]
        assert all(d['pid']==start['pid']for d in [cfg,inv,scene,trial])
        assert [cfg[k]for k in ('w','h','format','aa','hdr')]==[2360,1640,81,2,True]
        assert scene['recipe']=='liveReference' and len(scene['lights'])==2 and scene['balls']==16
        assert scene['source']==[inv['sha']]==[digest(codes()['N'].encode())] and 'bedWorld' in inv['geo']
        assert trial['slots'] and len(trial['samples'])==32*len(tags)
        rows=trial['samples']
        assert all(r['thermal']<2 for r in rows)
        seq=np.array([r['time'] for r in rows]).reshape(-1,4)
        assert (np.diff(seq[:,0])>0).all()
        image,union=frames(read,label,trial,tags)
        stats={tag:contrast(rows,i,tag)for i,tag in enumerate(tags)}
        limit=max(.05,2*np.median(np.abs(stats['N']['pairs'])))
        print(label,inv['visible'],'limit',round(limit*100,2),union,'battery',inv['battery'])
        for k,s in stats.items():
            s['speed']=bool(s['gain']>limit and min(s['order'])>0 and s['pcts'][1][1]<=s['pcts'][0][1])
            s['effect']=bool(image['Z' if k=='X' or (finish and k!='N') else k]['count']>0)
            print(k,' '.join('%.2f'%(v*100)for v in [s['gain'],*s['order'],s['first'],s['other'],s['late']]),s['win'],s['speed'],s['effect'],image[k]['count'],image[k]['peak'])
        print('Z',image['Z']['count'])
        out[label]=dict(cfg=cfg,inv=inv,scene=scene,timings=stats,limit=limit,coverage=image,union=union,
              thermal=sorted(set(r['thermal']for r in rows)),span=seq[-1,1]-seq[0,0],
              idleGapMs=np.percentile((seq[1:,0]-seq[:-1,1])*1000,[50,95,99,100]).tolist())
    return out
if __name__=='__main__':
    from remainder import initial
    (folder/('cloth.json' if sys.argv[1]==initial else 'other.json')).write_text(json.dumps(report(sys.argv[1]),indent=1,allow_nan=False)+'\n')
