"""Offline only. Verify the W71 patch, generate a separate interactive delta, compile tiny tests."""
import sys, json, hashlib, difflib, subprocess, tempfile
from pathlib import Path
if not __debug__: raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
host=here.parent
sys.path.insert(0,str(host))
import check
core=check.core
read=check.read
sha=check.sha
digest=lambda p:sha(p.read_bytes())
job=Path('output/local-test-runs/67bd817f619d433c9db97b7d20332e1e')
f=job/'evidence'
run=read(job/'run.json')
frozen=read(f/'frozen.json')
trace=read(Path('tasks/performance-audit-20261209/implementation/w71/result.json'))
log=Path('output/performance-daily-wave71-20261214/device')
light=core/'MobileReferenceLighting.swift'
scene=core/'AngleTrainingScene.swift'
probe=core/'RoomReflectionProbe.swift'
def once(text,source,repl):
    assert text.count(source)==1,source
    return text.replace(source,repl)
def sealed(job,name):
    folder=Path('output/local-test-runs')/job
    raw=(folder/'evidence'/name).read_bytes()
    assert sha(raw)==read(folder/'run.json')['evidence_sha256'][name]
    return raw

def verify():
    assert run['exit_code']==0 and 'BUILD SUCCEEDED' in (f/'build.log').read_text()
    for name in ['probe.patch','frozen.json','delta.json','app.json','prepare.py','build.log']:
        assert digest(f/name)==run['evidence_sha256'][name]
    assert frozen['overlaySHA']==digest(f/'probe.patch')
    for path,h in frozen['production'].items():assert digest(Path(path))==h,path
    receipt=read(host/'verified.json')
    for path,h in receipt['sourceSHA'].items():assert digest(host/path)==h
    assert receipt['overlaySHA']==frozen['lightingOverlaySHA']==sha(check.overlay().encode())
    w71=check.overlay()+'\n'+(host/'R21Cloth.swift').read_text()+'\n'+(host/'R21Material.swift').read_text()
    assert sha(w71.encode())==read(f/'delta.json')[str(light)]['sha256']
    patched=scene.read_text()
    for key in ['MobileReferenceLighting.apply(to: self)','MobileReferenceLighting.refreshClothLighting(in: self, ballCount: expanded.capacity)']:
        patched=once(patched,key,key[:-1]+', enableR21: Surface69.arm=="B")')
    assert sha(patched.encode())==read(f/'delta.json')[str(scene)]['sha256']
    result={}
    for tag in frozen['order']:
        folder=log/tag
        record=trace['runs'][tag]
        for name,h in record['sources'].items():assert digest(folder/name)==h
        state=read(folder/'state.json')
        assert state['status']=='done' and state['pid']==record['pid']==read(folder/'launch.json')['result']['process']['processIdentifier']
        assert [v for v in read(folder/'args.json') if v.startswith('-w71Arm')]==['-w71Arm='+tag[0]]
        assert len(state['steps'])==79 and state['fullPreview'] and not state['closeup']
        for key in ['start69','ready69','final69']:
            sample=state[key]
            assert sample['arm']==tag[0] and sample['shas']==[receipt['B' if tag[0]=='B' else 'N']]
            assert sample['geometry']==receipt['geometry'] and sample['fragment']==receipt['fragment']
            assert sample['capacity']==16 and len(sample['slotBits'])==64 and sample['lights']==2
        assert sorted(state['ready69']['byBall'].values())==list(range(16))
        assert len(state['lights'])==2 and all(v['intensity']==28159.363705094336 and v['kind']=='area' and
            not v['shadow'] and not v['hidden'] for v in state['lights'])
        result[tag]=dict(pid=state['pid'],surface=sample['shas'][0],identitySamples=3,received=len(state['steps']),
                         gestureFPS=record['gesture']['fps'],matchedDirections=record['gesture']['count'],
                         delayMedian=record['gesture']['lag']['p50'],results=len(state['results71']))
    return dict(job=job.name,runs=result,screenDifferences={k:v['pixels'] for k,v in trace['pairs'].items()})

def sources():
    body=(host/'R21Material.swift').read_text()
    body=once(body,'        let panels = scene.recipeLightNodes\n','')
    begin=body.index('            twoReferencePanels:')
    end=body.index('            geometrySHA:',begin)
    body=body[:begin]+'            twoReferencePanels: R21Entry.matches(scene.rootNode, scene.recipeLightNodes),\n'+body[end:]
    updated=check.overlay()+'\n'+(host/'R21Cloth.swift').read_text()+'\n'+body+'\n'+(here/'Entry.swift').read_text()
    target=scene.read_text()
    for key in ['MobileReferenceLighting.apply(to: self)','MobileReferenceLighting.refreshClothLighting(in: self, ballCount: expanded.capacity)']:
        target=once(target,key,key[:-1]+', enableR21: R21Entry.enabled)')
    target=once(target,'    var tablePreferencePage: TablePreferencePage?\n','''    var tablePreferencePage: TablePreferencePage? {
        didSet {
            guard R21Entry.enabled, oldValue == .dailyClearance, tablePreferencePage != oldValue else { return }
            tableNode?.enumerateChildNodes { node, _ in
                node.geometry?.materials.forEach(R21Entry.restore)
            }
        }
    }
''')
    target=once(target,'        return key\n    }\n    private var reusableTable:', '''        if R21Entry.enabled, tablePreferencePage == .dailyClearance, declaredRenderRecipe == .liveReference {
            key += "|cloth=" + R21Cloth.candidate
        }
        return key
    }
    private var reusableTable:''')
    copy=once(probe.read_text(),'                        MobileRailAppearance.remove(from: result)',
        '''                        if R21Entry.enabled { R21Entry.restore(result) }
                        MobileRailAppearance.remove(from: result)''')
    return {light:updated,scene:target,probe:copy},body

def test(tmp,body):
    pre='a8f1335b9db745cfb010d7c2ebc04f74'
    for label,src,name in [('guard',pre,'baseline.surface'),('array',pre,'candidate.surface'),
        ('field','54a8ab69ba504799a03e42eca4ab51db','baseline.surface'),
        ('H9','e70a79c43b4f41ae8993b890c04faa6a','baseline.surface'),
        ('N','2d8c258a1b5f4254a69884a1d8257059','W30-W.surface')]:
        (tmp/label).write_bytes(sealed(src,name))
    source=light.read_text()
    constants=Path('CuePhys/Core/Physics/BTPhysicsConstants.swift').read_text()
    dims='\n'.join(s for s in constants.splitlines() if 'static let innerLength:' in s or 'static let innerWidth:' in s)
    assert len(dims.splitlines())==2
    rig='import SceneKit\nimport simd\nenum TablePhysics {\n'+dims+'\n}\n'
    rig+=check.until(source,'enum MobileReferenceLighting {','    /// Same gate as the mobile base')
    install=check.until(source,'        for panel in panels {\n            let light = SCNLight()', '        for (key,node) in scene.allBallNodes')
    rig+='''    static let balanceTrialRequested=false, trialTopGain=0.5845556338079108
    static func install(on root: SCNNode) -> [SCNNode] {
        let panels=rig.panels
'''+once(install,'scene.addRecipeLight(node)','root.addChildNode(node)')+'        return root.childNodes\n    }\n}\n'
    (tmp/'Rig.swift').write_text(rig)
    (tmp/'Deps.swift').write_text(check.dependencies())
    (tmp/'Fixture.swift').write_text((host/'SceneFixture.swift.in').read_text())
    (tmp/'Material.swift').write_text(body)
    (tmp/'main.swift').write_text((here/'main.swift').read_text().replace('__G__',frozen['geometry']).replace('__F__',frozen['fragment']))
    files=[tmp/'Deps.swift',tmp/'Rig.swift',host/'R21Cloth.swift',here/'Entry.swift']
    cmd=['xcrun','swiftc','-swift-version','5','-suppress-warnings','-module-cache-path',tmp/'cache']
    subprocess.run(cmd+['-D','DEBUG',*files,tmp/'main.swift','-o',tmp/'test'],check=True)
    out=subprocess.run([tmp/'test',tmp],capture_output=True,text=True,cwd=tmp)
    if out.returncode:raise RuntimeError(out.stdout+out.stderr[:500])
    checks=json.loads(out.stdout)
    sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
    for flags in [[],['-D','DEBUG']]:
        subprocess.run(cmd+['-typecheck','-sdk',sdk,'-target','arm64-apple-ios17.0',*flags,*files,tmp/'Material.swift',tmp/'Fixture.swift'],check=True)
    return checks

def main():
    result=verify()
    edits,body=sources()
    patch=''
    for path,content in edits.items():
        assert 'Surface69.arm' not in content and '-w71Arm' not in content
        patch+=''.join(difflib.unified_diff(path.read_text().splitlines(True),content.splitlines(True),'a/'+str(path),'b/'+str(path)))
        subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG','-'],input=content.encode(),check=True)
    subprocess.run(['git','apply','--check','-'],input=patch.encode(),check=True)
    with tempfile.TemporaryDirectory(dir=here) as name:
        result['checks']=test(Path(name),body)
    result['base']={str(k):digest(k) for k in edits}
    result['output']={str(k):sha(v.encode()) for k,v in edits.items()}
    result['patch']=sha(patch.encode())
    (here/'isolated.patch').write_text(patch)
    (here/'audit.json').write_text(json.dumps(result,indent=2)+'\n')
    print(len(result['checks']),'passed')
if __name__=='__main__': main()
