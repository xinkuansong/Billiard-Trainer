import sys, json, subprocess, hashlib, plistlib, os
from pathlib import Path
root=Path('/Users/song/projects/13.billiard_trainer')
work,evidence=map(Path,sys.argv[1:])
sys.path.insert(0,str(root/'scripts'))
from mac_mini_queue import working_files,copy_file
source=work/'source'; source.mkdir()
roots=['CuePhys','CuePhysLiveActivity','CuePhysTests','CuePhysUITests','Packages','Config','scripts','project.yml','.gitattributes']
before=working_files(root,roots)
for rel in before:
 dst=source/rel;dst.parent.mkdir(parents=True,exist_ok=True);copy_file(root/rel,dst)
if before != working_files(root,roots): raise RuntimeError('Source changed during capture')
(evidence/'inputs.json').write_text(json.dumps(before,ensure_ascii=False,indent=2))
secret=source/'Config/Secrets.xcconfig'
assert not secret.exists()
copy_file(root/'Config/Secrets.xcconfig',secret);secret.chmod(0o600)
with (evidence/'generate.log').open('w') as out:
 subprocess.run(['xcodegen','generate','--spec',str(source/'project.yml')],cwd=source,stdout=out,stderr=subprocess.STDOUT,check=True)
cmd=['make','-f',str(source/'scripts/Makefile'),'_test','TEST_ACTION=build','TEST_CONFIGURATION=Release','SCHEME=CuePhys',f'BUILD_DIR={work}',f'DERIVED_DATA={work}/DerivedData',f'TEST_LOG={evidence}/build.log',f'TEST_JUNIT={evidence}/build-parser.xml',f'TEST_RESULT_BUNDLE={evidence}/build.xcresult','TEST_DESTINATION=generic/platform=iOS','TEST_BUILD_SETTINGS=ARCHS=arm64 -jobs 4 -allowProvisioningUpdates']
(evidence/'command.json').write_text(json.dumps(cmd,indent=2))
with (evidence/'driver.log').open('w') as out:
 code=subprocess.call(cmd,cwd=source,stdout=out,stderr=subprocess.STDOUT)
if code: raise SystemExit(code)
app=work/'DerivedData/Build/Products/Release-iphoneos/CuePhys.app'
for script,name in [('verify_release_identity.py','identity.json'),('verify_model_packaging.py','packaging.log')]:
 flag='--app' if name=='identity.json' else '--bundle'
 with (evidence/name).open('w') as out:
  subprocess.run(['python3',str(source/'scripts'/script),flag,str(app)],stdout=out,stderr=subprocess.STDOUT,check=True)
info=plistlib.loads((app/'Info.plist').read_bytes())
(evidence/'result.json').write_text(json.dumps({'status':'built-and-packaging-verified','configuration':'Release','bundleID':info['CFBundleIdentifier'],'executableSHA256':hashlib.sha256((app/info['CFBundleExecutable']).read_bytes()).hexdigest(),'app':str(app),'sourceFiles':len(before),'installed':False},indent=2))
print('Release build and packaging checks passed',flush=True)
