"""Recreate just W59's measured native harness against the current checkout. Keep all probes in work/source."""
import sys
from pathlib import Path
from wake import candidate
here=Path(__file__).resolve().parent
prior=here.parent/'w59'
trials=Path('output/performance-daily-wave59-20261214').resolve()
# Resolve W59's checked-in builders while keeping their evidence immutable.
bootstrap=(prior/'build.py').read_text()
exec(bootstrap[:bootstrap.index("change(v,'cachesHighlight:")].replace('h=Path(__file__).resolve().parent','h=prior').replace('w59checks','w60checks').replace('球迹 W59','球迹 W60'))
import struct
def read(p):return json.loads(p.read_bytes())
for f in here.iterdir():
    if f.is_file():shutil.copy2(f,ev/('w60-'+f.name))
old=read(Path((trials/'run.txt').read_text().strip())/'evidence/before.json')
critical=[s,v,vm,ball,'CuePhys/Core/Scene/CameraRig.swift','CuePhys/Core/Scene/P01CameraMotion.swift']
assert all(before[x]==old[x]for x in critical),[x for x in critical if old[x]!=before[x]]
(ev/'drift.json').write_text(json.dumps(sorted(k for k in set(before)|set(old) if before.get(k)!=old.get(k)),indent=1))
def patch(k,a,b):
    return ''.join(difflib.unified_diff(a.splitlines(True),b.splitlines(True),'a/'+k,'b/'+k))
a,b=candidate((root/s).read_text(),(root/v).read_text())
(ev/'early-wake.patch').write_text(patch(s,(root/s).read_text(),a)+patch(v,(root/v).read_text(),b))
scene,page=candidate((src/s).read_text(),(src/v).read_text())
(src/s).write_text(scene)
(src/v).write_text(page)
change(v,'    @State private var showsPlacementHint = false','    @State private var cache60 = false\n    @State private var showsPlacementHint = false')
change(v,'cachesHighlight: isDailyClearance && is3D','cachesHighlight: (cache60 || Follow51.cached) && isDailyClearance && is3D')
extra=bootstrap[bootstrap.index("change(v,'            applyPagePreferences"):bootstrap.index("swift+=")]
extra=extra.replace("w59checks","w60checks").replace('as? Int == 1}', 'as? Int != 9}').replace('meta["created"]=creation','meta["wake60"]=wake60\n        meta["created"]=creation')
extra=extra.replace('await Follow51.shared.run(vm) { toggleDailyCamera() }','''let trial = Follow51.shared
                    if ProcessInfo.processInfo.arguments.contains("-w60Fixed") {
                        await trial.fixed60(vm,toggle: { toggleDailyCamera() },cache: { cache60 = $0 })
                    } else { await trial.run(vm) { toggleDailyCamera() } }''')
exec(extra)
change(s,'let wakeAfterAim = shouldWakeAfterAim(gesture)','''let wakeAfterAim = gesture.state == .began && Follow51.shared.enabled60 && shouldWakeAfterAim(gesture)
            if gesture.state == .began { Follow51.shared.mark60("pan",wakeAfterAim) }''')
change(s,'defer { if wakeAfterAim { requestInteractiveFrames() } }','''defer {
                if wakeAfterAim {
                    Follow51.shared.mark60("wake",true)
                    requestInteractiveFrames()
                }
            }''')
after(s,'            if !wakeAfterAim {','                if gesture.state == .began { Follow51.shared.mark60("wake",false) }')
base=trials/'baseline/state.json'
assert q.digest(base)==read(prior/'gesture.json')['baseline']['sha']
raw=read(base)
x=[z for z in raw['events']if z['type']=='aim']
ps=[z for z in raw['events']if z['type']=='pan']
assert len(ps)==52 and len(x)==51 and all(z['xy'][1]==366 for z in ps)
points=[z['xy'][0]for z in ps]
bits=[struct.unpack('<I',struct.pack('<f',z['delta']))[0]for z in x]
times=[z['t']-ps[0]['t']for z in ps[:-1]]
assert bits==read(trials/'matched/state.json')['deltas']
def excerpt(p,a,b):
    text='\n'.join(v[1:] for v in p.read_text().splitlines() if v.startswith('+'))
    return text[text.index(a):text.index(b,text.index(a))]
states=excerpt(h.parent/'w55/replay-on-w47.patch','    private func vector(_ v:SCNVector3)','    // This fixture measures equivalence')
reset=(h.parent/'w56/device56.py').read_text().split("vm+='''")[1].split("'''")[0]
with (src/vm).open('a')as f:f.write(reset)
fixed=(prior/'Matched.swift.in').read_text().replace('BITS59',json.dumps(bits)).replace('TIME59',json.dumps(times))
fixed=fixed.replace('func run(', 'func fixed60(').replace(',select:(String)->Void','')
fixed=fixed.replace('for n in [1,2] {','for n in [1,2,3] {\n            enabled60 = n != 2').replace('n==1','n==3')
fixed=fixed.replace('c.end47(cancelled:false)','c.send60(trial60,0,points60.last!)')
fixed=fixed.replace('            changes.removeAll','            wake60.removeAll()\n            changes.removeAll')
fixed=fixed.replace('            sample["accepted"]','            sample["wake"]=wake60\n            sample["accepted"]')
move=(here/'Move.swift.in').read_text().replace('POINTS60',json.dumps(points))
touch=(l/'Touches.swift.in').read_text().replace('        guard armed,model === liveModel else {return}','        acceptedBits.append(delta.bitPattern)\n        guard armed,model === liveModel else {return}')
swift+=(prior/'Native.swift.in').read_text()+touch+states+fixed+move+'}\n'+(here/'Gesture.swift.in').read_text()
exec(bootstrap[bootstrap.index("with (src/s).open('a')"):].replace('w59checks','w60checks').replace('W59 wait traced app','W60 wait traced app'))
