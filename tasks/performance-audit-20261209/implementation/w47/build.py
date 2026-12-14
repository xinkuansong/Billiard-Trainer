from pathlib import Path
import sys,os,shutil,hashlib,json,subprocess,plistlib
sys.path.insert(0,'scripts')
import mac_mini_queue as q
original=Path(sys.argv[1]).resolve()
uid,bid=sys.argv[2:4]
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
base=Path(__file__).resolve().parent
home=Path(sys.argv[4]).resolve()
(home/'run.txt').write_text(str(ev.parent)+'\n')
print(ev)
shutil.copy2(__file__,ev/'build.py')
known=json.loads((original.parent/'run.json').read_text())['evidence_sha256']
def take(f):
    t=(original/f).read_bytes()
    assert hashlib.sha256(t).hexdigest()==known[f],f
    (ev/f).write_bytes(t)
    return t.decode()
args=json.loads(take('args.json'))
before=q.working_files(Path.cwd(),q.ROOTS)
old=json.loads((original/'before.json').read_bytes())
print('base changed:',[k for k in set(old)|set(before) if before.get(k)!=old.get(k)][:15])
for rel,row in before.items():
    target=src/rel
    target.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(Path(rel),target)
    target.chmod(0o755 if row['executable'] else 0o644)
assert q.working_files(src,q.ROOTS)==before
(ev/'before.json').write_text(json.dumps(before,sort_keys=True))
def patch(rel,needle,new,n=1):
    path=src/rel
    t=path.read_text()
    assert t.count(needle)==n,(rel,needle,t.count(needle))
    path.write_text(t.replace(needle,new))
proj='CuePhys.xcodeproj/project.pbxproj'
patch(proj,'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys','PRODUCT_BUNDLE_IDENTIFIER = '+bid,8)
patch(proj,'CODE_SIGN_ENTITLEMENTS = "$(CUEPHYS_ENTITLEMENTS)";','CODE_SIGN_ENTITLEMENTS = "";',2)
plist='CuePhys/Resources/Info.plist'
patch(plist,'$(WECHAT_APP_ID)','w47checks',2)
patch(plist,'<key>CFBundleDisplayName</key>\n\t<string>CuePhys</string>','<key>CFBundleDisplayName</key>\n\t<string>球迹 W47 核对</string>')
scene='CuePhys/Core/Scene/AngleTrainingScene.swift'
view='CuePhys/Core/Scene/AngleSceneView.swift'
close='CuePhys/Core/Geometry/AimCloseupCoords.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'

from patch import prepare
for name in ('candidate.py','candidate.patch','patch.py','Replay.swift'):
    shutil.copy2(base/name,ev/name)
prepare(src,original,patch,base,ev)
after=q.working_files(src,q.ROOTS)
changed={k:v for k,v in after.items() if before[k]!=v}
assert set(changed)=={proj,plist,view,vm,page,'CuePhys/Core/Components/BTAimWheel.swift','CuePhys/Core/Components/BTAimCloseupHUD.swift'}
(ev/'delta.json').write_text(json.dumps(changed,sort_keys=True))
dd=work/'DerivedData'
cmd=['make','-f',str(Path('scripts/Makefile').resolve()),'build','PROJECT_FLAG=-project '+str(src/'CuePhys.xcodeproj')+' -jobs 7','SCHEME=CuePhys','BUILD_DIR='+str(work/'build'),'DERIVED_DATA='+str(dd),'TEST_DESTINATION=platform=iOS,id='+uid]
print(cmd)
with (ev/'build.log').open('w') as log:
    subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
app=dd/'Build/Products/Debug-iphoneos/CuePhys.app'

out=app
subprocess.run(['codesign','--verify','--deep','--strict',out],check=True)
info=plistlib.loads((out/'Info.plist').read_bytes())
assert info['CFBundleIdentifier']==bid and info['CFBundleDisplayName']=='球迹 W47 核对'
ent=plistlib.loads(subprocess.check_output(['codesign','-d','--entitlements',':-',out]))
assert ent['application-identifier'].endswith('.'+bid) and not ent.get('com.apple.security.application-groups')
assert all(k==ent['application-identifier'] for k in ent.get('keychain-access-groups',[]))
summary={k:info[k] for k in ('CFBundleIdentifier','CFBundleDisplayName','CFBundleVersion','CFBundleShortVersionString')}
summary['digest']=q.digest(out/'CuePhys')
summary['changedAfterSnapshot']=[k for k,v in q.working_files(Path.cwd(),q.ROOTS).items() if before.get(k)!=v]
(ev/'summary.json').write_text(json.dumps(summary,ensure_ascii=False))
print(summary)
