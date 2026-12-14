"""Correlate libraries, rendered frames and shader records without assuming program identity."""
from callbacks import prior,h,ms,sha,read
import sys,json
from pathlib import Path
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import fmt,val,xml
t=Path(sys.argv[1])
out={}
summary=read(h/'compiler.json')
for name,d in [('59 native',prior/'baseline/timing'),('59 cached',prior/'cached/timing'),('59 fixed',prior/'matched'),('60 fixed',t/'matched'),('60 combined',t/'cached/timing'),('60 wake',t/'baseline/timing')]:
    r=read(d/'state.json');p=read(d/'display.json')
    assert p['raw']==sha(d/'state.json')==summary[name]['state'] and p['pid']==r['pid']
    real='events' in r
    origin=r['events'][0]['t'] if real else r['samples'][0]['inputs'][0]['planned']
    start=r.get('request')
    path=d/'metal-shader-profiler-shader-list.xml'
    rows=[v for v in xml(path) if fmt(v,'process').endswith('('+str(r['pid'])+')')]
    def at(v):return ms(val(v,'timestamp')/1e9-p['offset'],origin)
    events=summary[name]['samples'][0]['longLibraries']
    prep=r['prep']
    frames={v['id']-1:v for v in prep if v['event']=='did'}
    slots=[]
    tags={}
    for v in prep:
        if v['event']!='will' or v['id'] not in frames:continue
        x=ms(v['time'],origin)
        if x<(-3500 if not real else ms(start,origin)):continue
        slots.append([x,ms(frames[v['id']]['time'],origin)])
        tags[x]=v['id']
    fr=summary[name]['samples'][0]
    windows=[]
    for e in events:
        a=e['at'];b=a+e['duration']
        if a<(-3500 if not real else ms(start,origin)) or a>250 or e['duration']<30:continue
        frame=next((f for f in slots+[[fr['firstWill'],fr['firstDid']]] if f[0]<=a<b<=f[1]),None)
        shaders=[dict(time=at(v),name=fmt(v,'name'),pcSpan=val(v,'pc-end')-val(v,'pc-start')) for v in rows if a<=at(v)<=b+6]
        windows.append(dict(start=a,afterRequest=round(a-ms(start,origin),4) if start else None,duration=e['duration'],frame=frame,prepId=tags.get(frame[0]) if frame else None,shaders=shaders))
    out[name]=dict(pid=r['pid'],shaderSource=sha(path),fromRequest=ms(origin,start) if start else None,largeEvents=windows)
    print(name,windows)
(h/'transition.json').write_text(json.dumps(out,indent=1)+'\n')
