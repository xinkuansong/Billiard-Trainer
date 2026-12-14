"""Reconstruct each full frozen frame. Probe programs never supply pixels for clean B-N."""
import hashlib,json,sys,zlib,re
from pathlib import Path
import numpy as np
if not __debug__:raise ValueError("assertions required")
stages={'original':'N','same':'N','candidate':'B','restore':'N','off':'M','paths':'M','final':'N'}
ids=range(57,65)
modes={'r21':'029ad2fb2a1e3866c1b30f747172a8bb9905183dd4d6d08cd34a8a92ffcc51c0',
       'r23':'896f7ba6348c18b5d8cd0f31737137829f7916bfc607b73dad99bb5c07296cb7'}
names={0:'unknown',1:'64',3:'fallback',5:'single',6:'8'}
def sha(raw):return hashlib.sha256(raw).hexdigest()
def read(file):return json.loads(file.read_bytes())

def image(folder,digest):
    assert re.fullmatch('[0-9a-f]{64}',digest)
    data=zlib.decompress((folder/(digest+'.deflate')).read_bytes(),-15)
    assert sha(data)==digest
    return np.frombuffer(data,'u1').reshape(2360,1640,4)

def verify_archive(folder):
    result=read(folder/'result.json')
    hashes=read(folder/'images.json')['hashes']
    assert hashes==result['hashes'] and set(hashes)=={f'{s}-{i}' for s in stages for i in ids}
    assert result['unique']==len(set(hashes.values()))
    for digest in set(hashes.values()):image(folder,digest)

def check(folder):
    root=folder.parent
    for k,h in read(root/'inputs.json').items():assert sha((root/k).read_bytes())==h
    x=read(root/'ResponseProbe.bin')
    motion=read(root/'motion.json')
    assert x['frames']==motion['frames'] and x['probes']==motion['probes'] and x['keys']==motion['keys']
    tags={k:sha(v.encode()) for k,v in x['shaders'].items()}
    assert tags['N']=='8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6'
    assert tags['B']==modes[x['mode']] and len(set(tags.values()))==3
    pid=read(root/'launch.json')['result']['process']['processIdentifier']
    def get(k):
        v=read(folder/(k+'.json'))
        assert v['pid']==pid and v['thermal'] in (0,1)
        return v
    assert get('done')['status']=='complete'
    entry=get('third-start')
    assert entry['balls']==16 and entry['recipe']=='liveReference' and entry['source']==[tags['N']]
    scene,images,result=[get(k) for k in ('scene21','images','result')]
    assert scene['sha']==tags['N'] and scene['mode']==x['mode'] and scene['source']==motion['source']['block.json']
    assert scene['lights']==x['rig'] and sorted(scene['keys'])==x['keys'] and scene['hdr']
    assert scene['battery']==1 and all(scene[k]==v for k,v in x['reference'].items())
    assert abs(scene['fov']-x['fov'])<.0001 and [scene[k] for k in ('w','h','format','samples')]==[1640,2360,81,4]
    assert result['hashes']==images['hashes'] and result['restored']==images['hashes']['original-57']
    assert len(result['hashes'])==56 and len(set(result['hashes'].values()))==result['unique']
    order=[x['keys'].index(k) for k in scene['keys']]
    bits=lambda v:np.asarray(v,'<u4').view('<f4')
    last=0
    expected=[(s,f) for s in stages for f in x['frames']]
    assert [f['id'] for f in x['frames']]==list(ids)
    for row,(s,f) in zip(images['frames'],expected,strict=True):
        i=f['id']
        assert (row['stage'],row['id'],row['surface'])==(s,i,tags[stages[s]])
        assert row['flag']=={'off':0,'paths':1}.get(s,-1) and row['thermal'] in (0,1)
        assert row['hash']==images['hashes'][f'{s}-{i}']
        if stages[s]=='N':assert row['hash']==images['hashes'][f'original-{i}']
        assert len(row['errors'])==2 and row['errors'][1]<1 and row['projection']==scene['projection']
        assert row['hidden'][:18]==[False]*18 and row['opacity'][:18]==[1]*18
        poses=[f['bits'][k] for k in x['keys']+['cueStick.rootNode','cueStickModel']]+[f['camera']]
        assert bits(row['nodes']).shape==(19,16) and abs(bits(row['nodes'])-bits(poses)).max()<5e-6
        assert len(row['slots'])==64 and abs(np.array(f['values'])[order].ravel()-row['slots']).max()<5e-6
        start,end,issued,done=row['time']
        assert last<=issued<=start<end<=done
        last=done
    return x,scene,images['hashes'],tags

def classify(off,on):
    # Reject ambiguous/tinted resolves. Require both the expected chroma and a large response to the switch.
    a=on[:,:,2::-1].astype('i2')
    maximum=a.max(2)
    high=maximum[:,:,None]-a<=40
    clear=np.all(high|(maximum[:,:,None]-a>=64),2)
    changed=abs(a-off[:,:,2::-1]).max(2)>32
    idx=np.sum(high*np.array([4,2,1],'u1'),axis=2,dtype='u1')
    idx[~(clear&changed&(maximum>=100)&np.isin(idx,[1,3,5,6]))]=0
    return idx

def counts(path):
    n=np.bincount(path.ravel(),minlength=7)
    return {v:int(n[k]) for k,v in names.items()}

def opposite(a,b):
    return np.any(((a>0)&(b<0))|((a<0)&(b>0)),axis=-1)

def patch_peak(mask):
    # Every sliding 8 by 8 window, including windows crossing tile boundaries.
    t=np.pad(mask,((1,0),(1,0))).cumsum(0,dtype='i4').cumsum(1,dtype='i4')
    return int((t[8:,8:]-t[:-8,8:]-t[8:,:-8]+t[:-8,:-8]).max())

def follow(x,y,d,prev,fr,prior):
    # Screen-space proxy around the projected ball, not an optical-flow claim.
    h,w=d.shape[:2]
    rows={}
    for k in ('cueBall','_10','_4','_5'):
        if k not in fr['pixels'] or k not in prior['pixels']:continue
        u,v=fr['pixels'][k]
        dx,dy=np.rint(np.subtract([u,v],prior['pixels'][k])).astype(int)
        keep=((x-u)**2+(y-v)**2<=160**2)&(x-dx>=0)&(x-dx<w)&(y-dy>=0)&(y-dy<h)
        a,b=x[keep],y[keep]
        old=prev[b-dy,a-dx]
        rows[k]=dict(shift=[int(dx),int(dy)],changed=len(a),repeated=int(np.any(old!=0,1).sum()),
                     flips=int(opposite(d[b,a],old).sum()))
    return rows

def probes(mode,ref,i,paths,d,perturb):
    rows={}
    def route(v):return 'fallback' if mode=='r21' and v=='single' else v
    for key,seq in ref.items():
        x,y=map(int,key[1:-1].split(','))
        p=seq[i-57]
        assert p['i']==i
        observed=names[int(paths[y,x])]
        expected=route(p['path'])
        possible=sorted(set(map(route,p['subpixelPaths'])))
        issue=None
        if observed=='unknown':issue='no clear marker'
        elif observed not in possible:
            issue='extra fallback' if observed=='fallback' else 'check accelerated path'
        rows[key]=dict(observed=observed,expected=expected,possible=possible,issue=issue,
            candidates=p['candidates'],filterMM=p['filterMM'],rgbA=d[y,x].tolist(),offMinusB=perturb[y,x].tolist(),
            nearby=counts(paths[y-1:y+2,x-1:x+2]),localPeak=int(abs(d[y-1:y+2,x-1:x+2]).max()))
    return rows

def analyze(x,fetch,out):
    prev=oldpath=last=run=prior=None
    stats=[]
    for fr in x['frames']:
        i=fr['id']
        a,b,off,on=[fetch(s,i) for s in ('original','candidate','off','paths')]
        assert a.shape==b.shape==off.shape==on.shape and a.shape[-1]==4
        paths=classify(off,on)
        # Full signed RGBA code values. Never subtract unsigned bytes.
        def diff(u,v):return (u.astype('i2')-v)[:,:,[2,1,0,3]]
        d=diff(b,a)
        perturb=diff(off,b)
        changed=np.any(d!=0,2)
        y,xs=np.nonzero(changed)
        dist=counts(paths)
        assigned=counts(paths[changed])
        markerDrift=np.any(perturb!=0,2)
        sites=probes(x['mode'],x['probes'],i,paths,d,perturb)
        if last is None:
            last=np.zeros_like(d,dtype='i1')
            run=np.zeros_like(paths)
        run=(run+1)*changed
        signs=np.sign(d).astype('i1')
        flips=opposite(last[y,xs],d[y,xs])
        last=np.where(signs,signs,last)
        record=dict(id=i,changed=len(y),peak=int(abs(d).max()),alpha=int(np.count_nonzero(d[:,:,3])),
            sumRGBA=d.sum((0,1)).tolist(),positive=(d>0).sum((0,1)).tolist(),negative=(d<0).sum((0,1)).tolist(),
            paths=dist,changedByPath=assigned,probes=sites,markerOffChanged=int(markerDrift.sum()),
            markerOffPeak=int(abs(perturb).max()),markerOffOverlap=int(markerDrift[changed].sum()),
            peak8x8=patch_peak(changed),longestRunSoFar=int(run.max()),flipsSinceLastNonzero=int(flips.sum()),
            strongUnclassified=int(((paths==0)&(abs(on.astype('i2')-off).max(2)>32)).sum()))
        record['withinPriorScreen']=record['peak']<=1 and record['alpha']==0 and len(y)<=changed.size//10000
        record['markerCoverage']=all(dist[n]>0 for n in ('8','64','fallback')) and ((dist['single']>0)==(x['mode']=='r23'))
        reversal=np.zeros_like(changed)
        if prev is not None:
            reversal[y,xs]=opposite(d[y,xs],prev[y,xs])
            shifted=(paths!=oldpath)&(paths!=0)&(oldpath!=0)
            record.update(temporalPeak=int(abs(d-prev).max()),sameXY=int((run>1).sum()),
                adjacentReversals=int(reversal.sum()),transitions=int(shifted.sum()),
                changedOnTransition=int(shifted[changed].sum()),reversedOnTransition=int(shifted[reversal].sum()),
                motionProxy=follow(xs,y,d,prev,fr,prior))
        # Lossless sparse RGBA, row-major coordinates. All unlisted residuals are exactly zero.
        np.savez_compressed(out/f'will-{i}.npz',xy=np.column_stack((xs,y)).astype('u2'),rgba=d[y,xs],
            flips=flips,adjacent=reversal[y,xs],path=paths,offMinusB=perturb[y,xs])
        prev,oldpath,prior=d,paths,fr
        stats.append(record)
    return dict(mode=x['mode'],frames=stats,strictZero=all(s['changed']==0 for s in stats),
        changed=sum(s['changed'] for s in stats),peak=max(s['peak'] for s in stats),
        withinPriorScreen=all(s['withinPriorScreen'] for s in stats),
        temporalPeak=max(s.get('temporalPeak',0) for s in stats),
        adjacentReversals=sum(s.get('adjacentReversals',0) for s in stats),
        longestRun=stats[-1]['longestRunSoFar'],markerCoverage=all(s['markerCoverage'] for s in stats),
        unresolved=sum(s['changedByPath']['unknown'] for s in stats),
        fallbackChanges=sum(s['changedByPath']['fallback'] for s in stats),
        markerOffOverlap=sum(s['markerOffOverlap'] for s in stats),
        probeIssues=[[s['id'],k,p['issue']] for s in stats for k,p in s['probes'].items() if p['issue']])

def reduce(folder,out):
    x,scene,hashes,tags=check(folder)
    def fetch(s,i):return image(folder,hashes[f'{s}-{i}'])
    report=analyze(x,fetch,out)
    report.update(programs=tags,scene=scene,hashes=hashes)
    (out/'sequence.json').write_text(json.dumps(report,indent=2,allow_nan=False)+'\n')
    print({k:v for k,v in report.items() if k not in ('frames','scene','hashes')})

if __name__=='__main__':
    folder=Path(sys.argv[1]).resolve()
    out=Path(sys.argv[2]) if len(sys.argv)>2 else folder.parent
    reduce(folder,out)
