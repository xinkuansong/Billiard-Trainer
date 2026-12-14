"""Keep pixel, input, end-state and activation results separate. Any nonzero difference remains a failure."""
from pathlib import Path
import hashlib,json,sys,subprocess,tempfile
h=Path(__file__).resolve().parent
outDir=h
t=Path(sys.argv[1])
e=Path((t/'run.txt').read_text().strip())/'evidence'
def read(f):return json.loads(f.read_bytes())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
def diff(a,b):return sorted(k for k in a.keys()|b.keys()if a.get(k)!=b.get(k))
r=read(e/'state.json')
assert r['status']=='done' and r['routeD'] and r['direct'] and not r['closeup'] and r['msaa'] and r['rate']==60
assert r['sourceDeltas']==read(h.parent/'w55/fixed.json')['bits'][:6]
assert [s['mode']for s in r['samples']]==[1,0]
assert [x['mode']for x in r['checks57']]==[0,1]
assert sha(e/'onset.patch')==sha(h.parent/'w57/onset.patch')
assert sha(e/'gate.patch')==sha(h.parent/'w57/gate/gate.patch') and sha(e/'glint.patch')==sha(h/'glint.patch')
ref=r['samples'][1]
def delta(first,last):
    return {k:last[k]-first[k]for k in first}
def controls(row,pressed):
    return all(row.get(k) is pressed for k in ('busy','strikeDisabled','layoutBusy')) and all(row.get(k) is (not pressed)for k in ('clothObservation','cameraEnabled'))
out=dict(sha=sha(e/'state.json'),patch=sha(e/'onset.patch'),device=read(e/'app.json'),pid=r['pid'],
    environment=r['environment'],end=r['environmentEnd'],rest=r['rest'],modes=[],png={f.stem:sha(f)for f in sorted((e/'result').glob('*.png'))})
assert len(out['png'])==6 and r['rest']
out.update(gatePatch=sha(e/'gate.patch'),glintPatch=sha(e/'glint.patch'))
with tempfile.TemporaryDirectory(dir=t)as temp:
    binary=Path(temp)/'pixel'
    f=Path(temp)/'pixel.swift'
    f.write_text((h.parent/'w47/pixels.swift').read_text().split('let home=')[0]+(h.parent/'w55/regions.swift.in').read_text())
    subprocess.run(['xcrun','swiftc','-O',str(f),'-o',str(binary)],check=True)
    def compare(a,b):return json.loads(subprocess.check_output([str(binary),e/'result'/(a+'.png'),e/'result'/(b+'.png')]))
    out['initial']=compare('first','idle-0')
    print('unchanged initial window',out['initial']['changed'])
    out['bare']=dict(hosts=r['bare'],vsOriginal=compare('idle-0','bare'),vsCached=compare('idle-1','bare'),fields=diff(r['shots']['bare'],r['shots']['idle-0']))
    print('uncached host delta vs original, cached',out['bare']['vsOriginal']['changed'],out['bare']['vsCached']['changed'])
    for s in r['samples']:
        i=s['mode']
        report=dict(mode=i,observed=delta(s['baseline57'],s['held57']),inputOK=s['accepted']==r['sourceDeltas']and len(s['inputs'])==6,
                    poseMatches=sum(x['pose']==y['pose']for x,y in zip(s['inputs'],ref['inputs'])),
                    aimMatches=sum(x['aim']==y['aim']for x,y in zip(s['inputs'],ref['inputs'])),
                    stateDiff={k:diff(s[k],ref[k])for k in ['before','pressed','after']},screens={})
        check=r['checks57'][i]
        report['end']=delta(s['held57'],s['finished57'])
        report['perInput']=[dict(page=x['page']-s['baseline57']['pages'],routed=x['routed']-s['baseline57']['routed'],forwarded=x['echo']-s['baseline57']['forwarded'])for x in s['inputs']]
        report['cancel']=dict(down=delta(check['start'],check['held']),end=delta(check['held'],check['finish']),diff=diff(check['cancelled'],r['shots']['idle-'+str(i)]))
        report['pathOK']=report['observed']['routed']==1 and report['cancel']['down']['routed']==1 and report['end']['resumed']==1 and report['cancel']['end']['resumed']==1
        report['gateOK']=all(v['early']>0 and v['skipped']==v['early'] and v['passed']==0 and v['pages']==0 for v in [report['observed'],report['cancel']['down']])
        report['glint']=[s['glintBefore'],s['glintHeld'],check['mounted']]
        report['activationOK']=all(x['mode']==i and x['cached']==x['visible']==15*i and all(z[-1]==r['scale']for z in x['hosts'])for x in report['glint'])
        report['stable']=s['glintBefore']['hosts']==s['glintHeld']['hosts'] and s['glintBefore']['made']==s['glintHeld']['made']
        print('mode',i,'activation',report['activationOK'],'stable',report['stable'],'gate',report['gateOK'])
        report['checkControls']=all(controls(x,pressed)for x,pressed in [(s['before'],False),(s['pressed'],True),(s['after'],False),(r['shots']['idle-'+str(i)],False),(r['shots']['down-'+str(i)],True),(check['cancelled'],False)])
        report['cancellationOK']=check['rest'] and not report['cancel']['diff']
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
        print(i,report['observed'],report['end'],report['checkControls'],report['cancel'],report['inputOK'],report['interaction'],report['aimMatches'],report['poseMatches'],report['stateDiff'])
        for k,v in report['screens'].items():print(k,v['fields'],v['changed'],v['regions'][:2])
(outDir/'quality.json').write_text(json.dumps(out,indent=1,ensure_ascii=False)+'\n')
if not all(s['gateOK'] and s['activationOK'] and s['stable'] and s['pathOK'] and s['cancellationOK'] and s['checkControls'] and s['inputOK']and s['interaction'] and s.get('strict',True)and s['aimMatches']==6 and s['poseMatches']==6 and not any(s['stateDiff'].values()) for s in out['modes']):sys.exit(1)
