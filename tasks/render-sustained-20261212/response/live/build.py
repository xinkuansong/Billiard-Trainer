"""Assemble one on-device A/B from the sealed offscreen probe and live fixture."""
from pathlib import Path
import os,sys,hashlib,json,subprocess,shutil
if not __debug__:raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
archive=here.parent.parent/'lamps/live'
out=Path('output/local-test-runs')
old=out/'9dfac27f0bab495898ca7d8a825e2bc8/evidence'
joint=out/'8243e7922fa146b49766ebb7c5f5c5dc/evidence'
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
probe=work/'probe'
probe.mkdir()
def read(p):
    buf=p.read_bytes()
    s=json.loads((p.parent.parent/'run.json').read_bytes())['evidence_sha256']
    assert hashlib.sha256(buf).hexdigest()==s[p.name]
    return buf
def replace(s,x,y):
    assert s.count(x)==1,x
    return s.replace(x,y)
def section(s,x,y):
    i=s.index(x)
    return s[i:s.index(y,i)]
payload=json.loads(read(old/'payload.json'))
blob=b''.join(read(joint/k) for k in ['response.bin','plane.bin','W30-joint.surface'])
assert hashlib.sha256(blob).hexdigest()==payload['blob']
(probe/'ResponseProbe.bin').write_bytes(blob)
(ev/'payload.json').write_bytes(read(old/'payload.json'))
a=read(old/'LampBench.swift').decode()
s=(archive/'LampMotion.swift').read_text().replace('legacy','baseline').replace('-oldRig','-baseW30')
s=replace(s,'import ObjectiveC','import CryptoKit\nimport ObjectiveC')
s=replace(s,'(baseline ? 5:2)','2').replace('(baseline ? 1:0)','0')
setup=section(a,'    func materials(', '    @MainActor func benchmark')
setup+="""
    private var expectedSurface=""
    @MainActor func install(_ scene:AngleTrainingScene, _ device:MTLDevice) throws {
        func problem(_ name:String)->NSError { NSError(domain:name,code:1) }
        let mats=materials(scene)
        guard !mats.isEmpty else {throw problem("material")}
"""
setup+=section(a,'        let panels=scene.rootNode','        defer {select("A")}').replace('lights(scene).count==2,','').replace('save(label+"-shader"','write("shader"')
setup=replace(setup,'        for m in mats {','        if !baseline { for m in mats {') if setup.count('        for m in mats {')==1 else setup.replace('        for m in mats {','        if !baseline { for m in mats {',1)
setup=replace(setup,'        write("shader"','        }\n        write("shader"')
setup+="""
        if !baseline { select("B") }
        expectedSurface = baseline ? sourceA:sourceB
    }
"""
s=replace(s,'    @MainActor func start(',setup+'    @MainActor func start(')
s=s.replace('            _=vm.requestPlayerView(.thirdPerson)','''            guard let device=vm.scene.closeupViewport?.device else {self.finish("device");return}
            do {try self.install(vm.scene,device)} catch {self.finish(String(describing:error));return}
            _=vm.requestPlayerView(.thirdPerson)''',1)
s=replace(s,'        row["paths"]=s.closeupCuePath.count','''        row["pathXYZ"]=s.closeupCuePath.map{[$0.x.bitPattern,$0.y.bitPattern,$0.z.bitPattern]}
        row["paths"]=s.closeupCuePath.count
        let mats=materials(s)
        row["surfaces"]=mats.map{digest($0.shaderModifiers?[.surface] ?? "")}
        row["shaderOK"]=(!mats.isEmpty && mats.allSatisfy{$0.shaderModifiers?[.surface]==expectedSurface})
        row["hdr"]=s.cameraNode.camera?.wantsHDR ?? false
        row["exposure"]=s.cameraNode.camera?.exposureOffset ?? 0''')
s=replace(s,'        DispatchQueue.main.asyncAfter(deadline:.now()+0.011793){self.step(vm,n,i+1)}','''        let scheduled=CACurrentMediaTime()
        DispatchQueue.main.asyncAfter(deadline:.now()+0.011793){
            self.log(["k":"ready","i":id,"n":n,"t":CACurrentMediaTime(),"due":scheduled+0.011793])
            self.step(vm,n,i+1)
        }''')
s=replace(s,'if n==1 { self.finish("complete") }','''if n==1 {
                    self.finish("complete")
                    if ProcessInfo.processInfo.arguments.contains("-captureAfter") {
                        DispatchQueue.main.asyncAfter(deadline:.now()+9) {
                            guard UIApplication.shared.applicationState == .active else {return}
                            _=vm.requestPlayerView(.firstPerson)
                            DispatchQueue.main.asyncAfter(deadline:.now()+2.5) {
                                if UIApplication.shared.applicationState == .active && vm.scene.cameraRig?.playerView == .firstPerson {
                                    self.write("readyFirst",["t":CACurrentMediaTime()])
                                }
                            }
                        }
                    }
                }''')
(probe/'LampMotion.swift').write_text(s)
shutil.copyfile(archive/'args.json',probe/'args.json')
runner=(archive/'run.py').read_text().replace('lampmotion1212','lampcheck1212')
runner=replace(runner,section(runner,"scene='CuePhys/Core/Scene/","page='CuePhys/Features/"),section(read(old/'run.py').decode(),'# Copy the single resource',"page='CuePhys/Features/"))
runner=runner.replace('proj,plist,page,scene,view,ref','proj,plist,page,view').replace('球迹灯光对照','球迹台呢对照')
runner=runner[:runner.index("    for _ in range(300):\n        if (ev/'rebuild')")]+"    raise SystemExit(code)\n"
(probe/'run.py').write_text(runner)
for f in ['build.py','PLAN.md']:
    shutil.copyfile(here/f,ev/f)
subprocess.run(['xcrun','swiftc','-frontend','-parse',str(probe/'LampMotion.swift')],check=True)
(probe/'device.py').write_text("""from pathlib import Path
import sys,subprocess,os,shutil,time
p=Path("""+repr(str(here/'collect.py'))+""")
for _ in range(300):
    if p.exists():break
    time.sleep(1)
dest=Path(os.environ['QIUJI_TEST_EVIDENCE'])/'collect.py'
shutil.copyfile(p,dest)
raise SystemExit(subprocess.call([sys.executable,'-B',str(dest),*sys.argv[1:]]))
""")
subprocess.run([sys.executable,'-B',probe/'run.py',sys.argv[1]],check=True)
