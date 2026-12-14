"""Synthetic byte fixtures only. No scene, GPU, application build or device."""
from pathlib import Path
import json,tempfile,zlib
import numpy as np
import prepare as p
import reduce as r

def qualify(root):
    folder=root/'Lamps'
    folder.mkdir()
    files=p.generate('r23')
    for name,b in {**files,**p.extra()}.items():(root/name).write_bytes(b)
    (root/'inputs.json').write_text(json.dumps(p.manifest(files)))
    (root/'launch.json').write_text(json.dumps(dict(result=dict(process=dict(processIdentifier=1)))))
    x=json.loads(files['ResponseProbe.bin'])
    def put(name,**kw):
        (folder/(name+'.json')).write_text(json.dumps(dict(pid=1,thermal=0,**kw)))
    put('done',status='complete')
    tags={k:r.sha(v.encode()) for k,v in x['shaders'].items()}
    put('third-start',balls=16,recipe='liveReference',source=[tags['N']])
    put('scene21',sha=tags['N'],keys=x['keys'][::-1],lights=x['rig'],source=x['source'],mode=x['mode'],
        hdr=True,battery=1,fov=x['fov'],gpu='synthetic',w=1640,h=2360,**x['reference'])
    colors={'single':[255,0,255],'fallback':[255,255,0],'8':[0,255,255],'64':[255,0,0]}
    hashes={}
    records=[]
    for s,arm in r.stages.items():
        for f in x['frames']:
            i=f['id']
            a=np.full((2360,1640,4),40,dtype='u1')
            a[:,:,3]=255
            a[0,0,1]=i
            if s in ('candidate','off'):
                a[1320,444,1]=41 if i%2 else 39
                if i in (57,59):a[1320,445,2]=41 if i==57 else 39
                if i==60:a[1,0,3]=0
                if s=='off' and i==57:a[1320,444,1]=42
            if s=='paths':
                for n,c in enumerate(colors.values()):a[3,n,:3]=c
                for key,seq in x['probes'].items():
                    u,v=map(int,key[1:-1].split(','))
                    a[v,u,:3]=colors[seq[i-57]['path']]
                if i==60:a[1084,1201,:3]=colors['64']
            data=a.tobytes()
            digest=r.sha(data)
            path=folder/(digest+'.deflate')
            if not path.exists():
                z=zlib.compressobj(level=1,wbits=-15)
                path.write_bytes(z.compress(data)+z.flush())
            hashes[f'{s}-{i}']=digest
            t=len(records)*5+1
            records.append(dict(stage=s,id=i,surface=tags[arm],hash=digest,errors=[100,0],
                projection=x['reference']['projection'],thermal=0,hidden=[False]*19,opacity=[1]*19,
                nodes=[f['bits'][k] for k in x['keys']+['cueStick.rootNode','cueStickModel']]+[f['camera']],
                slots=sum(f['values'][::-1],[]),flag={'off':0,'paths':1}.get(s,-1),time=[t+1,t+2,t,t+3]))
    put('images',frames=records,hashes=hashes)
    put('result',hashes=hashes,restored=hashes['original-57'],unique=len(set(hashes.values())))
    r.verify_archive(folder)
    r.reduce(folder,root)
    report=r.read(root/'sequence.json')
    assert not report['strictZero'] and not report['withinPriorScreen']
    assert report['longestRun']==8 and report['adjacentReversals']==7 and report['peak']==255
    assert report['changed']==11 and report['frames'][0]['peak8x8']==2 and report['frames'][3]['alpha']==1
    assert report['frames'][2]['flipsSinceLastNonzero']==2 and report['frames'][1]['reversedOnTransition']==1
    assert report['markerOffOverlap']==1 and report['markerCoverage'] and report['unresolved']==3
    assert report['probeIssues']==[[60,'(1201, 1084)','check accelerated path']]
    with np.load(root/'will-58.npz') as diff:
        assert diff['rgba'].tolist()==[[0,-1,0,0]] and diff['xy'].tolist()==[[444,1320]]
    # Verify both the R21 no-single interpretation and ambiguous resolves on a small grid.
    branch={'(2, 2)':x['probes']['(1589, 1239)']}
    a=np.zeros((8,8,4),'u1')
    b=a.copy()
    b[2,2,:3]=colors['fallback']
    b[2,3,:3]=[255,200,0]
    q=r.classify(a,b)
    assert q[2,3]==0 and q[2,2]==3 and not r.probes('r21',branch,57,q,a,a)['(2, 2)']['issue']
    clean=r.analyze(dict(mode='r21',frames=x['frames'],probes={}),lambda tag,i:a,folder)
    assert clean['strictZero'] and not clean['markerCoverage']
    def reject(container,k,wrong):
        previous=container[k]
        container[k]=wrong
        put('images',frames=records,hashes=hashes)
        try:r.check(folder)
        except AssertionError:pass
        else:raise AssertionError(f'unchecked {k}')
        finally:container[k]=previous
    row=records[20]
    reject(row['slots'],3,0)
    reject(row['nodes'],17,[0]*16)
    reject(row['nodes'],18,[0]*16)
    reject(row['hidden'],16,True)
    reject(row,'surface',tags['N'])
    reject(row,'projection',[0]*16)
    reject(row,'errors',[0,100])
    reject(records[40],'flag',0)
    reject(records[10],'hash',hashes['candidate-59'])
    print('Synthetic 56-frame data, sparse reconstruction, signed flips, marker perturbation, missing paths and 9 invalid records checked.')

if __name__=='__main__':
    with tempfile.TemporaryDirectory(dir=p.here) as tmp:qualify(Path(tmp))
