"""Check whether the second exchange was waiting for a page surface to finish writing."""
from pathlib import Path
import sys,json
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import xml,read,sha,group,fmt,val
def second(d):
    path=d/'pipeline.json'
    p=read(path)
    o=p['origin']
    r,f=p['rows'][1:3]
    def get(name):
        path=d/(name+'.xml')
        assert sha(path)==p['xml']['gesture/'+path.name]
        return list(xml(path))
    io=get('metal-io-surface-access')
    bycmd=group(io,'cmdbuffer-id')
    gpu=group(get('metal-gpu-intervals'),'cmdbuffer-id')
    complete=group(get('metal-command-buffer-completed'),'cmdbuffer-id')
    def start(z):return val(z,'start')
    def end(z):return start(z)+val(z,'duration')
    def rel(n):return round((n-o)/1e6,5)
    def frag(c):return [z for z in gpu[c] if fmt(z,'channel-name')=='Fragment']
    def union(pairs):
        boundary=-1
        n=0
        for a,b in sorted(pairs):
            n+=max(0,b-max(a,boundary))
            boundary=max(boundary,b)
        return round(n/1e6,5)
    c=r['composer']
    clist=r['commands']
    tx=[z for key in clist for z in frag(key)]
    third=frag(f['table'])
    first=min(start(z)for key in clist for z in gpu[key])
    roots=[]
    pid=read(d/'direct.json')['pid']
    for src in bycmd[c]:
        if val(src,'access-type')!=0:continue
        s=val(src,'surface-id')
        writes=[(val(z,'timestamp'),val(z,'cmdbuffer-id'))for z in io if val(z,'access-type')==1 and val(z,'surface-id')==s and val(z,'timestamp')<=val(src,'timestamp')]
        if not writes:continue
        _,writer=max(writes)
        if not any('RBLayer:root-layer' in fmt(z,'event-label')for z in gpu[writer]):continue
        assert any(val(z,'pid')==pid for z in bycmd[writer])
        rootRead=min(start(z)for z in frag(c) if 'Read Surface:'in fmt(z,'event-label')and str(s)in fmt(z,'event-label').split(' ->')[0].split())
        assert not any(val(z,'surface-id')==s and val(z,'access-type')==1 and val(src,'timestamp')<val(z,'timestamp')<rootRead for z in io)
        roots.append((s,writer,rootRead,max(val(z,'timestamp')for z in complete[writer])))
    s,w,t,done=set(roots).pop() if len(set(roots))==1 else (None,)*4
    assert s and done<first<t
    return dict(sha=sha(path),root=s,writer=w,rootReady=rel(done),rootRead=rel(t),firstComposite=rel(first),
        rootReadyBeforeCompositing=round((first-done)/1e6,5),tableDone=r['end'],tableRead=r['sampled'],
        fragmentCount=len(tx),fragmentUnion=union([(start(z),end(z))for z in tx]),
        thirdOverlap=union([(max(start(x),start(y)),min(end(x),end(y))) for x in tx for y in third if max(start(x),start(y))<min(end(x),end(y))]),
        complete=r['compComplete'],remaining=round(r['targetRefresh']-r['compComplete'],5),swap=r['swap'])
out={k:second(Path(sys.argv[1])/k/'gesture')for k in ('stills','feedback','core')}
(h/'second.json').write_text(json.dumps(out,indent=1)+'\n')
for k,v in out.items():print(k,*[str(x)for x in list(v.values())[1:]])
