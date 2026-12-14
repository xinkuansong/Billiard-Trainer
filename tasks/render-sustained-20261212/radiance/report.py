"""Read sealed jobs and compare whole-table frames without another render."""
import sys,itertools
from sources import here,Path,digest,variants,json,sealed
import numpy as np

def read(p):return json.loads(p.read_bytes())
def srgb(x):
    x=np.clip(x.astype(float),0.,1.)
    return np.rint(255*np.where(x<=.0031308,12.92*x,1.055*x**(1/2.4)-.055)).astype(int)
def analyze(job,route):
    p=Path('output/local-test-runs')/job
    meta=read(p/'run.json')
    assert meta['state']=='reclaimed'
    p=p/'evidence'
    for file,sha in meta['evidence_sha256'].items():assert digest((p/file).read_bytes())==sha
    for key,txt in variants(route).items():assert (p/f'{route}-{key}.surface').read_text()==txt
    data=read(p/(route+'.json'))
    assert data['stream']==digest((p/'slots.bin').read_bytes())
    x=np.frombuffer(sealed('frames.bin','b4b0306a832f46f3b9936c6bb6767dd4'),'<f4').reshape(24,16,4)
    y=np.fromfile(p/'slots.bin','<f4').reshape(x.shape)
    for h,slots in enumerate(([15,4,5,6,13],[15,13,14])):
        ix=slice(12*h,12*h+12)
        assert np.array_equal(y[ix,slots],x[ix,:len(slots)])
        assert not y[ix,list(set(range(16))-set(slots))].any()
    edits=np.load(p/(route+'-edits.npz'))
    rows=data['rows']
    loads=read(p/(route+'-cpu.json'))[-3:]
    assert len(rows)==192 and all(len(r['cpu'])==len(r['gpu'])==12 and r['thermal']<2 and min(r['gpu'])>0 for r in rows)
    assert all(v<750 and n==0 for v,n in loads)
    H=data['hashes']
    V=list(variants(route))
    out=dict(job=job,route=route,device=data['device'],reference=[H['W'+str(i)]for i in range(24)],
             restore={k:H[k+'restore']==H[k+'0']for k in V},loads=loads,arms={})
    print(route,out['restore'])
    for key in V[1:]:
        rec=out['arms'][key]=dict(frames=[])
        for i in range(24):
            e=edits[key+str(i)]
            assert np.all(np.diff(e[:,0].astype('i8'))>0) and np.all(e[:,0]<2360*1640)
            assert (len(e)==0)==(H[key+str(i)]==H['W'+str(i)])
            a,b=[e[:,col].copy().view('<f2').reshape(-1,4).astype(float) for col in (1,2)]
            assert np.isfinite(a).all() and np.isfinite(b).all()
            delta=b-a
            peak=np.max(abs(delta[:,:3]),axis=1)
            proxy=np.abs(srgb(a[:,:3])-srgb(b[:,:3])).max(1)
            if not i%12:prev=np.zeros_like(delta);idx=e[:,0]
            both,u,v=np.intersect1d(idx,e[:,0],assume_unique=True,return_indices=True)
            old=prev.copy();new=delta.copy()
            new[v]-=prev[u];old[u]=0
            temporal=max(np.abs(old).max(initial=0),np.abs(new).max(initial=0))
            prev=delta;idx=e[:,0]
            rec['frames'].append(dict(changed=len(e),rgb=int((peak>0).sum()),alpha=np.abs(delta[:,3]).max(initial=0),
                peak=peak.max(initial=0),gt001=int((peak>.001).sum()),temporal=temporal,proxy=int((proxy>0).sum()),
                codes=int(proxy.max(initial=0)),gt1=int((proxy>1).sum())))
        z=rec['frames']
        print(key,[(k,sum(t[k] for t in z) if k in ('changed','rgb','gt001','proxy','gt1') else max(t[k]for t in z)) for k in z[0]])
        for h,label in enumerate(['five','three']):
            ratios=[];noise=[];deltas=[];poses=[]
            for i in range(12):
                group=[r for r in rows if r['segment']==h and r['round']==i]
                ids=''.join(r['tag']for r in group)
                letters=list(itertools.permutations(V[1:]))[i//2]
                order='WW'+'W'.join(letters)+'W'
                assert ids==(order[::-1] if i%2 else order)
                j=ids.index(key)
                a=np.array([r['gpu']for r in group])
                means=a.mean(1)
                ratios.append(1-2*means[j]/(means[j-1]+means[j+1]))
                poses.append(1-2*a[j]/(a[j-1]+a[j+1]))
                noise.append(abs(1-(means[-1]/means[-2] if i%2 else means[1]/means[0])))
                deltas.append(.5*(a[j-1]+a[j+1])-a[j])
            def summary(field):
                return {k:np.percentile([t for r in rows if r['segment']==h and r['tag']==k for t in r[field]],[50,95]).tolist()for k in ['W',key]}
            leave=[np.median(np.delete(ratios,i)) for i in range(12)]
            rec[label]=dict(gain=np.median(ratios),wins=sum(int(v>0)for v in ratios),
                            direction=[np.median(ratios[i::2])for i in [0,1]],gpu=summary('gpu'),cpu=summary('cpu'),
                            threshold=max(.05,2*np.median(noise)),leave=[min(leave),max(leave)],
                            fasterFrames=int((np.array(deltas)>0).sum()),worstFrameMs=float(np.min(deltas)),
                            pairs=ratios,byPose=np.median(poses,axis=0).tolist(),drift=noise)
            t=rec[label]
            print(label,'gain,threshold,orders,leave',np.round(np.array([t['gain'],t['threshold'],*t['direction'],*t['leave']])*100,2),
                t['wins'],np.round([*t['gpu']['W'],*t['gpu'][key]],4))
    (here/(route+'.json')).write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
if __name__=='__main__':
    for route in sys.argv[2:] or ['W30','B3']:analyze(sys.argv[1],route)
