"""Offline identity, timing and image verification. No compilation or device launches."""
from pathlib import Path
import hashlib,sys,json,re
from timing import measure,read,np
import make,model,window
here=Path(__file__).resolve().parent
if not __debug__:raise RuntimeError('requires assertions')
proof={}
def verify(label,uid,ok=True):
    p=Path('output/local-test-runs')/uid;ev=p/'evidence'
    meta=read(p/'run.json')
    assert meta['state']=='reclaimed' and (meta['exit_code']==0)==ok
    for k,h in meta['evidence_sha256'].items():assert hashlib.sha256((ev/k).read_bytes()).hexdigest()==h
    proof[label]=dict(id=uid,files=len(meta['evidence_sha256']),exit=meta['exit_code'])
    return ev
def save(name,data):(here/(name+'.json')).write_text(json.dumps(data,indent=2,allow_nan=False)+'\n')
old=verify('reference','06ebad01b5b54e38beae1e21538cded0')
pre=verify('validation','00b4d91654e642d7a3d04a4e41da4462',False)
assert 'No quiet window' in (pre/'command.log').read_text() and not list(pre.glob('*-time.json'))
ev=verify('dedicated','00ba55a52fb64fadb219d887cdfe7212')
for k in ['make.py','run.py','PLAN.md','packet.metal','edges.metal','resume.py']:
    assert (here/k).read_bytes()==(ev/k).read_bytes()
for p in pre.iterdir():
    if p.name not in ['command.log','cpu.json','images.json','private.json','transient.json']:assert p.read_bytes()==(ev/p.name).read_bytes()
assert 'validation enabled' in (ev/'validate.log').read_text().lower()
assert read(ev/'inputs.json')['native']=='f9c46e24eecbbb8d760d0a5b683d882fca669c660f6104105b31faeeb6e67a5a'
assert all(v<750 and n==0 for v,n in read(ev/'cpu.json')[-4:-1])
arms=make.variants((old/'f15.metal').read_text())
for a,s in arms.items():assert s==(ev/(a+'.metal')).read_text()
grid=Path('output/local-test-runs/e8456009243940769697f884824492dc')
stream=(grid/'evidence/grid.json').read_bytes()
assert hashlib.sha256(stream).hexdigest()==read(grid/'run.json')['evidence_sha256']['grid.json']
table=json.loads(stream)
assert all(t['different']==0 for t in table['audit'].values())
for width in (2,4):
    z=np.array(re.findall(r'(-?\d+\.\d+)f',make.rows(width)),dtype='f')
    assert len(z)==12
    for near,planes in [(False,z[8:]),(True,z[:8])]:
        cols=8 if near else 2
        pairs=[(float(np.float32(2.54)*np.float32((2*i+1)/cols-1)),float(k)) for i in range(cols) for k in planes]
        ref=table['coords'][8:] if near else table['coords'][:8]
        assert sorted(pairs)==sorted(map(tuple,ref))
        assert np.float32(6.45159980621338/(32 if near else 4))*len(pairs)==np.float32(12.90319961242676)
results={};images=read(ev/'images.json')
assert read(ev/'base-validate.json')['images']==read(ev/'base-time.json')['images']
assert read(pre/'images.json')['base']==images['base']
for k in ['base','turn','low','high','rack']:
    t=measure(ev,k);u=measure(ev,k,np.median)
    trace=read(ev/(k+'-time.json'));ref=read(old/(k+'-time.json'))
    assert trace['images']['W']==ref['images']['f15'] and trace['balls']==ref['balls'] and trace['device']==ref['device']
    assert set(trace['images'])==set(arms) and set(images[k])==set(arms)-{'W'}
    for key,v in images[k].items():
        assert v['over001']==0 and abs(np.max(abs(np.array(v['new'])-v['old']))-v['peak'])<1e-12
    t['medianSensitivity']={key:q['median'] for key,q in u['tests'].items()}
    results[k]=t
    print(k, 'P2 vs W/F, A vs T, B/G vs W', np.round([100*t['tests'][key]['median'] for key in ['P2-W','P2-F','A-T','B-W','G-W']],3))
save('dedicated',dict(stats=results,images=images))
save('theory',dict(model=model.evaluate(),window=window.study()))
verify('sceneInputError','e8bab5bbf13548d792fa92293e59456b',False)
scene=verify('scene','484f5f24b5cd4d46b3dc02b931942e45')
verify('railDriverError','a936a7b921804b8f9dc4ac736e5eccfd',False)
retest=verify('rail','ff070cd8086b47a9af3ec6a52a21fb67')
for k in ['scene.py','make.py','packet.metal','SCENE.md']:
    assert (here/k).read_bytes()==(scene/k).read_bytes()==(retest/k).read_bytes()
assert (here/'rail.py').read_bytes()==(retest/'rail.py').read_bytes()
assert 'validation enabled' in (scene/'validate.log').read_text().lower() and 'error:' not in (scene/'validate.log').read_text().lower()
w=(scene/'W30-W.surface').read_text()
assert w==(old/'W30-W.surface').read_text()
for k,source in [('W',w),('F',make.factor(w)),('P',make.packet(w,2))]:
    assert (scene/f'W30-{k}.surface').read_text()==source==(retest/f'W30-{k}.surface').read_text()
# Same registered test order and delta rules as the previous full scene.
s=(here.parent/'third/check.py').read_text()
exec(s[s.index('def compare'):s.index('for base,arms')])
out={}
prior=Path('output/local-test-runs/865c3d3ef0ab4c1dbf7489d0969c636d')
def case(base,k):
    d=read(base/(k+'-time.json'));hashes=d['hashes'];n=len(hashes['W'])
    assert len(d['frames'])==2*n
    o=dict(n=n,images={})
    for a in ['F','P']:
        rr=[row for row in d['frames'] if row['arm']==a]
        assert [row['frame'] for row in rr]==list(range(n))
        for row in rr:
            v=np.fromfile(base/f"{k}-{a}-{row['frame']}-time.delta",'<u4').reshape(-1,3)
            paired=v[:,1:].copy().view('u1').reshape(-1,2,4).astype(int)
            delta=abs(paired[:,0]-paired[:,1])
            assert row['diff']==dict(changedPixels=len(v),changedChannels=np.count_nonzero(delta),maximumChannelDifference=int(delta.max(initial=0)))
            assert (delta[:,3]==0).all()
        o['images'][a]=[max(row['diff'][m] for row in rr) for m in ['changedPixels','maximumChannelDifference']]
    oldFile=k+'-time.json'
    raw=(prior/'evidence'/oldFile).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==read(prior/'run.json')['evidence_sha256'][oldFile]
    archived=json.loads(raw)
    assert [v['input'] for v in archived['frames']]==[v['input'] for v in d['frames']]
    o['differentFromThird']=[i for i,(x,y) in enumerate(zip(hashes['W'],archived['hashes']['W'])) if x!=y]
    if (base/f'W30-{k}.json').is_file():
        rows=read(base/f'W30-{k}.json')['frames']
        assert [r['a'] for r in rows]==archived['hashes']['W']
        assert all(row['input']==rows[row['frame']]['input'] for row in d['frames'])
    if (base/(k+'-timing.json')).exists():
        times=read(base/(k+'-timing.json'));assert len(times)==24
        t=compare([[r for r in times if r['group']==j] for j in range(9)],hashes,'WFP')
        t['thermal']=sorted(set(r['thermal'] for r in times))
        o['timing']=t
        print(k,np.round(t['noise'],3),np.round([t[a]['benefit'][0] for a in ['WF','FP','WP']],2),np.round(t['FP']['byOrder'],2),np.round(t['W']+t['P'],3),o['images']['P'])
    return o
for k in 'yaw roll spread moving rail fade edge high cluster lift empty'.split():out[k]=case(scene,k)
assert sum(x['n'] for x in out.values())==77
out['repeat']=case(retest,'rail')
drift={}
for k,ids in [('yaw',[3,4,9,10]),('edge',[0]),('high',[0]),('rail',list(range(12)))]:
    trace=read(retest/(k+'-time.json'))['hashes']
    last=read(scene/(k+'-time.json'))['hashes']
    archive=read(prior/'evidence'/(k+'-time.json'))['hashes']
    drift[k]={a:dict(sameAsScene=[h==last[a][i] for h,i in zip(values,ids)]) for a,values in trace.items()}
    drift[k]['W']['sameAsThird']=[h==archive['W'][i] for h,i in zip(trace['W'],ids)]
    print(k,'same as main/third',[(key,sum(flags)) for key,flags in drift[k]['W'].items()])
assert all(all(d['sameAsScene']) for q in drift.values() for d in q.values())
assert sum(len(r['differentFromThird']) for k,r in out.items() if k!='repeat')==18
assert max(r['images']['P'][1] for r in out.values())==1
assert max(r['images']['P'][0] for r in out.values())==25
for name in ['W30-W.surface','plane.bin','fold.bin','response.bin','camera.bin','balls.bin','main.swift']:
    raw=(prior/'evidence'/name).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==read(prior/'run.json')['evidence_sha256'][name]
    if name=='main.swift':
        raw=raw.replace(b'["W","F","Q"',b'["W","F","P"').replace(b'["WW","WFQ","FQW","QWF","WW","FWQ","WQF","QFW","WW"]',b'["WW","WFP","FPW","PWF","WW","FWP","WPF","PFW","WW"]')
    assert raw==(scene/name).read_bytes()
save('scene',dict(results=out,drift=drift,proof=proof))
