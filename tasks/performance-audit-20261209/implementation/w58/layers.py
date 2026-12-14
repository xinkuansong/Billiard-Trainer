"""Link system compositor jobs by driver root ID AND interval ID. Check latest producer per non-table surface."""
from pathlib import Path
from collections import Counter
import sys,json
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import read,sha,group,xml,val,fmt
t=Path(sys.argv[1]);d=t/'timing'
old=t.name=='gate'
timing=(h.parent/'w57/gate' if old else h)/'timing.json'
p=read(timing)
ident=read(d/'identity.json')
assert p['identity']==sha(d/'identity.json') and p['source']==sha(d/'state.json')
meta={}
def load(name):
    f=d/('metal-'+name+'.xml')
    meta[f.name]=sha(f)
    if f.name in ident:assert meta[f.name]==ident[f.name]
    return list(xml(f))
access=load('io-surface-access')
io=group(access,'cmdbuffer-id')
writers=group([v for v in access if val(v,'access-type')==1],'surface-id')
gpu=group(load('gpu-intervals'),'cmdbuffer-id')
done=group(load('command-buffer-completed'),'cmdbuffer-id')
dep=group(load('object-dependency-chain-driver'),'root-id')
buffers=load('driver-intervals')
driver=group(buffers,'connection-UUID')
submitted=group(load('gpu-submission-to-command-buffer-id'),'cmdbuffer-id')
out=[]
for run in p['runs']:
    def rel(ts):return round((ts-run['origin'])/1e6,6)
    def pre(x):return val(x,'start')
    def post(x):return pre(x)+val(x,'duration')
    result=[]
    for f in run['rows'][:4]:
        if not f.get('appMatch'):
            result.append(dict(frame=f['k'],unconfirmed=True))
            continue
        counts=Counter();parts=[];layers={}
        for k in f['commands']:
            edge,=dep[k]
            begin=val(edge,'in-time');end=val(edge,'out-time')
            entry,=[v for v in driver[val(edge,'block-id')]if pre(v)==begin and post(v)==end and fmt(v,'event-type')=='Command Buffer']
            assert fmt(entry,'process')==f['owner'] and fmt(entry,'event-label').startswith('Compositor (com.apple.coreanimation.display.primary ')
            stages=[v for v in buffers if fmt(v,'thread')==fmt(entry,'thread') and fmt(v,'event-type')=='Command Encoder' and begin<=pre(v) and post(v)<=end]
            counts.update('compute'if fmt(v,'event-label').startswith('Compute Command')else fmt(v,'event-label')for v in stages)
            launch=min(val(z,'timestamp')for z in submitted[k])
            assert begin<=launch<=end
            parts.append(dict(command=k,driver=rel(begin),firstSubmission=rel(launch),driverEnd=rel(end),
                         firstGPU=rel(min(pre(v)for v in gpu[k])),encoders=len(stages)))
            for z in io[k]:
                s=val(z,'surface-id')
                if s in [f['plane'],f['output'],f['buffer']] or val(z,'access-type')!=0:continue
                reads=[pre(g) for g in gpu[k] if fmt(g,'channel-name')=='Fragment' and 'Read Surface:'in fmt(g,'event-label')
                       and str(s)in fmt(g,'event-label').split(' ->')[0].split()]
                if not reads:continue
                sampled=min(reads)
                x=dict(surface=s,size=[val(z,'width'),val(z,'height')],read=rel(sampled))
                candidates=[(val(v,'timestamp'),val(v,'cmdbuffer-id'))for v in writers[s]if val(v,'timestamp')<=val(z,'timestamp')]
                if candidates:
                    stamp,writer=max(candidates)
                    latest=max((val(v,'timestamp'),val(v,'cmdbuffer-id'))for v in writers[s]if val(v,'timestamp')<=sampled)
                    if latest==(stamp,writer) and all(val(i,'pid')==p['pid'] for i in io[writer]) and gpu[writer] and done[writer] and max(map(post,gpu[writer]))<=sampled:
                        x.update(writer=writer,written=rel(stamp),lastGPU=rel(max(map(post,gpu[writer]))),
                            completed=rel(max(val(u,'timestamp')for u in done[writer])))
                    else:x['ambiguous']=True
                if s in layers:assert x==layers[s]
                layers[s]=x
        first=min(parts,key=lambda x:x['firstGPU'])
        assert abs(f['firstComposite']-first['firstGPU'])<.00001
        row=dict(frame=f['k'],input=f['input'],passes=f['passes'],encoders=counts,parts=parts,
                 generation=f['generation'],genToDriver=round(first['driver']-f['generation'],6),
                 driverToSubmit=round(first['firstSubmission']-first['driver'],6),
                 submitToGPU=round(first['firstGPU']-first['firstSubmission'],6),
                 gpuToTable=round(f['sampled']-first['firstGPU'],6),
                 margin=f['margin'],miss=f['miss'],layers=sorted(layers.values(),key=lambda x:x['surface']))
        print(run['mode'],row['frame'],row['passes'],dict(counts),[row[k]for k in ('genToDriver','driverToSubmit','submitToGPU','gpuToTable')],[(x['surface'],x.get('writer'))for x in row['layers']])
        result.append(row)
    out.append(dict(mode=run['mode'],rows=result))
(h/('prior.json'if old else 'layers.json')).write_text(json.dumps(dict(pid=p['pid'],timing=sha(timing),source=meta,runs=out),indent=1)+'\n')
