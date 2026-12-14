"""Only writes in the managed test workspace. Reuse the prior actual-gesture scaffolding."""
from pathlib import Path
import sys, subprocess, os, hashlib, json, shutil, difflib
sys.dont_write_bytecode=True
sys.path.insert(0,'scripts')
import mac_mini_queue as q

if not __debug__:
    raise RuntimeError('assertions required')
root=Path.cwd()
here=Path(__file__).resolve().parent
work=Path(os.environ['QIUJI_TEST_WORK'])
evidence=Path(os.environ['QIUJI_TEST_EVIDENCE'])
old=root/'output/performance-daily-wave24-20261212'
bundle='com.youbilliards.qjmatchrelease'
env=dict(os.environ,PYTHONDONTWRITEBYTECODE='1')


def previous(path,sha):
    data=(old/path).read_bytes()
    assert hashlib.sha256(data).hexdigest()==sha
    return data.decode()


def change(src,a,b):
    if src.count(a)!=1:
        raise ValueError((a,src.count(a)))
    return src.replace(a,b)


subprocess.run(['git','status','--short','--untracked-files=no'],stdout=(evidence/'status-before.txt').open('w'),check=True)
q.snapshot(root,work/'base',dirty=True,quiescent=True)
base=work/'base/source'
diag=work/'diag'
shutil.copyfile(work/'base/manifest.json',evidence/'manifest.json')
test=previous('Native.swift.txt','3b2850bfdb5286a2defa4c51cf29b3a4a2f49709a00e661f91cbece304c0fe0a')
probe=previous('Probe.swift.txt','ec55c64b0d794fb517a12e958793f205dc4b2962acb092e20f4eb8bddd775a1f')
prepare=previous('prepare.py','f57a596c0e92933a0bef05a893f1f623bb70ba3642ec8b50da29480a32c1d1eb')
runner=previous('run.py','8c3cc81c625864571e9a568e7d378c6bf4f4ed0dfd37cdd7e6806f6a0cc4b22b')
oldTest='testWave24ReadyDaily3DAimFrameTimeline'
newTest='testReleaseExactInputAndCommittedSolution'
oldBundle='com.youbilliards.dailyaudit24'
test=change(test,'for (label, start, end) in [("firstPerson",0.34,0.66),("thirdPerson",0.66,0.34)] {',
    'for (label, start, end, hold) in [("firstPerson",0.34,0.66,0.08),("firstPerson",0.66,0.34,0.0),("thirdPerson",0.66,0.34,0.08),("thirdPerson",0.34,0.66,0.0)] {')
test=change(test,'thenHoldForDuration:0.08','thenHoldForDuration:hold')
test=change(test,'rawValue:110','rawValue:hold > 0 ? 110 : 320')
test=test.replace(' + label;',' + label + (hold > 0 ? "-held" : "-fast");')
(work/'Native.swift.txt').write_text(change(test,oldTest,newTest))
(work/'Probe.swift.txt').write_text(probe.replace('50000','95000')+(here.parent/'tail/Instrument.swift').read_text())
(work/'prepare.py').write_text(change(prepare,oldBundle,bundle))
subprocess.run([sys.executable,work/'prepare.py'],check=True,env=env)
changes=json.loads((work/'changes.json').read_text())
view='CuePhys/Core/Scene/AngleSceneView.swift'
model='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
s=(diag/view).read_text()
s=change(s,'D24.mark("willRead", time, source: D24.id(scene))','''D24.mark("willRead", time, source: D24.id(scene))
        TailObservation.sample(renderer,scene,time,"will")''')
s=change(s,'D24.mark("did", time, source: D24.id(scene))','''D24.mark("did", time, source: D24.id(scene))
        TailObservation.sample(renderer,scene,time,"did")''')
(diag/view).write_text(s)
t=(diag/model).read_text()
t=change(t,'                self.applySolvedShot(completed, bankCatalog: [], bankIndex: 0)','''                self.applySolvedShot(completed, bankCatalog: [], bankIndex: 0)
                TailObservation.track(self.scene,self.trajectoryNodes,Double(gen))''')
t=change(t,'    private var predictGeneration = 0','''    private var releaseCommit: MatchCommit?
    private var predictGeneration = 0''')
t=change(t,'        isAimTableDragging = active','''        isAimTableDragging = active
        if !active && livePreviewActive && aimMode == .free { recordRelease() }''')
t=change(t,'                TailObservation.track(self.scene,self.trajectoryNodes,Double(gen))','''                self.releaseCommit = MatchCommit(generation:gen,epoch:self.livePreviewEpoch,height:y.bitPattern,
                    source:D24.id(self.scene),nodes:self.trajectoryNodes.map{D24.id($0)},
                    detail:String(describing:self.scene.effectiveTrajectoryDetail),assists:self.showsShotAssists)
                TailObservation.track(self.scene,self.trajectoryNodes,Double(gen))''')
t+='\n'+(here/'Observe.swift').read_text()

(diag/model).write_text(t)
for k in changes:
    changes[k]=q.digest(diag/k)
(work/'changes.json').write_text(json.dumps(changes,indent=2))
(evidence/'changes.patch').write_text(''.join(''.join(difflib.unified_diff((base/k).read_text().splitlines(True),
    (diag/k).read_text().splitlines(True),fromfile='before/'+k,tofile='instrumented/'+k)) for k in changes))
runner=change(change(runner,oldTest,newTest),oldBundle,bundle)
runner=change(runner,"'-jobs','6'","'-jobs','5'")
runner=change(runner,"latest=ev/'d24-2.json'","latest=ev/'d24-4.json'")
runner=change(runner,"    sim('shutdown',check=False)","    time.sleep(6)\n    sim('shutdown',check=False)")
(work/'run.py').write_text(runner)
for file in ['Native.swift.txt','Probe.swift.txt','run.py','prepare.py']:
    shutil.copyfile(work/file,evidence/file)
subprocess.run([sys.executable,work/'run.py'],env=env,check=True)
