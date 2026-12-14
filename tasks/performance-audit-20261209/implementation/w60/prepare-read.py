"""Test what a successful prepare actually did, isolating the new result from the W60 baseline."""
from callbacks import h,old,read,sha,ms
import json,sys
from pathlib import Path
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import xml,fmt,val
t=Path(sys.argv[1]).resolve()
assert t.name=='prepare' and t.parent.name=='performance-daily-wave60-20261214'
d=t/'baseline'
p=d/'timing'
raw=read(d/'state.json')
assert not raw['cached'] and raw['native'] and not raw['direct']
assert raw['status']=='gesture' and raw['wake60'][-1]['delayed']
sys.argv[1]=str(d)
body=(h/'compare_pan.py').read_text().replace("(h/(m+'-gesture.json'))","(d/'gesture.json')").replace("(h/(m+'-display.json'))","(d/'display.json')")
assert "(h/(" not in body
ns=dict(__file__=str(h/'compare_pan.py'))
if not (d/'display.json').exists():
    exec(compile(body,str(h/'compare_pan.py'),'exec'),ns)
a=read(d/'gesture.json')
z=raw['events'][0]['t']
r={key:raw.get(key)for key in ('pid','resources','prepareSuccess','environment','end','wake60')}
r['source']=sha(d/'state.json')
r['milestones']={key:ms(raw[key],z) for key in ('entry','start3D','resourceStart','prepareStart','prepareReturn','prepareDone','request','idle','armed','received')if key in raw}
if 'prepareReturn'in raw:
    r['mainMS']=ms(raw['prepareReturn'],raw['resourceStart'])
    if 'prepareDone'in raw:r['apiToDone']=ms(raw['prepareDone'],raw['prepareStart'])
r['business']={k:a[k]for k in ('accepted','lastKept','lastShown','rest','firstPerson','released','solved','sameStartState','sameAngleSequence','firstWakeAfterPan')}
r['inputs']=a['inputs'][:2]
e=read(d/'display.json')
r['display']={k:e[k]for k in ['systemFirst','dualFirst','conflicts','noApp','joined','over25','directions','dualDirections','steadyLag','releaseToFinal']}
v=read(p/'display.json')
assert v['raw']==sha(p/'state.json') and v['pid']==raw['pid']==e['pid']
x=[u for u in raw['events']if u['type']=='aim']
r['unresolved']=[f['idx'] for f in v['frames'] if f['will']<=raw['release'] and f.get('possible')!=1]
r['firstFrames']=[]
for f in v['frames'][:3]:
    r['firstFrames'].append(dict(model=[i for i,j in enumerate(x,1)if j['pose']==f['m']],
        presentedPosition=[i for i,j in enumerate(x,1)if j['pose'][12:15]==f['p'][12:15]],
        possible=f.get('possible'),receipt=f.get('receipt'),
        **{k:(ms(f[k],z) if f.get(k) is not None else None) for k in ['will','did','commit','gpuStart','gpuEnd','system']}))
def pid(row):return fmt(row,'process').endswith('('+str(raw['pid'])+')')
def at(row,k):return ms(val(row,k)/1e9-v['offset'],z)
def records(name):
    path=p/(name+'.xml')
    r[name]=sha(path)
    return [u for u in xml(path) if pid(u)]
r['compiler']=[dict(start=at(u,'start'),duration=round(val(u,'duration')/1e6,4),activity=fmt(u,'program-type').split(' (')[0])
    for u in records('graphics-compiler-activity-intervals') if r['milestones'].get('resourceStart',r['milestones']['request'])-100<at(u,'start')<220]
r['shaders']=[dict(start=at(u,'timestamp'),name=fmt(u,'name'),pcSpan=val(u,'pc-end')-val(u,'pc-start')) for u in records('metal-shader-profiler-shader-list')
              if 'commonprofile' in fmt(u,'name') and r['milestones'].get('resourceStart',r['milestones']['request'])-100<at(u,'timestamp')<220]
b={u['id']-1:u for u in raw['prep']if u['event']=='did'}
r['switchFrames']=[dict(start=ms(u['time'],raw['request']),elapsed=ms(b[u['id']]['time'],u['time']))for u in raw['prep']
                   if u['event']=='will' and u['id']in b and raw['request']<=u['time']<raw['idle']]
(h/'prepare.json').write_text(json.dumps(r,indent=1)+'\n')
