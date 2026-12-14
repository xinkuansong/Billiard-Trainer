"""Follow IDs to the latest actual producer before a system sample, not just a recycled ID."""
from pathlib import Path
from collections import Counter
import sys,json
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import read,xml,sha,group,val,fmt
def inspect(d):
    p=read(d/'pipeline.json')
    origin=p['origin']
    pid=read(d/'direct.json')['pid']
    assert sha(d/'direct.json')==p['source']
    def table(name):
        path=d/('metal-'+name+'.xml')
        assert sha(path)==p['xml']['gesture/'+path.name]
        return list(xml(path))
    def t(x):return round((x-origin)/1e6,5)
    io=table('io-surface-access')
    cmds=group(io,'cmdbuffer-id')
    gpu=group(table('gpu-intervals'),'cmdbuffer-id')
    done=group(table('command-buffer-completed'),'cmdbuffer-id')
    writes=group([z for z in io if val(z,'access-type')==1],'surface-id')
    results=[]
    for row in p['rows']:
        frag=[z for cmd in row['commands'] for z in gpu[cmd] if fmt(z,'channel-name')=='Fragment']
        assert len(frag)==row['passes']
        items={}
        for cmd in row['commands']:
            for z in cmds[cmd]:
                s=val(z,'surface-id')
                if val(z,'access-type')!=0 or s in (row['plane'],row['buffer']):continue
                sampled=[val(g,'start') for g in gpu[cmd] if fmt(g,'channel-name')=='Fragment'
                         and 'Read Surface:' in fmt(g,'event-label') and str(s)in fmt(g,'event-label').split(' ->')[0].split()]
                assert len(sampled)==1
                readAt=sampled[0]
                prev=[(val(v,'timestamp'),val(v,'cmdbuffer-id'))for v in writes[s]if val(v,'timestamp')<=val(z,'timestamp')]
                info=dict(surface=s,size=[val(z,'width'),val(z,'height')],read=t(readAt))
                if prev:
                    stamp,writer=max(prev)
                    newer=[val(v,'cmdbuffer-id')for v in writes[s] if stamp<val(v,'timestamp')<readAt]
                    if newer:
                        assert row['k']>4
                        items[s]=dict(info,ambiguous=[writer,*newer])
                        continue
                    assert all(val(v,'pid')==pid for v in cmds[writer])
                    tag={fmt(g,'event-label').split()[0] for g in gpu[writer] if fmt(g,'channel-name') in ('Fragment','Compute') and 'RBLayer' in fmt(g,'event-label')}
                    assert len(tag)==1,(s,writer,tag)
                    finish=max(val(v,'timestamp') for v in done[writer])
                    last=max(val(g,'start')+val(g,'duration')for g in gpu[writer])
                    assert last<=readAt,(row['k'],s,writer,t(last),t(readAt))
                    assert row['k']!=2 or finish<=readAt
                    info.update(writer=writer,tag=tag.pop(),written=t(stamp),gpuEnd=t(last),completed=t(finish),completionBeforeRead=finish<=readAt)
                items[s]=info
        layers=sorted(items.values(),key=lambda x:x['size'],reverse=True)
        results.append(dict(k=row['k'],passes=row['passes'],miss=row['miss'],planes=layers))
    def key(r):return '+'.join(str(x['size'][0]) for x in r['planes'])
    counts=Counter((key(z),z['passes'])for z in results)
    return dict(source=sha(d/'pipeline.json'),pid=pid,groups=[dict(widths=k,passes=n,frames=c)for (k,n),c in counts.items()],
        unresolved=sum('writer'not in v for z in results for v in z['planes']),rows=results)
out={}
for name in ('stills','feedback','core'):
    a=out[name]=inspect(Path(sys.argv[1])/name/'gesture')
    print(name,a['unresolved'],a['groups'])
    for r in a['rows'][:4]:
        print(r['k'],[(v['surface'],v.get('writer'),v.get('completed'))for v in r['planes']])
(h/'surfaces.json').write_text(json.dumps(out,indent=1)+'\n')
