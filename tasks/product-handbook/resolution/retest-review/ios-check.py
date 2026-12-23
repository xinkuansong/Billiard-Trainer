from pathlib import Path
import shlex, subprocess, tempfile, zipfile,sys
d=Path(__file__).resolve().parent
release='release' in sys.argv
failed=[]
sdk=Path(subprocess.check_output(['xcrun','--sdk','iphonesimulator','--show-sdk-path'],text=True).strip())
changed=set((d/'changed.txt').read_text().splitlines())
pkg=Path('Packages/CuePhysWeChat')
def check(target,command):
    with (d/(('release-' if release else 'native-')+target+'.log')).open('w') as f:
        result=subprocess.run(command,stdout=f,stderr=f)
    print(target,result.returncode,flush=True)
    if result.returncode:failed.append(target)
    return result.returncode
def inputs(target):
    args=[]
    for path in sorted(Path(target).rglob('*.swift')):
        if path.as_posix() in changed:args.append('-primary-file')
        args.append(str(path))
    return args
with tempfile.TemporaryDirectory(prefix="lang570-typecheck-") as tmp:
    f=Path(tmp)
    prefix='WechatOpenSDK.xcframework/ios-arm64_x86_64-simulator/'
    with zipfile.ZipFile(pkg/'Artifacts/WechatOpenSDK.xcframework.zip') as z:
        for p in z.namelist():
            if p.startswith(prefix) and p.endswith(('.modulemap','.h')):z.extract(p,f)
    common=['-sdk',str(sdk),'-target','arm64-apple-ios17.0-simulator','-swift-version','5','-D','DEBUG','-parse-as-library','-module-cache-path',tmp+'/cache','-F',str(f/prefix),'-I',tmp,'-F',str(sdk/'Developer/Library/Frameworks'),'-F',str(sdk.parents[1]/'Library/Frameworks'),'-I',str(sdk.parents[1]/'usr/lib')]
    if release: common.remove("-D");common.remove("DEBUG")
    driver=['xcrun','swiftc','-emit-module','-enable-testing',*common]
    job=shlex.split(subprocess.check_output(['xcrun','swiftc','-typecheck','-driver-print-jobs',*common,'CuePhys/Core/Localization/CueLanguage.swift'],text=True))
    flags=[v for i,k in enumerate(job) if k in ['-plugin-path','-external-plugin-path','-target-sdk-version','-target-sdk-name'] for v in job[i:i+2]]
    frontend=['xcrun','swiftc','-frontend','-typecheck',*flags,*common]
    if check('sdk',driver+['-module-name','CuePhysWeChat','-emit-module-path',tmp+'/CuePhysWeChat.swiftmodule',*map(str,(pkg/'Sources/CuePhysWeChat').glob('*.swift'))]):sys.exit(1)
    if not release and 'skipui' not in sys.argv:
        check('ui-typecheck',frontend+['-module-name','CuePhysUITests',*inputs('CuePhysUITests')])
    if 'skipapp' not in sys.argv:
        check('app-typecheck',frontend+['-module-name','CuePhys','-enable-testing',*inputs('CuePhys')])
    if 'tests' in sys.argv:
        if not check('interface',['xcrun','swiftc','-frontend','-emit-module','-experimental-skip-non-inlinable-function-bodies-without-types',*flags,*common,'-enable-testing','-module-name','CuePhys','-o',tmp+'/CuePhys.swiftmodule',*map(str,Path('CuePhys').rglob('*.swift'))]):
            check('unit-typecheck',frontend+['-module-name','CuePhysTests',*inputs('CuePhysTests')])
    print('scratch KiB:',subprocess.check_output(['du','-sk',tmp],text=True).split()[0])
if failed:sys.exit('failed: '+', '.join(failed))
