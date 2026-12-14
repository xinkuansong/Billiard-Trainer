"""Compose an isolated W69 replay patch. No app build, no installation, no edits outside this directory."""
import sys,json,difflib,subprocess,tempfile,re
from pathlib import Path
if not __debug__:raise ValueError('assertions required')
here=Path(__file__).resolve().parent
base=here.parents[1]/'clear21/integration'
sys.path.insert(0,str(base/'entry04'))
import audit as old
check=old.check
sha,read,once=old.sha,old.read,old.once
light,scene,probe=old.light,old.scene,old.probe
view=check.core/'AngleSceneView.swift'
w69='e1774848183d4b3a94920534678d6ca4'
w75='2590fb1c33ee47baa5bed3896ecdce7d'
sealed=old.sealed
default='com.youbilliards.r23native'

def sources(bundle=default):
    assert re.fullmatch(r'com\.youbilliards\.(?:r23|w[0-9]{2,3})native',bundle)
    changes,body=old.sources()
    approved=read(base/'entry04/audit.json')['output']
    for k,v in changes.items():assert sha(v.encode())==approved[str(k)]
    before=json.loads(sealed(w69,'before.json'))
    original=sealed(w69,'probe.patch').decode()
    assert sha(original.encode())==json.loads(sealed(w69,'frozen.json'))['overlaySHA']
    prefix=original.split('--- a/'+str(light)+'\n')[0]
    # Keep W69 view + fixture + VM, remove the old base64 lighting block entirely.
    assert prefix.count('--- a/')==3 and 'base64Encoded:' not in prefix
    entry=(base/'entry04/Entry.swift').read_text()
    entry='import SceneKit\nenum R21Entry {\n    static let enabled = Surface69.arm != nil\n'+entry[entry.index('    // Compare model'):]
    entry=once(entry,'GuardComboContactArrayShader.sha256(surface) == R21Cloth.candidate,\n              let original = R21Cloth.resolve(surface, context: nil), original != surface else { return }',
               '''Surface69.owns(surface) else { return }
        let original = Surface69.resolve(surface, nil, nil)
        guard Surface69.sha(original) == R21Cloth.original else { return }''')
    body=once(body,'if let previous = resolve(current, context: nil), previous != current {',
        'let previous = Surface69.resolve(current, nil, nil)\n            if previous != current {')
    body=once(body,'if let next = resolve(current, context: context), next != current {',
        'let next = Surface69.resolve(current, context, Surface69.arm)\n        if next != current {')
    body=once(body,'GuardComboContactArrayShader.sha256(current) == candidate','Surface69.owns(current)')
    body=body.replace('Only the exact, already installed W69 B','Only an exact, already installed A or B')
    helper=once((here/'R23.swift').read_text(),default,bundle)
    changes[light]=check.overlay()+'\n'+(base/'R21Cloth.swift').read_text()+'\n'+body+'\n'+entry+'\n'+helper
    changes[scene]=once(changes[scene],'key += "|cloth=" + R21Cloth.candidate','key += "|cloth=" + (Surface69.arm == "B" ? Surface69.alternate : Surface69.original)')
    assert 'R21Entry.restore(result)' in changes[probe]
    assert 'Surface69.resolve(current, context' in changes[light] and 'base64Encoded:' not in changes[light]
    delta=json.loads(sealed(w69,'delta.json'))
    with tempfile.TemporaryDirectory(dir=here) as name:
        tmp=Path(name)
        inputs=[Path(v) for v in re.findall(r'^--- a/(.*)$',prefix,re.M)]
        assert view in inputs
        for file in inputs+list(changes):
            data=file.read_bytes()
            assert sha(data)==before[str(file)]['sha256'],file
            (tmp/file).parent.mkdir(parents=True,exist_ok=True)
            (tmp/file).write_bytes(data)
        subprocess.run(['patch','-s','-p1','-f'],cwd=tmp,input=prefix.encode(),check=True)
        for file in inputs:
            assert sha((tmp/file).read_bytes())==delta[str(file)]['sha256']
            changes[file]=(tmp/file).read_text()
    readback=sealed(w69,'Read69.swift.in').decode()
    code=once(readback,'        guard words.allSatisfy', '''        let state23=scene.safeClothSupportState
        let context23=R21Cloth.Context(enabled:R21Entry.enabled,page:scene.tablePreferencePage,
            recipe:scene.declaredRenderRecipe,supportsFloatFiltering:MTLCreateSystemDefaultDevice()?.supports32BitFloatFiltering,
            origin:.revalidateOwned,state:state23,generatedSlots:state23.capacity,boundSlots:scene.contactOcclusion?.capacity,
            uniformBytes:data.count,hasStaticField:scene.staticClothIrradiance != nil,hasLTC:scene.clothSpecularLTC != nil,
            prototype:scene.usesClothLightingPrototype,hasOtherProgram:mat.program != nil || mat.shaderModifiers?[.lightingModel] != nil,
            twoReferencePanels:R21Entry.matches(scene.rootNode,scene.recipeLightNodes),
            geometrySHA:Surface69.sha(geo),fragmentSHA:Surface69.sha(mat.shaderModifiers?[.fragment] ?? ""))
        check["eligible23"]=context23.eligible
        guard context23.eligible,scene.clothSupportRequest==state23.request,ClothShadowProgram.requested(),
              mat.value(forKey:"bakedRailAO") != nil,mat.lightingModel == .physicallyBased,
              words.allSatisfy''')
    code=once(code,'Float(bitPattern:words[i*4+2])>0 && Float(bitPattern:words[i*4+3])>0',
                   'abs(Float(bitPattern:words[i*4+2])-0.028575)<0.000005 && Float(bitPattern:words[i*4+3])==0.85')
    changes[view]=once(changes[view],readback,code)
    assert all(changes[view].count('surface69(model.scene,"'+k+'")')==1 for k in ['ready69','final69'])
    if 'import Metal' not in changes[view]:changes[view]='import Metal\n'+changes[view]
    return changes,(body,entry,helper,code)

def patch(bundle=default):
    changes,_=sources(bundle)
    return ''.join(''.join(difflib.unified_diff(k.read_text().splitlines(True),v.splitlines(True),
        'a/'+str(k),'b/'+str(k))) for k,v in changes.items())

def verify(tmp,parts):
    body,entry,helper,code=parts
    x=json.loads(sealed(w75,'ResponseProbe.bin'))['shaders']
    assert x['A']==x['N'] and sha(x['B'].encode())==read(here.parent/'review75.json')['hashes']['B']
    for k in 'ABM':(tmp/k).write_text(x[k])
    for key,job,name in [('W','2d8c258a1b5f4254a69884a1d8257059','W30-W.surface'),
        ('guard','a8f1335b9db745cfb010d7c2ebc04f74','baseline.surface'),
        ('field','54a8ab69ba504799a03e42eca4ab51db','baseline.surface'),('args',w69,'args.json')]:
        (tmp/key).write_bytes(sealed(job,name))
    src=light.read_text()
    dims='\n'.join(row for row in Path('CuePhys/Core/Physics/BTPhysicsConstants.swift').read_text().splitlines()
                    if 'static let innerLength:' in row or 'static let innerWidth:' in row)
    rig='import SceneKit\nimport simd\nenum TablePhysics {\n'+dims+'\n}\n'
    rig+=check.until(src,'enum MobileReferenceLighting {','    /// Same gate as the mobile base')
    install=check.until(src,'        for panel in panels {\n            let light = SCNLight()', '        for (key,node) in scene.allBallNodes')
    rig+='''    static let balanceTrialRequested=false, trialTopGain=0.5845556338079108
    static func install(on root: SCNNode) -> [SCNNode] {
        let panels=rig.panels
'''+once(install,'scene.addRecipeLight(node)','root.addChildNode(node)')+'        return root.childNodes\n    }\n}\n'
    scene75=json.loads(sealed(w75,'Lamps/scene21.json'))
    main=(here/'main.swift.in').read_text().replace('__G__',scene75['geometry']).replace('__F__',scene75['fragment'])
    fixture=once((base/'SceneFixture.swift.in').read_text(),'    let rootNode:', '    let tableNode: SCNNode?\n    let allBallNodes: [String:SCNNode]\n    let rootNode:')
    fixture+='\nimport Metal\nclass Capture23 { var meta=[String:Any]()\n'+code+'\n}\n'
    for key,val in dict(Rig=rig,Deps=check.dependencies(),Entry=entry,Surface=helper,main=main,Fixture=fixture,Material=body).items():
        (tmp/(key+'.swift')).write_text(val)
    cmd=['xcrun','swiftc','-swift-version','5','-suppress-warnings','-module-cache-path',tmp/'cache','-D','DEBUG']
    files=[tmp/(x+'.swift') for x in ['Rig','Deps','Entry','Surface']]+[base/'R21Cloth.swift']
    subprocess.run(cmd+files+[tmp/'main.swift','-o',tmp/'check'],check=True)
    result=subprocess.run([tmp/'check',tmp],cwd=tmp,capture_output=True,text=True)
    if result.returncode:raise RuntimeError(result.stdout+result.stderr[:480])
    sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
    subprocess.run(cmd+['-typecheck','-sdk',sdk,'-target','arm64-apple-ios17.0',*files,tmp/'Fixture.swift',tmp/'Material.swift'],check=True)
    return json.loads(result.stdout)
def main():
    changes,parts=sources()
    diff=patch()
    with tempfile.TemporaryDirectory(dir=here) as name:
        tmp=Path(name)
        for k in changes:
            (tmp/k).parent.mkdir(parents=True,exist_ok=True)
            (tmp/k).write_bytes(k.read_bytes())
        subprocess.run(['patch','-p1','-s','-f'],input=diff.encode(),cwd=tmp,check=True)
        for k,v in changes.items():
            assert (tmp/k).read_text()==v
            subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG','-'],input=v.encode(),check=True)
        result=verify(tmp,parts)
    report=dict(bundle=default,checks=result,patch=sha(diff.encode()),inputs={str(k):sha(k.read_bytes()) for k in changes},
         output={str(k):sha(v.encode()) for k,v in changes.items()},W75=read(here.parent/'review75.json')['hashes'])
    (here/'native.patch').write_text(diff)
    (here/'verified.json').write_text(json.dumps(report,indent=2)+'\n')
    print('W75 R21 and R23 oracle checks passed',len(result),report['patch'])
if __name__=='__main__':main()
