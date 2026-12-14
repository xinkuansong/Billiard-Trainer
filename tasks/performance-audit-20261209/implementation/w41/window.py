"""Offline alignment of the native drag, display link, layer encoders, main samples, solves and camera (no app execution)."""
import sys,json,statistics
from pathlib import Path
from xml.etree import ElementTree as ET
from history import read,digest,cpu
home=Path(__file__).resolve().parent
out=home/'native'
stage,old=map(Path,sys.argv[1:])
o=read(out/'order.json')
c=read(out/'chain.json')
f=read(out/'T1.json')
assert o['run']==c['run']==f['run']
ev=Path((stage/'run.txt').read_text().strip())/'evidence/T1/motion.json'
assert digest(ev)==o['sha']
e=read(ev)['events']
def rows(n):return [x for x in e if x['k']==n]
def one(xs):
    x,=xs
    return x
def ms(t):return round((t-f['origin'])*1e3,6)
def n(r,k):return int(r[k].text)
def fmt(r,k):return r[k].get('fmt',r[k].text)
def cmd(r):return n(r,'cmdbuffer-id')
def dur(r):return n(r,'duration')/1e6
def xml(p):
    tree=ET.parse(p)
    ids={v.get('id'):v for v in tree.iter() if v.get('id')}
    fields=[x.text for x in tree.findall('./node/schema/col/mnemonic')]
    for row in tree.iter('row'):
        assert len(fields)==len(row)
        yield dict(zip(fields,[ids[v.get('ref')] if v.get('ref') else v for v in row]))
solves=[dict(gen=x['gen'],current=x['current'],**{k:ms(x[k]) for k in ['t','start','end','received']}) for x in rows('solve') if ms(x['t'])>=0]
ticks=rows('tick41')
issued=rows('issued')
assert issued[0]['target']==0 and len(ticks)==len(issued)
links=[dict(seq=i['seq'],stamp=ms(t['stamp']),tick=ms(t['t']),target=ms(t['target']),issue=ms(i['t'])) for i,t in zip(issued[1:],ticks)
       if t['target']==i['target'] and t['t']<=i['t']]
assert len(links)==len(issued)-1 and ticks[-1]['t']>issued[-1]['t']
print('links',links[:3])
def layers(path,chart,until):
    base=sum(chart['originBoundsMs'])/2
    pid=chart['pid']
    sha={}
    def tm(r):return round(int(next(iter(r.values())).text)/1e6-base,6)
    def table(name):
        p=path/(name+'.xml')
        sha[name]=digest(p)
        return [r for r in xml(p) if -1000<tm(r)<until+120]
    def main(r):return fmt(r,'thread').startswith('Main Thread') and fmt(r,'thread').endswith('pid: '+str(pid)+')')
    app=[r for r in table('metal-application-intervals') if main(r)]
    roots=sorted([r for r in app if 0<=tm(r)<until and fmt(r,'event-label').startswith('RBLayer (')],key=tm)
    io=[r for r in table('metal-io-surface-access') if n(r,'pid')==pid and n(r,'access-type')==1]
    comp=[r for r in table('metal-gpu-intervals') if fmt(r,'channel-name')=='Fragment' and fmt(r,'event-label').startswith('Read Surface: ') and ' -> Write Surface: ' in fmt(r,'event-label')]
    v=sorted(tm(r)for r in table('display-vsyncs-interval') if fmt(r,'display-name')=='Built-In Display 1')
    disp=sorted(tm(r) for r in table('display-surface-swap') if fmt(r,'display-name')=='Built-In Display')
    allrows=[]
    for r in roots:
        enc=one(s for s in app if cmd(s)==cmd(r) and fmt(s,'event-label').startswith('root-layer ('))
        write=one(s for s in io if cmd(s)==cmd(r))
        a=tm(r)
        b=round(a+dur(r),6)
        surf=n(write,'surface-id')
        prior=[tm(s)for s in io if n(s,'surface-id')==surf and tm(s)<a]
        consumers=[tm(s)for s in comp if str(surf) in fmt(s,'event-label').split(' ->')[0].split() and tm(s)<a]
        def prev(t):return max([s for s in t if s<b],default=None)
        def delta(t):return round(b-t,6) if t!=None else None
        allrows.append(dict(start=a,end=b,ms=dur(r),cmd=hex(cmd(r)),rootStart=tm(enc),rootMs=dur(enc),surface=surf,size=[n(write,'width'),n(write,'height')],
              write=tm(write),previousWrite=prev(prior),previousRead=prev(consumers),vsync=prev(v),sinceVsync=delta(prev(v)),swap=prev(disp),sinceSwap=delta(prev(disp))))
    delays=[r for r in allrows if r['ms']>1]
    print('pid',pid,'count',len(roots),'total',round(sum(r['ms']for r in allrows),3),'median',statistics.median(r['ms']for r in allrows),'long',len(delays))
    for r in delays[:18]:print(*(r[k]for k in ['start','end','ms','surface','previousWrite','previousRead','sinceVsync','sinceSwap']))
    return dict(pid=pid,until=until,run=chart['run'],sha=sha,layer=allrows)
cur=layers(stage,c,o['release'])
prior=layers(old,read(home.parent/'w39/system.json'),165)
peak=max(cur['layer'],key=lambda x:x['ms'])
print(peak)
origin=sum(c['originBoundsMs'])/2
samples=cpu(stage/'time-profile.xml',origin,c['pid'],0,160)
print('pre2',sum(x['group']=='flush' for x in samples['samples']if o['inputs'][0]['returned']<x['t']<o['inputs'][1]['enter']),sum(o['inputs'][0]['returned']<x['t']<o['inputs'][1]['enter']for x in samples['samples']))
loop=[]
for r in xml(stage/'runloop-events.xml'):
    t=round(n(r,'timestamp')/1e6-origin,6)
    if -3<t<135 and fmt(r,'thread').startswith('Main Thread') and fmt(r,'thread').endswith('pid: '+str(c['pid'])+')'):
        loop.append([t,*[fmt(r,k) for k in ['interval-identifier','interval-type','event-type']]])
waits=[(n(r,'start')/1e6-origin,dur(r)) for r in xml(stage/'ca-client-buffer-wait-interval.xml') if -10<n(r,'start')/1e6-origin<160 and 'thread' in r and fmt(r,'thread').startswith('Main Thread') and fmt(r,'thread').endswith('pid: '+str(c['pid'])+')')]
def overlap(s,t):return round(sum(max(0,min(t,r['end'])-max(s,r['start'])) for r in cur['layer']),6)
for k in solves:k.update(overlap=overlap(k['end'],k['received']))
tail=[]
for x in rows('submit'):
    if ms(x['start'])<o['inputs'][-1]['enter']:continue
    w=one(r for r in rows('will') if x['start']<=r['t']<=x['encoded'])
    tail.append(dict(seq=x['seq'],will=ms(w['t']),position=w['pose'][12:15]))
commits=[[ms(r['t']),ms(r['end'])] for r in rows('span')if r['name']=='cameraCommit' and ms(r['t'])>=o['inputs'][-1]['enter']]
res=dict(run=c['run'],links=links,unissuedLastTick=ms(ticks[-1]['t']),solve=solves,main=samples,loop=loop,caWait=waits,
         native=cur,script=prior,lastCommits=commits,tail=tail,input=rows('input')[-1]['pose'],after=o['after']['pose'])
(out/'window.json').write_text(json.dumps(res,indent=2,ensure_ascii=False)+'\n')
