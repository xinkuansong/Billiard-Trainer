"""Read the W37 diagnostic with the W36 definitions. Run from the project root."""
from pathlib import Path
from collections import Counter
import hashlib,sys,json,math
work=Path(__file__).resolve().parent
w36=work.parent/'w36'
sys.path.insert(0,str(w36))
import analyze,history
from report import equal
def load(path):
    return json.loads(path.read_text())
def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def framePairs(events):
    # SceneKit asks the layer for the prepared drawable after willRender. Its
    # actual acquisition can now precede willRender. Never infer a missing handoff.
    wills=sorted((r for r in events if r['k']=='will'),key=lambda r:r['t'])
    gets=sorted((r for r in events if r['k']=='get'),key=lambda r:r['consume'])
    on={r['j']:r['t'] for r in events if r['k']=='on'}
    assert len(on)==sum(r['k']=='on' for r in events)
    assert len(wills)==len(gets)>0,(len(wills),len(gets))
    assert len(set(r['j'] for r in gets))==len(gets)
    rows=[]
    prev=-math.inf
    for w,g,n in zip(wills,gets,wills[1:]+[{'t':math.inf}]):
        assert prev<=g['t'] and w['t']<=g['consume']<n['t'],(prev,g,w,n)
        if g['prepared']:assert g['t']<=g['end']<=w['t']
        else:assert g['t']==g['consume']<=g['end']
        prev=max(g['end'],g['consume'])
        assert not w['custom'] and not g['custom']
        rows.append((w,g,on.get(g['j'],0.0)))
    return rows
def run(root,arm):
    rows=load(root/arm/'motion.json')['events']
    base=load(w36/'summary.json')['results']
    manifest=load(root/'before.json')
    o=dict(arm=arm,directory=str(root),sha={k:digest(root/k) for k in
      ['before.json','args.json','identity0.json','run.py','probe.py','LampMotion.swift','device.py',arm+'/motion.json',arm+'/done.json',arm+'/config.json',arm+'/rig.json']})
    o['events']=dict(Counter(r['k'] for r in rows))
    o['consumed']=dict(Counter(str(r['prepared']) for r in rows if r['k']=='get'))
    o['compare']={}
    analysis=analyze.frames
    try:
        analyze.frames=framePairs
        g=analyze.analyze(root,arm)
    finally:
        analyze.frames=analysis
    pipe=framePairs(rows)
    for n,m in enumerate(g['modes']):
        start=m['origin']
        end=next(r['t'] for r in rows if r['k']=='release' and r['n']==n)
        active=[(u,v,t) for u,v,t in pipe if start<=u['t']<end]
        ms=lambda t:round((t-start)*1000,4)
        m['head']=[dict(will=ms(u['t']),start=ms(v['t']),ready=ms(v['end']),take=ms(v['consume']),on=ms(t) if t>0 else None,early=v['prepared'],j=v['j']) for u,v,t in active[:4]]
        m['earlyCount']=sum(v['prepared'] for u,v,t in active)
        m['mainGet']=sum(v['main'] for u,v,t in active)
        m['formats']=sorted(set((v['w'],v['h'],v['format']) for u,v,t in active))
        m['endToConsume']=history.nums([1000*(v['consume']-v['end']) for u,v,t in active if v['prepared']])
        m['waitGross']={name:round(m['inNudge'][name]['total']-m['inNudge'][name]['cpu'],4) for name in ['sight','cameraCommit']}
        # W36 names this signed difference willToGet. Here it is generally negative.
        for xx in m['samples']:xx['willToGetSigned']=xx.pop('willToGet')
        m['stats']['willToGetSigned']=m['stats'].pop('willToGet')
    for old in ('B2','C3'):
        item=base[old]
        src=Path(item['raw'])
        assert digest(src/'motion.json')==item['sha256']
        assert digest(src.parent/'before.json')==item['identity']
        prior=load(src.parent/'before.json')
        diff=[p for p in manifest.keys()|prior.keys() if p.startswith(('CuePhys/','CuePhys.xcodeproj/','Packages/')) and manifest.get(p)!=prior.get(p)]
        raw=load(src/'motion.json')['events']
        comp=[]
        for n,a in enumerate(item['modes']):
            x=[r for r in raw if r['k']=='input' and r['n']==n]
            c=equal(dict(a,aims=[r['aim'] for r in x],poses=[r['pose'] for r in x]),g['modes'][n])
            c['changesBefore']=[k for k in sorted(set(a['before'])|set(g['modes'][n]['before'])) if k not in ('t','mem','candidate','pose') and a['before'].get(k)!=g['modes'][n]['before'].get(k)]
            comp.append(c)
        o['compare'][old]=dict(changed=diff,sha=item['sha256'],pair=comp)
    for m in g['modes']:
        del m['poses'],m['aims']
    o['result']=g
    print('mode hits and wait',[(m['earlyCount'],m['active']['will'],m['waitGross']) for m in g['modes']])
    (work/(arm+'.json')).write_text(json.dumps(o,ensure_ascii=False,indent=1))
if __name__=='__main__':run(Path(sys.argv[1]),sys.argv[2])
