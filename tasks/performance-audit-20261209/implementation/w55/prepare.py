"""Prepare an isolated fixed input comparison. No app checkout, sources or old runs are writable here."""
from pathlib import Path
import sys,json,hashlib,difflib,struct,subprocess,shutil,tempfile
here=Path(__file__).resolve().parent
prev=here.parent/'w54'
sys.path.insert(0,str(prev))
from core import changes
from candidate import edit
a=Path(sys.argv[1]).resolve()
b=Path(sys.argv[2]).resolve()
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads(p.read_bytes())
def bits(v):return struct.unpack('<I',struct.pack('<f',v))[0]
assert a.name=='performance-daily-wave54-20261213' and b.name=='performance-daily-wave55-20261213'
ref=read(prev/'result.json')
for case in ['stills','core']:
    for n in ['direct.json','sources.json','args.json']:
        assert sha(a/case/'gesture'/n)==ref[case]['hashes'][n]
rec=read(a/'core/gesture/direct.json')
xs=[e for e in rec['events'] if e['type']=='aim']
assert len(xs)==ref['core']['n']==79 and all(x['drag']and x['first']and x['free']for x in xs)
assert all(struct.unpack('<f',struct.pack('<f',e['delta']))[0]==e['delta']for e in xs)
deltas=[bits(e['delta'])for e in xs]
identity=read(a/'stills/gesture/sources.json')
base=a/'feedback/gesture'
before=read(Path((a/'trace/run.txt').read_text().strip())/'evidence/before.json')
controls=read(prev/'scope.json')
patch=here.parent/'w52/candidate-c.patch'
assert sha(patch)==controls['parent'] and sha(prev/'core-on-w52c.patch')==controls['patch']
def diff(left,right,f):
    return ''.join(difflib.unified_diff(left.splitlines(True),right.splitlines(True),'a/'+f,'b/'+f))
paths=[row[6:]for row in patch.read_text().splitlines() if row.startswith('+++ b/')]
vm,page,scene=[next(k for k in paths if k.endswith(name+'.swift'))for name in ('PositionPlayViewModel','FreePlayView','AngleSceneView')]
assert len(paths)==6
assert all(sha(Path(k))==before[k]['sha256']for k in paths)
with tempfile.TemporaryDirectory(dir=b)as name:
    tmp=Path(name)
    for k in paths:
        (tmp/k).parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(k,tmp/k)
    subprocess.run(['patch','-p1','-s','-f','-i',str(patch)],cwd=tmp,check=True)
    for k in paths:
        if k not in [vm,page,scene]:
            assert sha(tmp/k)==identity[k],k
            continue
        source=base/(Path(k).name+'.base')
        assert sha(source)==identity[k],k
        shutil.copyfile(source,tmp/k)
    v,p=changes((tmp/vm).read_text(),(tmp/page).read_text(),probe=True)
    assert diff((tmp/vm).read_text(),v,vm)+diff((tmp/page).read_text(),p,page)==(a/'core/gesture/change.patch').read_text()
    # The layout flag itself stays on. Only the extra forwarding rule is switched for D.
    v=edit(v,'        counts52[flip52] += 1','''        if legacyOnly { Follow51.shared.filtered55.append(flip52) }
        counts52[flip52] += 1''')
    v=edit(v,'    private var flip52 = 0','    var observedFlip55:Int { flip52 }\n    private var flip52 = 0')
    p=edit(p,'self.model.consumeDailyAimUpdate(coreTemplate: FreePlayView.coreTemplateEnabled)','self.model.consumeDailyAimUpdate(coreTemplate: FreePlayView.coreTemplateEnabled && Follow51.routeD)')
    p=edit(p,'            self.objectWillChange.send()','''            if self.model.isAimTableDragging { Follow51.shared.forwarded55.append(self.model.observedFlip55) }
            self.objectWillChange.send()''')
    p=edit(p,'    var body: some View {\n        Group {\n            if isMultiBall {','''    var body: some View {
        let _ = Follow51.shared.page55 += 1
        Group {
            if isMultiBall {''')
    p=edit(p,'        return vm.isBreakMode ? dailyControlsDisabled : !strikeEnabled','''        let disabled55 = vm.isBreakMode ? dailyControlsDisabled : !strikeEnabled
        if isDailyClearance { Follow51.shared.button55 = disabled55 }
        return disabled55''')
    old=p.split('    private var allowsClothObservation: Bool {\n')[1].split('\n    }')[0]
    p=edit(p,'    private var allowsClothObservation: Bool {\n'+old,'    private var allowsClothObservation: Bool {\n        let observation55 = '+old.strip()+'''
        if isDailyClearance { Follow51.shared.contact55 = observation55 }
        return observation55''')
    # Retain W47 real trajectory, collision, direction, focus and camera readings.
    s=(here.parent/'w47/Replay.swift').read_text()
    fields=s[s.index('    private func vector('):s.index('    private func capture(')]
    fields=edit(fields,'    private func reading(','    private func state55(')
    fields=edit(fields,'    private func settled(','    private func settled55(')
    fields=edit(fields,'var row=reading(model)','var row=state55(model)')
    fields=edit(fields,'        row["wheelGain"]=wheel?.degreesPerPoint.bitPattern ?? 0\n','')
    body=edit((here/'Replay.swift.in').read_text(),'DELTAS55',json.dumps(deltas))
    start='@MainActor final class Follow51 {'
    w=edit((tmp/scene).read_text(),start,start+'\n'+fields+body)
    w=edit(w,'        if ProcessInfo.processInfo.arguments.contains("-w51Gesture") {','''        if ProcessInfo.processInfo.arguments.contains("-w55Fixed") {
            await replay55(model,c)
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-w51Gesture") {''')
    w=edit(w,'        guard armed,model === liveModel else {return}','''        if ProcessInfo.processInfo.arguments.contains("-w55Fixed") { accepted55.append(delta.bitPattern) }
        guard armed,model === liveModel else {return}''')
    for k,src in [(vm,v),(page,p),(scene,w)]: (tmp/k).write_text(src)
    subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',*[str(tmp/k) for k in paths]],check=True)
    change=here/'replay-on-w47.patch'
    change.write_text(''.join(diff(Path(k).read_text(),(tmp/k).read_text(),k)for k in paths))
    data=dict(patch=sha(change),base={k:sha(Path(k))for k in paths},target={k:sha(tmp/k)for k in paths},
              w54=ref['core']['hashes']['direct.json'],bits=deltas)
    (here/'fixed.json').write_text(json.dumps(data,indent=1)+'\n')
    print('Prepared',len(paths),'files, Swift parse OK, frozen input count',len(deltas))
