"""Native-only raster scope. Analyze every full RGBA window, even if the state precondition fails."""
from pathlib import Path
import sys,subprocess,json
from gesture import read,sha,ms
h=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
e=home/'reuse'
d=e/'result'
work=Path((home/'run.txt').read_text().strip())/'work'
r=read(d/'state.json')
assert r['pid']==read(e/'launch.json')['result']['process']['processIdentifier'] and r['status']=='checked'
assert (e/'before.txt').read_bytes()==(e/'after.txt').read_bytes()
steps={a['name']:a for a in r['steps']}
out=dict(pid=r['pid'],sha=sha(d/'state.json'),expected=r['expected'],images={},compare={},reentry=[])
for n in ['initial','original','enabled','selected','fallback','active0','active1']:
    out['images'][n]=sha(d/(n+'.png'))
for u,v in [('initial','original'),('original','enabled'),('selected','fallback'),('active0','active1')]:
    x=json.loads(subprocess.check_output([work/'fullwindow',d/(u+'.png'),d/(v+'.png')]))
    keys=['first','free','pose','aim','target','is3D','rest','drag']
    x['differentFields']=[k for k in keys if steps[u][k]!=steps[v][k]]if u in steps else None
    out['compare'][u+'-'+v]=x
    print(u,v,x['changed'],x['differentFields'],x['regions'][:2])
for i in ('0','1'):
    a=steps['enter'+i]
    b=steps['returned'+i]
    times=lambda k:[z for z in r['prep']if z['event']==k and a['at']<z['time']<=b['at']]
    def delay(k):return min((ms(e['time'],a['at'])for e in times(k)),default=None)
    out['reentry'].append(dict(cache=i=='0',will=delay('will'),get=delay('get'),shown=delay('shown'),
       created=b['made']-a['made'],hostMs=round(sum((z[1]-z[0])*1000 for z in r['created'] if a['at']<=z[0]<b['at']),5)))
out['stages']={k:{a:z for a,z in v.items()if a not in ('pose','aim')}for k,v in steps.items()}
out['active']=[k for k,v in steps.items()if v['made']>v['removed']]
out['select']=steps['selected']['target']==steps['fallback']['target']==r['expected'] and r['expected']!=steps['enabled']['target']
out['removed']=r['removed']
print(out['active'],out['select'],out['removed'],out['reentry'])
(h/'reuse.json').write_text(json.dumps(out,indent=1)+'\n')
