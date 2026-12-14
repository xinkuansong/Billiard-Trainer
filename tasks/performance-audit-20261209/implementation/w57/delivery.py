"""Timestamp the main queue delay without attributing undocumented work to the CPU or GPU."""
from pathlib import Path
import sys,json
h=Path(__file__).resolve().parent
gate=Path(sys.argv[1]).name=='gate'
outDir=h/'gate' if gate else h
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import read,xml,group,val,fmt,sha
def analyze(t,source):
    d=t/'timing'
    timing=read(source); meta=read(d/'identity.json');data=read(d/'state.json')
    assert timing['identity']==sha(d/'identity.json') and timing['source']==sha(d/'state.json')
    def load(name):
        f=d/('metal-'+name+'.xml')
        assert sha(f)==meta[f.name]
        return list(xml(f))
    io=load('io-surface-access')
    gpu=group(load('gpu-intervals'),'cmdbuffer-id')
    sub=group(load('application-command-buffer-submissions'),'cmdbuffer-id')
    rows=[]
    for sample,run in zip(data['samples'],timing['runs'],strict=True):
        a,b=sample['inputs'][:2]
        base=run['origin']
        def ms(x):return round((x-a['arrival'])*1000,4)
        def ts(x):return round((x-base)/1e6,4)
        assert run["mode"]==sample["mode"] and abs(ms(b["arrival"])-run["arrivals"][1])<0.001
        root=[]
        for z in io:
            if val(z,'pid')!=data['pid'] or val(z,'access-type')!=1 or not 0<ts(val(z,'timestamp'))<100:continue
            k=val(z,'cmdbuffer-id')
            if not any(fmt(g,'event-label').startswith('RBLayer:root-layer ') for g in gpu[k]):continue
            assert len(sub[k])==1
            s=sub[k][0]
            start=val(s,'start')
            end=start+val(s,'duration')
            root.append(dict(cmd=k,thread=fmt(s,'thread'),start=ts(start),end=ts(end),duration=round((end-start)/1e6,4),
                gpuLast=ts(max(val(g,'start')+val(g,'duration')for g in gpu[k])),toCallback=round(ms(b['arrival'])-ts(end),4)))
        row=dict(mode=run['mode'],pid=data['pid'],firstEnd=ms(a['end']),secondSent=ms(b['sent']),secondReceived=ms(b['arrival']),
             secondHandled=round(ms(b['end'])-ms(b['arrival']),4),wait=round((b['arrival']-b['sent'])*1000,4),
             firstTableEnd=run['rows'][0].get('end'),roots=root)
        rows.append(row);print(row)
    return dict(input=sha(source),rows=rows)
t=Path(sys.argv[1])
out={case:analyze(path,outDir/name)for case,path,name in [('press',t,'timing.json')]}
(outDir/'delivery.json').write_text(json.dumps(out,indent=1,ensure_ascii=False)+'\n')
