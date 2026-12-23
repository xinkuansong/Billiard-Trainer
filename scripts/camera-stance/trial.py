"""Build the Daily Clearance-only trial in a lifecycle-owned copy."""
import json, os, plistlib, re, shutil, subprocess, sys
from pathlib import Path
root = Path.cwd()
pkg = Path(__file__).resolve().parent
sys.path.insert(0,str(root/'scripts'))
from mac_mini_queue import working_files, ROOTS, copy_file, tree_files, snapshot
work = Path(os.environ['QIUJI_TEST_WORK'])
evidence = Path(os.environ['QIUJI_TEST_EVIDENCE'])
src = work/'inputs'
kernel = Path('CuePhys/Core/Scene/P01CameraMotion.swift')
mode = sys.argv[1]
logic_only = mode in ('pure', 'pure-b', 'pure-mid', 'pure-look', 'compare')
look = mode in ('device-look', 'pure-look')
midpoint = look or mode in ('device-mid', 'pure-mid')
def run(*args, cwd=src):
    subprocess.run(args, check=True, cwd=cwd)

def prepare():
    files = working_files(root,ROOTS) if not logic_only else {f: None for f in [
        str(kernel), 'CuePhys/Core/Scene/CameraRig.swift',
        'CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift']}
    for f in files:
        (src/f).parent.mkdir(exist_ok=True,parents=True)
        copy_file(root/f,src/f)
    if not logic_only:
        assert files == tree_files(src) == working_files(root,ROOTS)
    run('patch','-p1','-F','0','-i',str(pkg/'stance.patch'))
    if look:
        run('patch','-p1','-F','0','-i',str(pkg/'observe.patch'))
    if midpoint or mode in ('sim', 'device-b', 'pure-b'):
        def inject(path, marker, extra, suffix=''):
            body = path.read_text()
            assert body.count(marker) == 1
            path.write_text(body.replace(marker, extra+marker)+suffix)
        pace = (pkg/'Pace.swift').read_text()
        if midpoint:
            assert pace.count('let scale = bScale') == 1
            pace = pace.replace('let scale = bScale',
                                'let scale = (aScale + bScale) / 2')
        inject(src/kernel, '                        seconds += brake?.seconds ?? 0', pace)
    if logic_only:
        return
    if mode == 'sim':
        inject(src/'CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift',
               '        scene.cameraRig?.dailyStanceTrial =', '''
        #if DEBUG && targetEnvironment(simulator)
        if scene.tablePreferencePage == .dailyClearance && ProcessInfo.processInfo.arguments.contains("-stanceMovie") {
            Task { @MainActor [weak self] in await self?.recordStancePaces() }
        }
        #endif
''', (pkg/'Movie.swift').read_text())
    test = src/'CuePhysTests/P01CameraMotionTests.swift'
    with test.open('a') as stream:
        stream.write('\n'+(pkg/'StanceTests.swift').read_text())
    manifest = tree_files(src)
    (evidence/'sources.json').write_text(json.dumps(manifest,sort_keys=True))
    print('Patched kernel',manifest[str(kernel)],flush=True)
    if mode == 'snapshot':
        bundle = Path(sys.argv[2]).resolve()
        m = snapshot(src,bundle,dirty=True,quiescent=True)
        assert m['files'] == manifest
        print(m['snapshot_id'],len(manifest))

def pure():
    # Only the three scalar constants referenced by the macOS camera kernel.
    (src/'constants.swift').write_text('''enum CueClearance {
        static let tipOffset: Float = 0.028575 + 0.001
        static let tipRadius: Float = 0.011 / 2
    }
    enum CueStroke { static let addressPull: Float = 0.003 }
    ''')
    if mode == 'compare':
        (src/'main.swift').write_text((pkg/'Compare.swift').read_text())
        run('xcrun','swiftc',str(kernel),'constants.swift','main.swift','-o','compare')
        run('./compare',str(Path(sys.argv[2]).resolve()))
        return
    reg = (root/'CuePhysTests/P01CameraMotionTests.swift').read_text()
    timing = reg[reg.index('final class P01CameraTimingV74Tests'):reg.index('final class P01PreparedFramingEquivalenceTests')]
    count = 14
    if look:
        # Exercise the same nine geometry and restoration tests with both clocks.
        tests = reg[reg.index('final class P01CameraMotionTests'):reg.index('    @MainActor func testPocketPreviewSubject')]+ '}\n'
        natural, n = re.subn(r'(P01CameraMotion\.PocketPreview\(from: [^;]*?animated: (?:true|false))\)',
                              r'\1, natural: true)',tests)
        assert n == 13
        timing += tests + natural.replace('class P01CameraMotionTests', 'class NaturalPreviewTests')
        timing += (pkg/'ObserveTests.swift').read_text()
        count += 20
    (src/'main.swift').write_text('import Foundation\nimport XCTest\nimport simd\n'+timing+'''
    let suite = XCTestSuite(name: "Stance timing")
    suite.addTest(XCTestSuite(forTestCaseClass: StanceTests.self))
    suite.addTest(XCTestSuite(forTestCaseClass: P01CameraTimingV74Tests.self))
    #if STANCE_LOOK
    suite.addTest(XCTestSuite(forTestCaseClass: P01CameraMotionTests.self))
    suite.addTest(XCTestSuite(forTestCaseClass: NaturalPreviewTests.self))
    #endif
    suite.run()
    let result = suite.testRun!
    print("Executed",result.executionCount,"failures",result.totalFailureCount,"skipped",result.skipCount)
    exit(result.executionCount == '''+str(count)+''' && result.totalFailureCount == 0 && result.skipCount == 0 ? 0 : 1)
    ''')
    dev = subprocess.check_output(['xcode-select','-p'],text=True).strip()+'/Platforms/MacOSX.platform/Developer'
    flag = 'STANCE_MID' if midpoint else 'STANCE_B' if mode == 'pure-b' else None
    flags = ['-D', flag] if flag else []
    if look:
        flags += ['-D','STANCE_LOOK']
    run('xcrun','swiftc',*flags,'-I',dev+'/usr/lib','-F',dev+'/Library/Frameworks','-L',dev+'/usr/lib',
        '-Xlinker','-rpath','-Xlinker',dev+'/Library/Frameworks','-Xlinker','-rpath','-Xlinker',dev+'/usr/lib',
        str(kernel),'constants.swift',str(pkg/'StanceTests.swift'),'main.swift','-o','tests')
    run('./tests')

def build():
    version = {'device-b': '1222', 'device-mid': '1223', 'device-look': '1224'}.get(mode, '1221')
    name = '球迹自然切镜'
    bid = 'com.youbilliards.cuephys.stance1221'
    if mode == 'sim':
        bid = 'com.youbilliards.cuephys.stancepace'
    proj = src/'CuePhys.xcodeproj/project.pbxproj'
    proj.write_text(proj.read_text().replace('PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys',
                                            'PRODUCT_BUNDLE_IDENTIFIER = '+bid))
    info = src/'CuePhys/Resources/Info.plist'
    p = plistlib.loads(info.read_bytes())
    p['CFBundleDisplayName'] = name
    p.pop('CFBundleURLTypes',None)
    p['CFBundleVersion'] = version
    info.write_bytes(plistlib.dumps(p))
    cfg = src/'Config/Debug.xcconfig'
    cfg.write_text(cfg.read_text().replace('CUEPHYS_ENTITLEMENTS = Config/WeChat.entitlements','CUEPHYS_ENTITLEMENTS = '))
    with (evidence/'build.log').open('w') as log:
        subprocess.run(['make','-f','scripts/Makefile','build','TEST_DESTINATION=generic/platform=iOS'+(' Simulator' if mode == 'sim' else ''),
            'DERIVED_DATA='+str(work/'DD'),f'PROJECT_FLAG=-project CuePhys.xcodeproj -jobs 5 CURRENT_PROJECT_VERSION={version} COMPILER_INDEX_STORE_ENABLE=NO GCC_GENERATE_DEBUGGING_SYMBOLS=NO DEBUG_INFORMATION_FORMAT= SWIFT_SERIALIZE_DEBUGGING_OPTIONS=NO'],
            check=True,cwd=src,stdout=log,stderr=subprocess.STDOUT)
    app = evidence/'CuePhys.app'
    target = 'iphonesimulator' if mode == 'sim' else 'iphoneos'
    shutil.copytree(work/f'DD/Build/Products/Debug-{target}/CuePhys.app',app,copy_function=copy_file,symlinks=True)
    run('codesign','--verify','--strict','--deep',str(app))
    p = plistlib.loads((app/'Info.plist').read_bytes())
    assert p['CFBundleIdentifier']==bid and p['CFBundleDisplayName']==name and p['CFBundleVersion']==version
    assert 'CFBundleURLTypes' not in p and (app/'Assets.car').stat().st_size>10000
    print(app, name, bid, p['CFBundleVersion'],flush=True)

assert logic_only or mode in ('snapshot','device','device-b','device-mid','device-look','sim')
prepare()
if logic_only: pure()
if not logic_only and mode != 'snapshot': build()
