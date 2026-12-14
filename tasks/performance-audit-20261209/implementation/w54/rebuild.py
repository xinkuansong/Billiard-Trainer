"""Reuse the isolated checkout and DerivedData to build changed parts only."""
from pathlib import Path
import sys,json,subprocess,re,hashlib,shutil,difflib
base=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
mode=sys.argv[2]
out=home/mode/'gesture'
out.mkdir(parents=True,exist_ok=True)
orig=home/'trace/gesture'
work=Path((orig/'run.txt').read_text().strip())/'work'
src=work/'source'
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
tests='CuePhysUITests/V52DailyClearanceUITests.swift'
view='CuePhys/Core/Scene/AngleSceneView.swift'
f=src/tests
read=lambda p:json.loads(p.read_bytes())
shutil.copy2(orig/'run.txt',out/'run.txt')
shutil.copy2(orig/'common.json',out/'common.json')
initial=read(work.parent/'evidence/delta.json')
if mode!='core':assert digest(src/view)==initial[view]['sha256']
if mode=='system':
    assert digest(f)==initial[tests]['sha256']
    old=f.read_text();(out/'test.before').write_text(old)
    args=json.loads(re.search(r'app.launchArguments = (\["-AppleLanguages".*?\]) \+ \(mode',old).group(1))
    args.append('-daily.directRenderingTrial')
    assert all(k in args for k in ['-w51Gesture','-v50.inMemoryStore','-v53.authenticatedProfileFixture'])
    (out/'args.json').write_text(json.dumps(args))
    a,b=old.split('func testW51PhysicalPan() throws {')
    assert b.count('            app.launch()')==1
    b=b.replace('            app.launch()','''            print("W54 wait traced app")
            guard app.wait(for: .runningForeground, timeout: 75) else { XCTFail("Profiler did not launch isolated app"); return }''')
    b=b.replace('            sleep(15)','            sleep(4)')
    new=a+'func testW51PhysicalPan() throws {'+b
    f.write_text(new)
    (out/'driver.patch').write_text(''.join(difflib.unified_diff(old.splitlines(True),new.splitlines(True),'a/'+tests,'b/'+tests)))
elif mode=='feedback':
    from candidate import apply
    apply(src,out,read(home/'system/gesture/sources.json'))
    shutil.copy2(home/'system/gesture/args.json',out/'args.json')
elif mode=='core':
    from core import apply
    apply(src,out,read(home/'feedback/gesture/sources.json'))
    shutil.copy2(home/'system/gesture/args.json',out/'args.json')
else:raise ValueError(mode)
(out/'sources.json').write_text(json.dumps({k:digest(src/k)for k in initial},indent=1))
cmd=read(out/'common.json')+['TEST_ACTION=build-for-testing','TEST_LOG='+str(out/'build.log'),'TEST_JUNIT='+str(out/'build.xml')]
with (out/'make.log').open('w')as log: subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
app=work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app/CuePhys'
print(digest(app))
(out/'binary.txt').write_text(digest(app)+'\n')
