"""Generate only a delta against the frozen W71 overlay. No real checkout writes."""
from pathlib import Path
import sys, subprocess, json, tempfile, difflib, re, shutil
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'entry04'))
import audit as old
from audit import once, read, sha, digest, f, frozen, light, check
view=old.core/'AngleSceneView.swift'
def pieces(bundle):
    assert re.fullmatch(r'com\.youbilliards\.w[0-9]+native',bundle) or bundle=='com.youbilliards.r21user'
    code=(here/'Quality.swift.in').read_text().replace('__BUNDLE__',bundle)
    code=once(code,'extension Native66 {','extension Native66 {\n'+(here/'Receipt.swift.in').read_text())
    rig=(here.parent/'entry04/Entry.swift').read_text()
    rig=rig[rig.index('    static func matches'):rig.index('    // Restore only')]
    callbacks='\n#if DEBUG\nimport Metal\nenum R21Entry {\n'+rig+'}\n'+(here/'Origin.swift.in').read_text()+'\n#endif\n'
    return code,callbacks
def splice(body,lighting,bundle):
    code,callbacks=pieces(bundle)
    assert 'func watch65(' in body and 'class Native66' in body and 'enum Surface69' in body and bundle in body
    key='        guard liveKeys64().count==16, daily.phase == .playing, permitted65()'
    body=once(body,key,(here/'Hook.swift.in').read_text()+key)+'\n'+code
    start='                R21Cloth.prepare(m, in: scene, enabled: enableR21,'
    lighting=once(lighting,start,'''                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains(where:{$0.hasPrefix("-r21quality=")}) {
                    Origin21.record(m, scene:scene, streamed:streamedR21 && filterR21==false && ballCount==16)
                }
                #endif
'''+start)+callbacks
    return body,lighting

def test(tmp,bundle):
    code,callbacks=pieces(bundle)
    raw=(f/'probe.patch').read_text()
    assert sha(raw.encode())==frozen['overlaySHA']
    diff=read(f/'delta.json')
    for name,h in frozen['production'].items():
        assert digest(Path(name))==h
        target=tmp/name
        target.parent.mkdir(exist_ok=True,parents=True)
        shutil.copyfile(name,target)
    assert set(re.findall(r'^\+\+\+ b/(.*)$',raw,re.MULTILINE))==set(frozen['production'])
    subprocess.run(['patch','-s','-p1','-f'],input=raw.encode(),cwd=tmp,check=True)
    for name in frozen['production']: assert digest(tmp/name)==diff[name]['sha256']
    original=[(tmp/p).read_text() for p in (view,light)]
    updated=splice(*original,bundle)
    delta=''
    for k,a,b in zip([view,light],original,updated):
        delta+=''.join(difflib.unified_diff(a.splitlines(True),b.splitlines(True),'a/'+str(k),'b/'+str(k)))
        subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG','-'],input=b.encode(),check=True)
    subprocess.run(['git','apply','--check','-'],input=delta.encode(),cwd=tmp,check=True)
    dims=Path('CuePhys/Core/Physics/BTPhysicsConstants.swift').read_text()
    dims='\n'.join(x for x in dims.splitlines() if 'static let innerLength:' in x or 'static let innerWidth:' in x)
    full=original[0]
    src=(here/'Fixture.swift.in').read_text()+'\n'+check.until(full,'private func bits51(', '@MainActor final class Native66')
    src+='\nenum TablePhysics {\n'+dims+'\n}\n'+check.until(original[1],'enum MobileReferenceLighting {','    /// Same gate as the mobile base')+'}\n'
    src+=check.dependencies()+'\n'+(here.parent/'R21Cloth.swift').read_text()+'\n'+callbacks+'\n'+code
    sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
    subprocess.run(['xcrun','swiftc','-frontend','-typecheck','-swift-version','5','-D','DEBUG',
        '-target','arm64-apple-ios17.0','-sdk',sdk,'-module-cache-path',tmp/'cache','-suppress-warnings','-'],
        input=src.encode(),check=True)
    (here/'w71.patch').write_text(delta)
    result=dict(host=frozen['overlaySHA'],delta=sha(delta.encode()),sources={p.name:digest(p) for p in here.glob('*.in')},
                output={str(k):sha(v.encode()) for k,v in zip([view,light],updated)})
    (here/'prepared.json').write_text(json.dumps(result,indent=2)+'\n')
    print('W71 overlay, isolated Swift typecheck and patch passed')
if __name__=='__main__':
    with tempfile.TemporaryDirectory(dir=here) as name:test(Path(name),'com.youbilliards.w71native')
