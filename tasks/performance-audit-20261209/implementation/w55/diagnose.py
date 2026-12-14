"""Failures only. Never modify results.json or accepted inputs, retime a frame or mask a pixel."""
from pathlib import Path
import sys,struct,json,hashlib,subprocess,math,tempfile
here=Path(__file__).resolve().parent
b,prior=map(Path,sys.argv[1:3])
def read(f):return json.loads(f.read_bytes())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
def fl(n):return struct.unpack('<f',struct.pack('<I',int(n)))[0]
def dist(v,w):return math.dist(list(map(fl,v)),list(map(fl,w)))
ev=Path((b/'run.txt').read_text().strip())/'evidence'
extra=Path((b/'order-run.txt').read_text().strip())/'evidence'
orig=read(here/'results.json')
sides=['W52C','D']
for side in sides:assert sha(ev/side/'state.json')==orig['runs'][side]['sha']
left,right=[read(ev/side/'state.json') for side in sides]
disagreements={}
for key,fields in orig['stepDifferences'].items():
    x,y=[s['steps'][int(key)-1] for s in [left,right]]
    assert len(x['events'])==len(y['events'])
    first=next(i for i,(l,r) in enumerate(zip(x['events'],y['events'])) if l!=r)
    assert x['events'][first][0]==y['events'][first][0]
    paths=[]
    for q in ['cue','object','extra','hudCue','hudObject']:
        a,c=x[q],y[q]
        if isinstance(a,list):a,c={'cue':a},{'cue':c}
        assert a.keys()==c.keys()
        for ball in a:
            assert len(a[ball])==len(c[ball])
            paths.extend(dist(v,w)for v,w in zip(a[ball],c[ball]))
    assert x['final'].keys()==y['final'].keys()
    disagreements[key]=dict(firstEvent=first+1,W52C=x['events'][first],D=y['events'][first],
        largestFinalMeters=max(dist(v,y['final'][k]) for k,v in x['final'].items()),
        largestPathMeters=max(paths),durationSeconds=abs(fl(x['time'])-fl(y['time'])))
out=dict(source=sha(here/'results.json'),differences=disagreements)
print('largest',*[max(z[k] for z in disagreements.values())for k in ('largestFinalMeters','largestPathMeters','durationSeconds')])
def control():
    data=read(extra/'state.json')
    assert data['status']=='order' and data['pid']==read(extra/'launch.json')['result']['process']['processIdentifier']
    assert not data['routeD'] and not data['accepted'] and not data['filtered']
    assert read(extra/'args.json')==read(ev/'W52C/args.json')
    assert len(data['orders'])==len(data['positions'])==64 and all(v==data['positions'][0]for v in data['positions'])
    base=read(ev/'before.json')|read(ev/'delta.json')
    changed=[k for k,v in read(extra/'before.json').items() if base[k]!=v]
    assert changed==['CuePhys/Core/Scene/AngleSceneView.swift']
    c=dict(source=sha(extra/'state.json'),pid=data['pid'],distinctOrders=len(set(map(tuple,data['orders']))),rows=[],
           idleSame=data['images']['before']==data['images']['still']==data['images']['wake'],sourceChanges=changed)
    assert len(data['runs'])==2*len(disagreements)
    for i,row in enumerate(data['runs']):
        k=row['step']
        assert k==int(list(disagreements)[i//2])
        order=data['orders'][row['board']]
        m=[s['steps'][k-1]for s in (left,right)]
        diff=[[a for a,v in row.items() if a not in ('board','step') and v!=r[a]]for r in m]
        c['rows'].append(dict(step=k,order=order,againstW52C=diff[0],againstD=diff[1]))
        if i%2:
            o=c['rows'][-2]['order']
            assert [(a,d)for a,d in zip(o,order)if a!=d]==[(o[o.index('_2')-1],'_2'),('_2',o[o.index('_2')-1])]
    out['orderControl']=c
    print('orderControl',c['pid'],c['distinctOrders'],c['idleSame'],[z['againstD' if i%2 else 'againstW52C']for i,z in enumerate(c['rows'])])
if (extra/'state.json').exists(): control()
old=read(here.parent/'w48/layers.json')
previous=[prior/'pixels/result'/(x+'.png') for x in ('before','restore')]
assert all(sha(f)==old['images'][f.stem] for f in previous)
images={k:ev/k/'result' for k in sides}
if 'orderControl' in out:images['control']=extra/'result'
out['png']={k:{p.stem:sha(p) for p in sorted(folder.glob('*.png'))} for k,folder in images.items()}
with tempfile.TemporaryDirectory(dir=b) as work:
    def build(name):
        f=Path(work)/name
        helper=here.parent/'w47/pixels.swift'
        source=f.with_suffix('.swift')
        if name=='inspect':source=here.parent/'w48/inspect.swift'
        else:source.write_text(helper.read_text().split('let home=')[0]+(here/(name+'.swift.in')).read_text())
        subprocess.run(['xcrun','swiftc','-O',str(source),'-o',str(f)],check=True)
        return f
    def run(*cmd):return json.loads(subprocess.check_output(cmd))
    delta=build('deltas')
    regions=build('regions')
    inspect=build('inspect')
    out['oldPixelSource']=sha(here.parent/'w48/layers.json')
    out['vsOld']=run(delta,*previous,*(images[z]/'before.png' for z in sides))
    out['remaining']=run(inspect,ev,'D','W52C',*[k for k in orig['pixels']if k!='before'])
    assert all(v['changed']==orig['pixels'][k]['changed']and v['peak']==orig['pixels'][k]['peak']for k,v in out['remaining'].items())
    out['transitions']={}
    for arm,folder in images.items():
        pairs=[('before','still'),('still','wake')] if arm=='control' else [('before','pressed'),('move-79','release'),('release','idle')]
        for a,c in pairs:
            name=arm+'-'+a+'-'+c
            v=run(regions,folder/(a+'.png'),folder/(c+'.png'))
            out['transitions'][name]=v
            print(name,v['changed'],v['regions'][:1])
    if 'control' in images:
        out['vsUntouched']=run(delta,*(images[k]/'before.png'for k in sides),images['control']/'before.png',images['control']/'wake.png')
(here/'diagnosis.json').write_text(json.dumps(out,ensure_ascii=False,indent=1)+'\n')
