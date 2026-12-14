"""Synthetic boundaries only, no iOS app or native replay."""
from ledger import join,windows
import copy
def trajectory(n):return [0]*12+[n,2,3,1]
def draw(i,at,t,n,j,thread):
    return [
        dict(event='get',start=at,time=at+.004,end=at+.0041,width=1640,height=2360,drawable=i%2,thread=thread,id=i),
        dict(event='will',start=at+.005,end=at+.0051,p=trajectory(n),m=trajectory(j),thread=4),
        dict(event='did',start=at+.006,end=at+.0061,p=trajectory(n),m=trajectory(j),thread=4),
        dict(event='gpu74',issued=at-.001,entered=at-.0009,depthAtEnter=1,encode=at+.0048,
            beforePresent=at+.008,gpuStart=at+.01,gpuEnd=at+.02,callback=at+.021,completed=True,drawable=i%2),
        dict(event='shown',time=t,cb=t+.003,id=i)]
tape=[]
for args in [(1,1,1.04,1,1,8),(2,1.03,0,2,2,8),(3,1.27,1.32,15,16,8),
             (4,1.31,1.35,15,15,8),(5,1.33,1.37,18,18,8),(6,2.4,2.46,79,79,8)]:
    tape.extend(draw(*args))
z=[dict(arrival=1+(i-1)/60,end=1+(i-1)/60+.002,planned=1+(i-1)/60-.0001,pose=trajectory(i),index=i)for i in range(1,80)]
frames=join(tape)
result=windows(frames,z,2.34)
assert result['will']['directions']==[18] and result['shown']['directions']==[15,18]
assert result['all']['directions']==[1,15,18] and frames[-1]['direction']==79
assert frames[1]['display']==0 and not frames[2]['strict'] and frames[3]['strictNew'] and not frames[3]['new']
for index,key,bad in [(3,'completed',False),(3,'drawable',700),(4,'time',.5),(9,'id',1),(2,'thread',5),(11,'p',trajectory(20))]:
    data=copy.deepcopy(tape)
    data[index][key]=bad
    try: windows(join(data),z,2.34)
    except AssertionError:continue
    raise AssertionError((index,key))
print('synthetic association and split windows OK')

# Exercise the complete reducer with a synthetic timing tape, preserving existing
# schema/aim fields. Never store synthetic rows alongside real observations.
from ledger import candidate,read,h
import tempfile,json
from pathlib import Path
ref=h.parents[3]/'output/performance-daily-wave71-20261214/device/B1'
s=read(ref/'state.json')
s.update(direct74='DirectTableView',hdr74=True,format74=81,intervals74=[dict(name='dummy',start=1,end=2)])
s['events71']=[u for e in s['events71'] for u in ([e,dict(e,stage=e['stage']+'End')] if e['stage'] in ['route','apply'] else [e])]
a=s['steps'][0]['arrival'];end=s['steps'][-1]['end']
rows=[]
for n,t in [(1,a+.055),(6,a+.2),(14,a+.45),(79,end+.01)]:
    d=draw(n,t,t+.043,n,n,9)
    d[1]['p']=d[1]['m']=d[2]['p']=d[2]['m']=s['steps'][n-1]['pose']
    rows.extend(d)
with tempfile.TemporaryDirectory() as temp:
    p=Path(temp)
    for k,x in [('args',read(h/'frozen.json')['args']),('state',s),('block',dict(events=rows)),('launch',read(ref/'launch.json'))]:
        (p/(k+'.json')).write_text(json.dumps(x))
    q=candidate(p)
    assert not q['exceedsDirectionCountsAndRateOnly'] and q['lastStrictShownAfterLift'] is not None
    print('synthetic candidate rejected against both historical cutoffs')
