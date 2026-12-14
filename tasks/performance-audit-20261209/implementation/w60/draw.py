"""Identify CPU work during the unexpected pre-submit gap, using the same XCUITest trace only."""
from pathlib import Path
import json,sys,collections
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import read,sha,xml,val,fmt,et
d=Path(sys.argv[1])
disp=read(d/'display.json')
r=read(d/'state.json')
assert disp['raw']==sha(d/'state.json') and disp['pid']==r['pid']
zero=r['events'][0]['t']
f=disp['frames'][0]
def rel(x):return round((x-zero)*1000,5)
def ms(t):return rel(t/1.e9-disp['offset'])
out=dict(pid=r['pid'],source=disp['raw'],thread=f['thread'],frame={k:rel(f[k]) for k in ('start','will','did','get','commit','gpuStart','gpuEnd')})
begin=rel(f['will']);end=rel(f['did'])
out['sources']={}
print(out['frame'])
for k in ['graphics-compiler-activity-intervals','metal-application-intervals','ca-client-buffer-wait-interval']:
    file=d/(k+'.xml')
    out['sources'][k]=sha(file)
    rows=[]
    for v in xml(file):
        a=ms(val(v,'start'));b=ms(val(v,'start')+val(v,'duration'))
        if b<begin or a>end:continue
        if 'thread'in v and str(r['pid']) not in fmt(v,'thread'):continue
        rows.append(dict(start=a,end=b,duration=round(b-a,4),**{key:fmt(v,key)for key in v if key in ('thread','process','compiler','program-type','event-type','event-label','cmdbuffer-id')}))
    out[k]=rows
    print(k,len(rows),sorted(rows,key=lambda v:-v['duration'])[:2])
source=d/'time-profile.xml'
out['sources'][source.name]=sha(source)
tree=et.parse(source)
idx={x.get('id'):x for x in tree.iter()if x.get('id')}
def at(x):return idx[x.get('ref')]if x.get('ref')else x
samples=[]
for row in tree.iter('row'):
    x=ms(int(at(row[0]).text))
    thread=at(row[1]).get('fmt')
    if not begin<=x<end or ('pid: '+str(r['pid'])) not in thread:continue
    stack=[at(k).get('name','?')for k in at(row[-1])]
    samples.append(dict(t=x,thread=thread,state=at(row[4]).get('fmt'),stack=stack))
out['samples']=samples
(d/'first-draw.json').write_text(json.dumps(out,indent=1))
for th,n in collections.Counter(z['thread']for z in samples).most_common(6):
    xs=[z for z in samples if z['thread']==th]
    print(th,n,xs[0]['t'],xs[-1]['t'],collections.Counter(z['state']for z in xs))
    print(collections.Counter(q for z in xs for q in set(z['stack'])).most_common(9))
    print(xs[n//2]['stack'][:7])
