"""First target misses. Read W54 screenshot captures only, including the driver and power-state tracks."""
from pathlib import Path
import json,sys,statistics,collections,re,struct,math
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import read,sha,xml,val,fmt,group
def interval_union(w):
    end=-float('inf')
    n=0
    for a,b in sorted(w):
        n+=max(0,b-max(a,end))
        end=max(b,end)
    return n
def check(d):
    hashes={}
    def fetch(f):
        p=d/f
        hashes[f]=sha(p)
        return p
    def load(n):return list(xml(fetch(n+'.xml')))
    link=read(fetch('pipeline.json'))
    trace=read(fetch('direct.json'))
    assert hashes['direct.json']==link['source']
    start=link['origin']
    def ms(t):return round((t-start)/1e6,5)
    def a(z):return val(z,'start')
    def b(z):return a(z)+val(z,'duration')
    def bounds(z):return [ms(a(z)),ms(b(z))]
    def trimmed(rows,left,right):
        return [(max(left,a(t)),min(right,b(t)))for t in rows if a(t)<right and b(t)>left]
    def duration(w):return round(interval_union(w)/1e6,5)
    perf=load('gpu-performance-state-intervals')
    assert fmt(load('gpu-performance-state-info')[0],'consistent-state-enabled')=='No'
    idle=[z for z in load('metal-gpu-state-intervals')if fmt(z,'state')=='Idle']
    gpu=group(load('metal-gpu-intervals'),'cmdbuffer-id')
    submitted=group(load('metal-application-command-buffer-submissions'),'cmdbuffer-id')
    drivers=load('metal-driver-intervals')
    events=load('metal-driver-event-intervals')
    rows=[]
    for frame in link['rows']:
        key=frame['table']
        sub,=submitted[key]
        unit=gpu[key]
        assert all(fmt(z,'process')==fmt(sub,'process')for z in unit)
        left=min(map(a,unit));right=max(map(b,unit))
        assert abs(ms(right)-frame['end'])<.001 and abs(ms(b(sub))-frame['submit'])<.001
        frag=[z for z in unit if fmt(z,'channel-name')=='Fragment']
        main=[z for z in frag if ':Render Command 0 ' in fmt(z,'event-label')]
        assert main
        states={s:duration(trimmed([x for x in perf if fmt(x,'gpu-performance-state')==s],left,right))for s in ('Minimum','Medium','Maximum')}
        row=dict(k=frame['k'],cmd=key,submit=ms(b(sub)),gpuStart=ms(left),gpuEnd=ms(right),
            submitToGPU=round((left-b(sub))/1e6,5),idle=duration(trimmed(idle,b(sub),left)),
            span=round((right-left)/1e6,5),fragmentFirst=ms(min(map(a,frag))),mainFragment=duration(trimmed(main,left,right)),states=states)
        if frame['k']<=3:
            label=re.search('"([^"]+)"',fmt(sub,'event-label')).group(1)
            # Names get reused. Match submission and process with a unique driver start before the first GPU interval.
            drv,=[z for z in drivers if fmt(z,'event-type')=='Command Buffer' and fmt(z,'event-label').startswith(label+' (')
                and fmt(z,'process')==fmt(sub,'process') and b(sub)<=a(z)<=left and b(z)<=right]
            def contained(v):return [z for z in v if fmt(z,'thread')==fmt(drv,'thread')and a(drv)<=a(z)and b(z)<=b(drv)]
            enc,=[z for z in contained(drivers) if fmt(z,'event-label')=='Render Command 0']
            wire=[z for z in contained(events) if fmt(z,'event-type')=='Wire Memory']
            row.update(driver=bounds(drv),draw0=bounds(enc),wireCount=len(wire),wire=duration(trimmed(wire,a(drv),b(drv))),
                       wireIdle=duration([(max(a(v),a(u)),min(b(v),b(u)))for v in wire for u in idle if b(v)>a(u)and b(u)>a(v)]),
                       target=frame['targetRefresh'],compEnd=frame['compEnd'],swap=frame['swap'])
        rows.append(row)
    steady=[z for z in rows if z['k']in link['steady']]
    stats={n:round(statistics.median(z[n] for z in steady),5)for n in ['submitToGPU','idle','mainFragment','span']}
    stats['n']=len(steady)
    stats['allMax']=sum(abs(z['states']['Maximum']-z['span'])<.0001 for z in steady)
    perfWindows=[[fmt(z,'gpu-performance-state'),*bounds(z)]for z in perf if b(z)>start and ms(a(z))<100]
    x,_,z=[struct.unpack('f',struct.pack('I',n))[0] for n in trace['after']['aim']]
    return dict(hashes=hashes,first=rows[:3],steady=stats,performance=perfWindows,finalDegrees=math.degrees(math.atan2(z,x)))
out={k:check(Path(sys.argv[1])/k/'gesture')for k in ('stills','core')}
(h/'startup.json').write_text(json.dumps(out,indent=1)+'\n')
for k,v in out.items():
    print(k,v['steady'],v['first'][0],v['finalDegrees'])
    for r in v['first'][1:]:print(r['driver'],r['draw0'],r['wireCount'],r['fragmentFirst'],round(r['fragmentFirst']-r['gpuStart'],3))
