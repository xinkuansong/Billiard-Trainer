"""Offline example for the W69 owner. Return a private-copy source string only."""
from pathlib import Path
import hashlib,json,base64,subprocess
here=Path(__file__).resolve().parent
sha=lambda v:hashlib.sha256(v).hexdigest()
def verified(job):
    root=Path('output/local-test-runs')/job
    blob=(root/'evidence/ResponseProbe.bin').read_bytes()
    assert sha(blob)==json.loads((root/'run.json').read_bytes())['evidence_sha256']['ResponseProbe.bin']
    f=json.loads(blob)
    assert sha(blob)==json.loads((here/'prepared21.json').read_bytes())[f['mode']]['ResponseProbe.bin']
    return f['shaders']

def inject(text):
    a=verified('1efc32fbb17f49d9aac2a8a581c5ab4b')
    b=verified('ef5443c79c4d408ea5dc80deb8044415')
    assert a==b and a['N']!=a['B'] and a['M']!=a['B']
    digests=json.loads((here/'math21.json').read_bytes())['shaderHashes']
    assert {k:sha(v.encode()) for k,v in a.items()}==digests
    anchor='                m.lightingModel = .physicallyBased;m.shaderModifiers=mods\n                installedCloth = true'
    assert text.count(anchor)==1 and text.index('try MobileRailAppearance.install(')<text.index(anchor)
    # Opt in once at setup only; no patch in the render delegate or a solve callback.
    addon='''                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-r21-native-candidate"),
                   scene.tablePreferencePage == .dailyClearance,
                   scene.declaredRenderRecipe == .liveReference,
                   scene.staticClothIrradiance == nil,
                   StreamingClothIrradiance.isEnabled(for: scene.tablePreferencePage,
                       supportsFloatFiltering: MTLCreateSystemDefaultDevice()?.supports32BitFloatFiltering),
                   let original21=mods[.surface],mods[.geometry]?.contains("bedWorld")==true,
                   GuardComboContactArrayShader.sha256(original21)==StreamingClothIrradiance.outputSHA256,
                   GuardComboContactArrayShader.sha256(original21)=="REF21",
                   let bytes21=Data(base64Encoded:"PAYLOAD21"),
                   let trial21=String(data:bytes21,encoding:.utf8),
                   GuardComboContactArrayShader.sha256(trial21)=="TRIAL21" {
                    mods[.surface]=trial21
                }
                #endif
'''
    addon=addon.replace('REF21',digests['N']).replace('TRIAL21',digests['B']).replace('PAYLOAD21',base64.b64encode(a['B'].encode()).decode())
    result=text.replace(anchor,addon+anchor)
    assert result.replace(addon,'')==text and digests['M'] not in result
    return result
if __name__=='__main__':
    s=Path('CuePhys/Core/Scene/MobileReferenceLighting.swift').read_text()
    out=inject(s)
    subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG','-'],input=out.encode(),check=True)
    print('offline only, before',sha(s.encode()),'example',sha(out.encode()))
