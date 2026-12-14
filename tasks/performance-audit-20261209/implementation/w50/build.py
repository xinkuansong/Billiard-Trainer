"""W50: prepare a clean candidate and an independently removable, signed device probe."""
import json,sys,os,subprocess,shutil,plistlib
from pathlib import Path
sys.path.insert(0,'scripts')
import mac_mini_queue as q
from patch import base,view,vm,page,candidate,trial,diff,sub
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
prior=Path(sys.argv[3]).resolve()
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
assert not (home/'run.txt').exists()
(home/'run.txt').write_text(str(ev.parent)+'\n')
for f in list(base.glob('*.in'))+[Path(__file__),base/'patch.py']:
    shutil.copy2(f,ev/f.name)
for k in ('args.json','build.inc'):
    assert q.digest(prior/k)==json.loads((prior.parent/'run.json').read_text())['evidence_sha256'][k]
w49=base.parent/'w49'
assert q.digest(w49/'integration.patch')==json.loads((w49/'builds.json').read_text())['stage']['patch']
before=q.working_files(Path.cwd(),q.ROOTS)
(ev/'before.json').write_text(json.dumps(before,sort_keys=True))
for rel,row in before.items():
    f=src/rel
    f.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(Path(rel),f)
    f.chmod(0o755 if row['executable'] else 0o644)
assert q.working_files(src,q.ROOTS)==before
subprocess.run(['/usr/bin/patch','-p1','-f','-i',str(w49/'integration.patch')],cwd=src,check=True)
files=[view,vm,page]
old=[(src/k).read_text() for k in files]
clean=candidate(*old)
(ev/'w50.patch').write_text(''.join(diff(a,b,f) for f,a,b in zip(files,old,clean)))
for f,s in zip(files,clean): (src/f).write_text(s)
cleanFiles=q.working_files(src,q.ROOTS)
(ev/'clean.json').write_text(json.dumps({k:v for k,v in cleanFiles.items() if before[k]!=v},sort_keys=True))
(ev/'integration.patch').write_text(''.join(diff(Path(k).read_text(),(src/k).read_text(),k) for k in sorted(cleanFiles) if before[k]!=cleanFiles[k]))
v,m,p=clean
v,p=trial(v,p)
(src/view).write_text(v)
(src/page).write_text(p)
def edit(k,a,b,n):
    f=src/k
    f.write_text(sub(f.read_text(),a,b,n))
proj='CuePhys.xcodeproj/project.pbxproj'
plist='CuePhys/Resources/Info.plist'
edit(proj,'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys','PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.w50checks',8)
edit(proj,'CODE_SIGN_ENTITLEMENTS = "$(CUEPHYS_ENTITLEMENTS)";','CODE_SIGN_ENTITLEMENTS = "";',2)
edit(plist,'$(WECHAT_APP_ID)','w50checks',2)
edit(plist,'<key>CFBundleDisplayName</key>\n\t<string>CuePhys</string>','<key>CFBundleDisplayName</key>\n\t<string>球迹 W50 接入</string>',1)
(ev/'measurement.patch').write_text(''.join(diff(a,(src/f).read_text(),f) for f,a in zip(files+[proj,plist],[*clean,Path(proj).read_text(),Path(plist).read_text()])))
args=json.loads((prior/'args.json').read_text())+['-daily.directRenderingTrial']
(ev/'args.json').write_text(json.dumps(args))
dd=work/'DerivedData'
out=home
(ev/'build.inc').write_text((prior/'build.inc').read_text().replace('com.youbilliards.w49checks','com.youbilliards.w50checks'))
exec((ev/'build.inc').read_text(),globals())
