"""Run one new comparison in a local, leased, serial, isolated simulator build."""
import json,os,sys,subprocess,shutil
from pathlib import Path
sys.path.insert(0,'scripts')
import mac_mini_queue as q
if not __debug__:raise RuntimeError("assertions required")
here=Path(__file__).resolve().parent
p=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
w=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=w/'source'
files=q.working_files(Path.cwd(),q.ROOTS)
(p/'baseline.json').write_text(json.dumps(files,sort_keys=True))
for rel,row in files.items():
    target=src/rel
    target.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(Path(rel),target)
    target.chmod(0o755 if row['executable'] else 0o644)
assert q.working_files(src,q.ROOTS)==files
for rel,h in json.loads((here.parent/'load/data.json').read_text())['source']['checked'].items():
    if '/Physics/' in rel:assert q.digest(src/rel)==h
orig=src/'CuePhys/Core/Physics/QuarticSolver.swift'
t=src/'CuePhysTests/PhysicsPerformanceTests.swift'
assert 'PhysicsPerformanceTests.swift in Sources' in (src/'CuePhys.xcodeproj/project.pbxproj').read_text()
frozen=Path('output/local-test-runs/f49e3bd8ef4b4364989311bcb9461f57/evidence/main.swift')
assert q.digest(frozen)==json.loads((frozen.parent/'inputs.json').read_text())[str(frozen.resolve())]
data=frozen.read_text()
before=data.split('enum A {\n')[1].split('\n}\nenum B')[0]
after=data.split('enum B {\n')[1].split('\n}\nstruct Input')[0]
def once(s,x,y):
    assert s.count(x)==1,x[:55]
    return s.replace(x,y)
wrapper="""    nonisolated(unsafe) static var arcBaseline = true
    nonisolated(unsafe) static var arcCalls = 0
    static func boundedRealRoots(coefficients: [Double], maxTime: Double) -> [Double] {
        arcCalls += 1
        if arcBaseline { return originalArc(coefficients: coefficients, maxTime: maxTime) }
        return candidateArc(coefficients: coefficients, maxTime: maxTime)
    }
"""
clean=once(orig.read_text(),before,after)
(p/'candidate.swift.txt').write_text(clean)
# Route only the isolated caller. Keep the production solver and all pipe-grid inputs exact.
caller=src/'CuePhys/Core/Physics/CollisionDetector.swift'
assert q.digest(caller)==json.loads((here.parent/'four/evidence.json').read_text())['simulator']['files']['CollisionDetector']['frozen']
original=caller.read_text()
testCall=once(original,'QuarticSolver.boundedRealRoots(','ArcEndpointExperiment.boundedRealRoots(')
oracle=once(wrapper,'return originalArc(','return QuarticSolver.boundedRealRoots(')
caller.write_text(testCall+'\n#if DEBUG\nenum ArcEndpointExperiment {\n'+oracle+once(after,'func boundedRealRoots','func candidateArc')+'\n}\n#endif\n')
assert q.digest(orig)==json.loads((frozen.parent/'inputs.json').read_text())[str(orig.relative_to(src))]
subprocess.run([sys.executable,'scripts/verify_pocket_pipe_table.py'],cwd=src,check=True)
f=Path('tasks/performance-audit-20261209/implementation/w35/solve-test.swift.txt')
suite=f.read_text().replace('ContinuousAimWorker35Tests','ArcEndpointSolveTests').replace('EventDrivenEngine.oldSolve35','ArcEndpointExperiment.arcBaseline').replace('EventDrivenEngine.calls35','ArcEndpointExperiment.arcCalls').replace('Solve35','ArcCompare')
suite=once(suite,'defer { ArcEndpointExperiment.arcBaseline = false }','defer { ArcEndpointExperiment.arcBaseline = true }')
suite=once(suite,'for j in 0..<32 {','''for i in 0..<40 {
            let noise = i % 5 == 0
            let j = noise ? i/5 : i-i/5-1''')
suite=once(suite,'try run(oldFirst,input), second = try run(!oldFirst,input)','try run(noise || oldFirst,input), second = try run(noise || !oldFirst,input)')
suite=once(suite,'print("ArcCompare pair",j,','print("ArcCompare pair",i,noise,j,')
assert 'EventDrivenEngine.' not in suite
t.write_text(t.read_text()+'\n'+suite)
(p/'test.swift.txt').write_text(suite)
shutil.copyfile(caller,p/'diagnostic.swift.txt')
for name in ['solver.py','SOLVE.md']:shutil.copyfile(here/name,p/name)
expected=files.copy()
for file in [caller,t]:
    key=str(file.relative_to(src))
    expected[key]=dict(files[key],sha256=q.digest(file))
assert q.working_files(src,q.ROOTS)==expected
selector='ArcEndpointSolveTests/testWholeSolveForHeldAim'
cmd=['make','-f',str(Path('scripts/Makefile').resolve()),'_test','PROJECT_FLAG=-project '+str(src/'CuePhys.xcodeproj'),'SCHEME=CuePhys','BUILD_DIR='+str(w/'build'),'DERIVED_DATA='+str(w/'DerivedData'),'TEST_DESTINATION=platform=iOS Simulator,id='+sys.argv[1],'TEST_CODE_COVERAGE=NO','TEST_ACTION=test','TEST_BUILD_SETTINGS=-jobs 7 SWIFT_OPTIMIZATION_LEVEL=-O -only-testing:CuePhysTests/'+selector,'TEST_LOG='+str(p/'test.log'),'TEST_JUNIT='+str(p/'tests.xml'),'TEST_RESULT_BUNDLE='+str(p/'tests.xcresult')]
(p/'cmd.json').write_text(json.dumps(dict(cmd=cmd,baseline=q.digest(p/'baseline.json'),fixture=q.digest(f),candidate=q.digest(p/'candidate.swift.txt'),changes={k:v for k,v in expected.items() if v!=files[k]})))
print('Testing',p)
with (p/'make.log').open('w') as fp:code=subprocess.run(cmd,cwd=src,stdout=fp,stderr=subprocess.STDOUT).returncode
if (p/'tests.xcresult').exists():
    inspect=w/'inspect.xcresult'
    shutil.copytree(p/'tests.xcresult',inspect,copy_function=q.copy_file)
    for mode in ['summary','tests']:
        (p/(mode+'.json')).write_bytes(subprocess.check_output(['xcrun','xcresulttool','get','test-results',mode,'--path',str(inspect)]))
    result=json.loads((p/'summary.json').read_text())
    print({k:result.get(k) for k in ['result','passedTests','failedTests','skippedTests']})
    if code==0 and selector.split('/')[1] in (p/'tests.json').read_text() and result['passedTests']==1 and result['failedTests']==result['skippedTests']==0:sys.exit(0)
sys.exit(code or 2)
