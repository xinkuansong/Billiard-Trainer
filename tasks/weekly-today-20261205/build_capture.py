import argparse, json, pathlib, subprocess, sys
p=argparse.ArgumentParser(); p.add_argument('--work',required=True); p.add_argument('--evidence',required=True); a=p.parse_args()
w=pathlib.Path(a.work); e=pathlib.Path(a.evidence)
repo=pathlib.Path('/Users/song/projects/13.billiard_trainer')
cmd=['make','-f',str(repo/'scripts/Makefile'),'test','TEST_ACTION=build',
     'TEST_DESTINATION=generic/platform=iOS Simulator','BUILD_DIR='+str(w),
     'DERIVED_DATA='+str(w/'DerivedData'),'TEST_LOG='+str(e/'build.log'),
     'TEST_JUNIT='+str(e/'build.xml'),
     'TEST_BUILD_SETTINGS=ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO -jobs 4']
(e/'build-command.json').write_text(json.dumps(cmd))
with (e/'make.log').open('w') as log:
    subprocess.run(cmd,cwd=repo,stdout=log,stderr=subprocess.STDOUT,check=True)
app=w/'DerivedData/Build/Products/Debug-iphonesimulator/CuePhys.app'
for role in ['compact-phone-floor','notch-phone']:
    subprocess.run([sys.executable,str(repo/'scripts/simulator_fleet.py'),'run','--role',role,'--task','weekly-today-'+role,'--',sys.executable,str(repo/'tasks/weekly-today-20261205/capture.py'),'--udid','{udid}','--out',str(e/role),'--app',str(app)],cwd=repo,check=True)
(e/'result.json').write_text(json.dumps({'build':'passed','captureRoles':['compact-phone-floor','notch-phone']}))
