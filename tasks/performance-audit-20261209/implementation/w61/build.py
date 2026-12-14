"""Separate renderer ownership from view-model invalidation. Frozen production files stay read-only."""
from pathlib import Path
import os,sys,shutil,hashlib,difflib,json,subprocess
here=Path(__file__).resolve().parent
h=here.parent/'w59'
parent=here.parent/'w52/candidate-c.patch'
uiDelta=here.parent/'w54/core-on-w52c.patch'
base=(h/'build.py').read_text()
# Use the verified native test shell, without applying either the W58 highlights or W60 wake.
exec(base[:base.index("for f in (h/'build.py'")].replace('h=Path(__file__).resolve().parent','h=here.parent/"w59"'))
read=lambda p:json.loads(p.read_bytes())
scope=read(here.parent/'w54/scope.json')
assert q.digest(parent)==scope['parent'] and q.digest(uiDelta)==scope['patch']
paths=[x[6:] for x in parent.read_text().splitlines() if x.startswith('+++ b/')]
assert len(paths)==6
before54=read(Path(Path('output/performance-daily-wave54-20261213/trace/run.txt').read_text().strip())/'evidence/before.json')
assert all(before[x]==before54[x]for x in paths),[x for x in paths if before[x]!=before54[x]]
for p in [here/'build.py',h/'build.py',parent,uiDelta,h/'Native.swift.in',l/'Follow.swift.in',l/'Touches.swift.in',l/'Gesture.swift.in']:
    shutil.copy2(p,ev/(p.parent.name+'-'+p.name))
def change(f,a,b,n=1):
    p=src/f;t=p.read_text()
    assert t.count(a)==n,(f,a,t.count(a))
    p.write_text(t.replace(a,b))
def after(f,a,b):change(f,a,a+'\n'+b)
def diff(k,a,b):
    return ''.join(difflib.unified_diff(a.splitlines(True),b.splitlines(True),'a/'+k,'b/'+k))
orig={k:(root/k).read_text()for k in paths}
for p in (parent,uiDelta):subprocess.run(['git','apply','--no-index',str(p)],cwd=src,check=True)
# Produce separate clean, probe-free patches. Both add exactly to the measured combination.
allIn={k:(src/k).read_text()for k in paths}
def span(a,first,last):return a[a.index(first):a.index(last,a.index(first))]
pageOnly=orig.copy()
for k,first,last in [(vm,'    private var dailyAimUpdatePending','    #if DEBUG\n    private static let requiresFullAimUpdates'),(vm,'    @Published private(set) var isComputing','    var hasBankAlternatives')]:
    if last not in orig[k]:
        last=next(q for q in orig[k].splitlines() if 'bankAlternatives.count >= 2' in q)
    pageOnly[k]=pageOnly[k].replace(span(orig[k],first,last),span(allIn[k],first,last))
pageOnly[v]=orig[v].replace('self.model.consumeDailyAimUpdate()','self.model.consumeDailyAimUpdate(coreTemplate: FreePlayView.coreTemplateEnabled)').replace('    private var usesCoreTemplate: Bool { true }','    fileprivate static var coreTemplateEnabled: Bool { true }\n    private var usesCoreTemplate: Bool { Self.coreTemplateEnabled }')
renderOnly=allIn.copy()
for k in (vm,v):
    x=''.join(difflib.unified_diff(pageOnly[k].splitlines(True),orig[k].splitlines(True),'a/'+k,'b/'+k))
    subprocess.run(['git','apply','--no-index','-'],input=x,text=True,cwd=src,check=True)
    renderOnly[k]=(src/k).read_text()
    (src/k).write_text(allIn[k])
for name,files in [('page',pageOnly),('surface',renderOnly)]:
    (ev/(name+'.patch')).write_text(''.join(diff(k,orig[k],files[k]) for k in paths))
assert all('dailyLegacyResultPending' not in renderOnly[k]for k in paths)
assert 'TableSceneViewport' not in pageOnly[vm] and 'beginLiveCameraUpdate' not in pageOnly[vm]
# W47 forwarding is the default. Only the page experiment opts in.
change(vm,'    // MARK: - Daily table observation','''    static let route61 = ProcessInfo.processInfo.arguments.contains("-w61Page")
    // MARK: - Daily table observation''')
change(vm,'== newValue || isAimTableDragging','== newValue || (Self.route61 && isAimTableDragging)',2)
change(vm,'dailyAimUpdatePending = isAimTableDragging &&','dailyAimUpdatePending = Self.route61 && isAimTableDragging &&',6)
change(vm,'dailyLegacyResultPending = isAimTableDragging &&','dailyLegacyResultPending = Self.route61 && isAimTableDragging &&',4)
change(v,'    var body: some View {\n        Group {\n            if isMultiBall {','''    var body: some View {
        let _ = Follow51.shared.evaluated61()
        Group {
            if isMultiBall {''')
exec(base[base.index("bid='com.youbilliards.w59checks'"):base.index("change(v,'cachesHighlight:")].replace('w59checks','w61checks').replace('球迹 W59','球迹 W61'))
exec(base[base.index("change(v,'            applyPagePreferences"):base.index('for creating,a')])
exec(base[base.index("after(s,'        context.coordinator.scnView"):base.index("swift+=(h/")].replace('w59checks','w61checks').replace("        Follow51.shared.bridge = context.coordinator","        if isDailyViewport { Follow51.shared.bridge = context.coordinator }"))
change(s,'override class var layerClass:AnyClass { CAMetalLayer.self }','override class var layerClass:AnyClass { FollowLayer51.self }')
swift+="""
    var evaluations61=[Double]()
    func evaluated61() {
        if armed { evaluations61.append(CACurrentMediaTime()) }
    }
"""
swift+=(h/'Native.swift.in').read_text().replace('meta["direct"]=false','meta["direct"]=v.activeDirectTable != nil\n        meta["page61"]=PositionPlayViewModel.route61')+(l/'Touches.swift.in').read_text().replace('meta["events"]=touchLog','meta["events"]=touchLog\n                meta["body61"]=evaluations61\n                meta["finalDirect61"]=model.scene.closeupViewport?.activeDirectTable != nil')+'}\n'
tail=base[base.index("with (src/s).open('a')"):]
tail=tail.replace('w59checks','w61checks').replace('W59 wait traced app','W61 wait traced app').replace('=={s,v,vm,ball,proj,info,ui}','==set(paths)|{proj,info,ui}')
exec(tail)
