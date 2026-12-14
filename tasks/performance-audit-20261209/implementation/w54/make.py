"""Construct a matched controller from the W50 uninstrumented input. No checkout files are edited."""
import json,sys,os,subprocess,shutil,plistlib
from pathlib import Path
sys.path.insert(0,'scripts')
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base.parent/'w50'))
import mac_mini_queue as q
from patch import view,vm,page,diff,sub
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
prior=Path(sys.argv[3]).resolve()
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
assert not (home/'run.txt').exists()
(home/'run.txt').write_text(str(ev.parent)+'\n')
# Isolated W54 replay on a frozen copy. Keep the W53 gesture clocks.
read=lambda p:json.loads(p.read_bytes())
for f in base.glob('*.py'):shutil.copy2(f,ev/f.name)
parent=Path(Path('output/performance-daily-wave50-20261213/run.txt').read_text().strip())/'evidence'
for d,files in [(parent,['integration.patch']),(prior,['before.json','route.patch','handoff.patch','equal.patch','measurement.patch'])]:
    for k in files:
        assert q.digest(d/k)==read(d.parent/'run.json')['evidence_sha256'][k]
before=q.working_files(Path.cwd(),q.ROOTS)
prev=json.loads((prior/'before.json').read_bytes())
def app(d):return {k:v for k,v in d.items() if k.startswith(('CuePhys/','CuePhys.xcodeproj/','Packages/'))}
drift=[k for k in set(app(before))|set(app(prev)) if prev.get(k)!=before.get(k)]
allow=['CuePhys.xcodeproj/project.pbxproj','CuePhys/App/AppRouter.swift','CuePhys/App/CueLanguageEnvironment.swift','CuePhys/App/MainTabView.swift','CuePhys/App/RootView.swift','CuePhys/Core/Localization/CueLanguage.swift','CuePhys/Core/Localization/CueLanguagePilot.json','CuePhys/Features/Profile/Views/ProfileView.swift','CuePhys/Features/Profile/Views/SettingsView.swift','CuePhys/Features/Training/Views/ActiveTrainingView.swift','CuePhys/Features/Training/Views/TrainingHomeView.swift']
assert not set(drift)-set(allow),drift
(ev/'drift.json').write_text(json.dumps(sorted(drift),indent=1))
(ev/'before.json').write_text(json.dumps(before,sort_keys=True))
for rel,row in before.items():
    f=src/rel
    f.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(Path(rel),f)
    f.chmod(0o755 if row['executable'] else 0o644)
def apply(p):
    # The project file was regenerated. Reapply the identical signing substitutions by key.
    if p.name in ('measurement.patch','timing.patch'):
        project='CuePhys.xcodeproj/project.pbxproj'
        body=p.read_text()
        left,rest=body.split('--- a/'+project+'\n')
        right=rest[rest.index('--- a/'): ]
        p=ev/('app-'+p.name)
        p.write_text(left+right)
        b=(src/project).read_text()
        if p.name=='app-measurement.patch':
            b=sub(b,'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys','PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.w52cchecks',8)
            b=sub(b,'CODE_SIGN_ENTITLEMENTS = "$(CUEPHYS_ENTITLEMENTS)";','CODE_SIGN_ENTITLEMENTS = "";',2)
        else:
            b=sub(b,'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.w52cchecks','PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.w53checks',8)
        (src/project).write_text(b)
    subprocess.run(['/usr/bin/patch','-p1','-s','-f','-i',str(p.resolve())],cwd=src,check=True)
apply(parent/'integration.patch')
for k in ('route','handoff','equal','measurement'):apply(prior/(k+'.patch'))
expected={**before,**read(home.parent.parent/'performance-daily-wave52-20261213/equal/delta.json')}
snapshot=q.working_files(src,q.ROOTS)
project='CuePhys.xcodeproj/project.pbxproj'
assert [f for f in set(snapshot)|set(expected) if expected.get(f)!=snapshot.get(f) and f!=project]==[]
prior53=read(base.parent/'w53/identity.json')
assert q.digest(base.parent/'w52/gesture.patch')==prior53['gesture']
assert q.digest(base.parent/'w53/timing.patch')==prior53['timing']
apply(base.parent/'w52/gesture.patch')
out=home/'gesture'
out.mkdir()
(out/'run.txt').write_text(str(ev.parent)+'\n')

apply(base.parent/'w53/timing.patch')
tests='CuePhysUITests/V52DailyClearanceUITests.swift'
files=[view,project,'CuePhys/Resources/Info.plist',tests]
old={k:(src/k).read_text() for k in files}
d=read(home.parent.parent/'performance-daily-wave53-20261213/gesture/delta.json')
assert all(q.digest(src/f)==v['sha256'] for f,v in d.items() if f!=project)
for f in files[1:]:
    b=old[f].replace('w53checks','w54checks').replace('球迹 W53','球迹 W54')
    if f==tests:
        b=sub(b,'            sleep(4)\n            let frame=stage.frame','            print("W54 trace arm")\n            sleep(15)\n            let frame=stage.frame')
    (src/f).write_text(b)
(ev/'diff.patch').write_text(''.join(diff(old[k],(src/k).read_text(),k)for k in files))
(ev/'delta.json').write_text(json.dumps({k:v for k,v in q.working_files(src,q.ROOTS).items() if before.get(k)!=v},sort_keys=True))
cmd=['make','-f',str(Path('scripts/Makefile').resolve()),'_test','PROJECT_FLAG=-project '+str(src/'CuePhys.xcodeproj'),'SCHEME=CuePhysUITour','BUILD_DIR='+str(work/'build'),'DERIVED_DATA='+str(work/'DerivedData'),'TEST_DESTINATION=platform=iOS,id='+uid,'ONLY_TESTING=CuePhysUITests/V52DailyClearanceUITests/testW51PhysicalPan','TEST_CODE_COVERAGE=NO','TEST_BUILD_SETTINGS=-jobs 7 ARCHS=arm64 CODE_SIGN_STYLE=Automatic']
(out/'common.json').write_text(json.dumps(cmd))
cmd+=['TEST_ACTION=build-for-testing','TEST_LOG='+str(out/'build.log'),'TEST_JUNIT='+str(out/'build.xml')]
with (out/'make.log').open('w') as log:subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
print('Built gesture method',flush=True)
