"""Keep pixel, input, end-state and activation results separate. Any nonzero difference remains a failure."""
from pathlib import Path
import hashlib,json,sys,subprocess,tempfile
h=Path(__file__).resolve().parent
t=Path(sys.argv[1])
e=Path((t/'run.txt').read_text().strip())/'evidence'
def read(f):return json.loads(f.read_bytes())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
def diff(a,b):return sorted(k for k in a.keys()|b.keys()if a.get(k)!=b.get(k))
r=read(e/'state.json')
assert r['status']=='done' and r['routeD'] and r['direct'] and not r['closeup'] and r['msaa'] and r['rate']==60
assert r['sourceDeltas']==read(h.parent/'w55/fixed.json')['bits'][:6]
isRow=t.name=='row'
modes=[3,4] if isRow else [0,1,2]
assert [s['mode']for s in r['samples']]==modes
if isRow:
    old=Path((t.parent/'run.txt').read_text().strip())/'evidence'
    prior=read(old/'state.json')
    assert sha(old/'state.json')==read(h/'quality.json')['sha']
    assert all(prior[k]==r[k] for k in ['bounds','rate','scale','msaa','direct','routeD','closeup','sourceDeltas','sourceOffsets'])
    ref=prior['samples'][0]
else:
    ref=r['samples'][0]
out=dict(sha=sha(e/'state.json'),patch=sha(e/'onset.patch'),device=read(e/'app.json'),pid=r['pid'],
    environment=r['environment'],end=r['environmentEnd'],rest=r['rest'],modes=[],png={f.stem:sha(f)for f in sorted((e/'result').glob('*.png'))})
assert len(out['png'])==(7 if isRow else 6) and r['rest']
with tempfile.TemporaryDirectory(dir=t)as temp:
    binary=Path(temp)/'pixel'
    f=Path(temp)/'pixel.swift'
    f.write_text((h.parent/'w47/pixels.swift').read_text().split('let home=')[0]+(h.parent/'w55/regions.swift.in').read_text())
    subprocess.run(['xcrun','swiftc','-O',str(f),'-o',str(binary)],check=True)
    def compare(a,b):return json.loads(subprocess.check_output([str(binary),e/'result'/(a+'.png'),e/'result'/(b+'.png')]))
    if isRow:
        out['initial']=compare('first','idle-0')
        print('unchanged initial window',out['initial']['changed'])
    for s in r['samples']:
        i=s['mode']
        report=dict(mode=i,observed=(s['row'] if isRow else r['renders'][i]),inputOK=s['accepted']==r['sourceDeltas']and len(s['inputs'])==6,
                    poseMatches=sum(x['pose']==y['pose']for x,y in zip(s['inputs'],ref['inputs'])),
                    aimMatches=sum(x['aim']==y['aim']for x,y in zip(s['inputs'],ref['inputs'])),
                    stateDiff={k:diff(s[k],ref[k])for k in ['before','pressed','after']},screens={})
        if isRow:
            assert s['cached']==(i==4) and s['row'][-1]==r['scale']
            report['hostUpdates']=[s['rowUpdatesBefore'],s['rowUpdatesPressed']]
        report['interaction']=s['rest'] and s['pressed']['busy'] and s['pressed']['strikeDisabled'] and not s['pressed']['clothObservation'] and not s['after']['busy'] and s['after']['clothObservation'] and not s['after']['strikeDisabled'] and s['after']['complete'] and s['after']['current'] and s['inputs'][-1]['aim']==s['after']['direction']
        for phase in ('idle','down'):
            name=phase+'-'+str(i)
            assert name in out['png'] and name in r['shots']
            if i==0:continue
            base=phase+'-0'
            v=compare(base,name)
            assert (v['width'],v['height'])==(2360,1640)
            v['fields']=diff(r['shots'][base],r['shots'][name])
            report['screens'][phase]=v
        if i:report['strict']=all(not v['changed'] and not v['fields'] for v in report['screens'].values())
        out['modes'].append(report)
        print(i,len(report['observed']),report['inputOK'],report['interaction'],report['aimMatches'],report['poseMatches'],report['stateDiff'])
        for k,v in report['screens'].items():print(k,v['fields'],v['changed'],v['regions'][:2])
(h/('row-quality.json' if isRow else 'quality.json')).write_text(json.dumps(out,indent=1,ensure_ascii=False)+'\n')
if not all(s['inputOK']and s['interaction'] and s.get('strict',True)and s['aimMatches']==6 and s['poseMatches']==6 and not any(s['stateDiff'].values()) for s in out['modes']):sys.exit(1)
