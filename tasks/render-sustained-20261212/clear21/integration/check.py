"""Run from repository root. Compile only the stand-alone Swift functions, no app or device."""
import base64, hashlib, json, re, subprocess, tempfile
from pathlib import Path

here = Path(__file__).resolve().parent
core = Path('CuePhys/Core/Scene')
w69 = Path('tasks/performance-audit-20261209/implementation/w69')
native = Path('output/performance-daily-wave69-20261214/device')
job = Path('output/local-test-runs/e1774848183d4b3a94920534678d6ca4')
read = lambda path: json.loads(path.read_bytes())
sha = lambda data: hashlib.sha256(data).hexdigest()

def frozen(name):
    raw = (job/'evidence'/name).read_bytes()
    assert sha(raw) == read(job/'run.json')['evidence_sha256'][name]
    return raw

def evidence(tmp):
    manifest = json.loads(frozen('frozen.json'))
    assert manifest == read(w69/'frozen.json')
    blob, = [k for k in manifest['inputs'] if k.endswith('/ResponseProbe.bin')]
    raw = Path(blob).read_bytes()
    assert sha(raw) == manifest['inputs'][blob]
    programs = json.loads(raw)['shaders']
    # Decode only the frozen W69 diagnostic patch as a test oracle. No app writes.
    encoded, = re.findall(rb'\+ +let data=Data\(base64Encoded:"([^"]+)"\)', frozen('probe.patch'))
    oracle = base64.b64decode(encoded, validate=True)
    assert oracle == programs['B'].encode() and sha(oracle) == manifest['B']
    assert sha(programs['N'].encode()) == manifest['N']
    assert frozen('Read69.swift.in') == (w69/'Read69.swift.in').read_bytes()
    info, receipts = set(), {}
    result = read(w69/'result.json')
    for key in manifest['order']:
        path = native/key/'state.json'
        record = read(path)
        assert record['status']=='done' and record['pid']==result['runs'][key]['pid']
        assert read(native/key/'launch.json')['result']['process']['processIdentifier']==record['pid']
        expected = manifest['N' if key[0]=='A' else 'B']
        for phase in ['ready69','final69']:
            row = record[phase]
            assert row['arm']==key[0] and row['shas']==[expected]
            assert row['lights']==2 and row['capacity']==16 and len(row['slotBits'])==64
            if phase=='ready69': assert sorted(row['byBall'].values())==list(range(16))
            info.add((row['geometry'],row['fragment']))
        assert 'guardCombo' in record['lightState'] and 'effective: true' in record['lightState']
        receipts[key]=dict(pid=record['pid'],stateSHA=sha(path.read_bytes()),surface=expected)
    (geometry,fragment), = info
    meta=dict(geometry=geometry,fragment=fragment)
    (tmp/'receipt.json').write_text(json.dumps(meta))
    (tmp/'expected').write_bytes(oracle)
    for key in ['N','M']: (tmp/key).write_bytes(programs[key].encode())
    (tmp/'other').write_bytes((Path('output/local-test-runs/2d8c258a1b5f4254a69884a1d8257059/evidence/B3-W.surface')).read_bytes())
    return dict(job=job.name,receipts=receipts,**meta,N=manifest['N'],B=manifest['B'])

def until(text, start, end):
    i = text.index(start)
    return text[i:text.index(end,i)]
def dependencies():
    # Exact production declarations and policy code. No mocked isEnabled or digest.
    scene = (core/'AngleTrainingScene.swift').read_text()
    field = (core/'StaticClothIrradiance.swift').read_text()
    support = (core/'DailyClothSupportExperiment.swift').read_text()
    return '\n'.join(['import Foundation','import CryptoKit',
        Path('CuePhys/Data/Models/TablePreferencePage.swift').read_text(),
        until(scene,'enum TableRenderRecipe:', '\n}')+'\n}',
        until(support,'enum DailyClothSupportExperiment {','    struct Program {')+'}',
        field[field.index('enum ClothShadowProgram {'):]])

def overlay():
    # Future integration only. Default off. Never written to CuePhys.
    src = (core/'MobileReferenceLighting.swift').read_text()
    def edit(a,b):
        nonlocal src
        assert src.count(a)==1,a
        src=src.replace(a,b)
    edit('static func apply(to scene:AngleTrainingScene) {',
         'static func apply(to scene:AngleTrainingScene, enableR21: Bool = false) {')
    for slots in ['scene.contactOcclusion?.capacity ?? scene.allBallNodes.count','scene.allBallNodes.count']:
        call = 'refreshClothLighting(in: scene, ballCount: ' + slots
        edit(call+')',call+', enableR21: enableR21)')
    early='                    if material.shaderModifiers?[.surface]?.contains("_surface.emission.rgb = ") != true {'
    edit(early,'                    R21Cloth.recheck(material, in: scene, enabled: enableR21)\n'+early)
    head='static func refreshClothLighting(in scene: AngleTrainingScene, ballCount: Int,'
    edit(head,head+' enableR21: Bool = false,')
    start='                var contactSource = mods[.surface] ?? "#pragma body"'
    edit(start,'                var streamedR21 = false\n                var filterR21: Bool?\n'+start)
    old='''                        if StreamingClothIrradiance.isEnabled(for: scene.tablePreferencePage,
                                supportsFloatFiltering: MTLCreateSystemDefaultDevice()?.supports32BitFloatFiltering),'''
    edit(old,'''                        filterR21 = MTLCreateSystemDefaultDevice()?.supports32BitFloatFiltering
                        if StreamingClothIrradiance.isEnabled(for: scene.tablePreferencePage,
                                supportsFloatFiltering: filterR21),''')
    edit('                            mods[.surface] = streamed\n',
         '                            mods[.surface] = streamed\n                            streamedR21 = true\n')
    end='                }\n            }\n        }\n        #if DEBUG\n        if installedStaticField'
    edit(end,'                }\n'+(here/'attach.swift.in').read_text()+end[len('                }\n'):])
    assert src.index('applyTrainingBrightness(to: m)',src.index(head)) < src.index('R21Cloth.prepare')
    assert src.count('R21Cloth.prepare')==1
    assert src.index('R21Cloth.recheck') < src.index('if needsClothLighting')
    return src

def check():
    with tempfile.TemporaryDirectory(dir=here) as name:
        tmp = Path(name)
        report = evidence(tmp)
        deps = dependencies()
        (tmp/'Deps.swift').write_text(deps)
        text = (here/'R21Cloth.swift').read_text()
        assert 'base64' not in text.lower() and 'for(int panel=0;panel<2;++panel) {\n // 64 samples' not in text
        assert (tmp/'expected').read_text() not in text
        host = overlay()
        subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG','-'],input=host.encode(),check=True)
        report['overlaySHA']=sha(host.encode())
        report['dependenciesSHA']=sha(deps.encode())
        report['sourceSHA']={n:sha((here/n).read_bytes()) for n in ['R21Cloth.swift','R21Material.swift','SceneFixture.swift.in','main.swift','attach.swift.in','check.py']}
        (tmp/'Fixture.swift').write_text((here/'SceneFixture.swift.in').read_text())
        sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
        for flags in [[],['-D','DEBUG']]:
            subprocess.run(['xcrun','swiftc','-frontend','-typecheck','-target','arm64-apple-ios17.0',
                            '-swift-version','5','-sdk',sdk,'-module-cache-path',tmp/'cache',
                            '-suppress-warnings',*flags,tmp/'Deps.swift',tmp/'Fixture.swift',
                            here/'R21Cloth.swift',here/'R21Material.swift'],check=True)
        report['adapterTypecheck']=['iOS SDK, project stand-ins, DEBUG','iOS SDK, project stand-ins, release conditions']
        # A second compiled binary deliberately corrupts one coefficient.
        for drift in [False,True]:
            swift = text.replace('>.05f;', '>.06f;') if drift else text
            assert (swift!=text)==drift
            (tmp/'R21Cloth.swift').write_text(swift)
            exe=tmp/'probe'
            subprocess.run(['xcrun','swiftc','-swift-version','5','-module-cache-path',tmp/'cache',
                            tmp/'Deps.swift',tmp/'R21Cloth.swift',here/'main.swift','-o',exe],check=True)
            passed=json.loads(subprocess.check_output([exe,tmp]+(['--drift'] if drift else []),cwd=tmp))
            if drift: report['corruption']=passed
            else:
                actual=(tmp/'generated').read_bytes()
                assert actual==(tmp/'expected').read_bytes()
                report.update(bytes=len(actual),generatedSHA=sha(actual),checks=passed)
        print('Compiled Swift output equals W69, bytes',report['bytes'],'checks',len(report['checks']),'+ drift')
        (here/'verified.json').write_text(json.dumps(report,indent=2)+'\n')

if __name__=='__main__': check()
