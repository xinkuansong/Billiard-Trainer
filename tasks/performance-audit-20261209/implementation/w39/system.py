"""Join the single T1 Metal trace with app receipts and the display dependency chain."""
from pathlib import Path
import json,sys,xml.etree.ElementTree as ET
home=Path(__file__).resolve().parent
out=Path(sys.argv[1])
record=json.loads((home/'T1.json').read_text())
pid=record['status']['pid']
frames=record['frames']
schemas=[]
def parse(name):
    schemas.append(name)
    tree=ET.parse(out/(name+'.xml'))
    cache={e.get('id'):e for e in tree.iter() if e.get('id') is not None}
    def at(e):return cache[e.get('ref')] if 'ref' in e.attrib else e
    for n in tree.iter('node'):
        labels=[e.text for e in n.findall('./schema/col/mnemonic')]
        if not labels:continue
        for r in n.findall('./row'):
            yield dict(zip(labels,[at(q) for q in r]))
def val(r,k):return int(r[k].text)
def fmt(r,k):return r[k].get('fmt','')
marks=[r for r in parse('os-signpost') if r['name'].text=='WakeFrame' and fmt(r,'process').endswith(f'({pid})')]
assert len(marks)==len(frames)
bounds=[]
for m,f in zip(marks,frames):
    assert fmt(m,'message')=='seq '+str(f['seq'])
    bounds.append([val(m,'time')/1e6-t for t in f['mark'][::-1]])
lo,hi=max(z[0] for z in bounds),min(z[1] for z in bounds)
assert 0<=hi-lo<.01
base=(lo+hi)/2
def time(r,k='start'):return round(val(r,k)/1e6-base,6)
def end(r):return round(time(r)+val(r,'duration')/1e6,6)
def one(rows):
    r,=rows
    return r
def read(name):
    return [r for r in parse(name) if -1<time(r,next(iter(r)))<165]
sub=read('metal-application-command-buffer-submissions')
presents=read('ca-client-present-request')
io=read('metal-io-surface-access')
chains=read('metal-object-dependency-chain-display')
shown=read('displayed-surfaces-interval')
swaps=read('display-surface-swap')
queue=read('display-surface-queue')
dr=read('metal-driver-intervals')
events=read('metal-driver-event-intervals')
metal=read('metal-gpu-intervals')
states=read('gpu-performance-state-intervals')
handlers=read('ca-client-presented-handler')
waits=read('ca-client-buffer-wait-interval')
vsync=read('display-vsyncs-interval')
def span(q):return [time(q),end(q)]
def duration(q):return val(q,'duration')/1e6
answer=[]
for f in frames[:4]:
    label='Wake39-'+str(f['seq'])
    c=one(r for r in sub if '"'+label+'"' in fmt(r,'event-label'))
    cmd=val(c,'cmdbuffer-id')
    assert abs(end(c)-f['commit'])<.1
    req=one(r for r in presents if val(r,'cmdbuffer-id')==cmd)
    w=one(r for r in io if val(r,'cmdbuffer-id')==cmd and val(r,'access-type')==1)
    surf=val(w,'surface-id')
    assert surf==val(req,'surface-id') and val(w,'pid')==pid and (val(w,'width'),val(w,'height'))==(2360,1640)
    seg=val(w,'segment-id')
    d=one(r for r in chains if val(r,'root-id')==seg)
    display=one(r for r in shown if val(r,'connection-UUID')==val(d,'block-id') and val(d,'in-time')==val(r,'start'))
    dest=val(display,'surface-id')
    swap=one(r for r in swaps if val(r,'timestamp')==val(display,'start') and val(r,'surface-id')==dest)
    q=one(r for r in queue if val(r,'swap-id')==val(swap,'swap-id'))
    assert abs(time(swap,'timestamp')-time(q,'timestamp')-val(swap,'delay')/1e6)<.001
    assert any(val(v,'timestamp')==val(swap,'timestamp') for v in vsync)
    gpu=[r for r in metal if r['cmdbuffer-id'].text and val(r,'cmdbuffer-id')==cmd]
    assert abs(min(time(r) for r in gpu)-f['gpu'][0])<.01 and abs(max(end(r) for r in gpu)-f['gpu'][1])<.01
    fragment=[r for r in gpu if fmt(r,'channel-name')=='Fragment']
    # Separate actual GPU execution from when compositor dependencies were registered.
    comp=one(r for r in metal if fmt(r,'channel-name')=='Fragment' and fmt(r,'event-label').startswith('Read Surface: ') and
             str(surf) in fmt(r,'event-label').split(' ->')[0].split() and 'Write Surface: '+str(dest)+' ' in fmt(r,'event-label')
             and f['gpu'][1]-.01<=time(r)<time(display))
    driver=one(r for r in dr if fmt(r,'event-label').startswith(label+' ('))
    wire=[r for r in events if fmt(r,'thread')==fmt(driver,'thread') and time(driver)<=time(r) and end(r)<=end(driver) and fmt(r,'event-type')=='Wire Memory']
    wire.sort(key=time)
    assert all(end(a)<=time(b) for a,b in zip(wire,wire[1:]))
    matched=[time(r,'timestamp') for r in handlers if val(r,'drawable-id')==f['drawable']]
    if f['shown']:assert abs(time(display)-f['shown'])<.01
    answer.append(dict(seq=f['seq'],eye=f['eye'],appCommit=f['commit'],appShown=f['shown'],appCallback=f['callback'],handler=matched,
          command=hex(cmd),frame=val(c,'frame-number'),surface=surf,segment=seg,displayBlock=val(d,'block-id'),destination=dest,
          swap=hex(val(swap,'swap-id')),queue=time(q,'timestamp'),display=time(display),desired=time(swap,'desired-presentation-time'),
          compositor=span(comp),present=time(req,'timestamp'),driver=span(driver),wireCount=len(wire),wireMs=round(sum(map(duration,wire)),6),
          gpu=f['gpu'],fragments=[span(r) for r in fragment],fragmentMs=round(sum(map(duration,fragment)),6)))
for f in answer:print(f)
res=dict(run=record['run'],pid=pid,schemas=schemas,alignedMarkers=len(marks),originBoundsMs=[lo,hi],frames=answer,
         gpuStates=[[*span(r),fmt(r,'gpu-performance-state')] for r in states],waiting=[span(r) for r in waits if duration(r)>1])
(home/'system.json').write_text(json.dumps(res,indent=2))
