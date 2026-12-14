"""A single, actual-renderer-bound opt-in. Generate an independent six-case equivalence fixture."""
from pathlib import Path
import sys,hashlib,subprocess,json,tempfile,shutil,difflib,re
h=Path(__file__).resolve().parent
g=h.parent
old=g.parent/'w55'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
prev=read(old/'fixed.json')
ref=Path('output/performance-daily-wave54-20261213/core/gesture/direct.json')
assert sha(ref)==prev['w54'] and sha(old/'replay-on-w47.patch')==prev['patch']
source=read(ref)
inputs=[x for x in source['events'] if x['type']=='aim']
ids=[3,7,12,13,73,79]
bits=[prev['bits'][i-1]for i in ids]
preceding=[inputs[i-2]['aim']for i in ids]
expected=[inputs[i-1]['aim']for i in ids]
paths=sorted(prev['base'])
assert all(sha(Path(k))==prev['base'][k]for k in paths)
vm,v,s=[next(k for k in paths if k.endswith(x+'.swift')) for x in ('PositionPlayViewModel','FreePlayView','AngleSceneView')]
orig={k:Path(k).read_text()for k in paths}
def edit(t,a,b):
    assert t.count(a)==1,(a,t.count(a))
    return t.replace(a,b)
def diff(files):
    return ''.join(''.join(difflib.unified_diff(orig[k].splitlines(True),files[k].splitlines(True),'a/'+k,'b/'+k)) for k in paths)
def apply(d,patch):
    for k in paths:
        (d/k).parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(k,d/k)
    subprocess.run(['git','apply','--no-index',patch],cwd=d,check=True)
    return {k:(d/k).read_text()for k in paths}
def vmData(t):
    # Only core-template daily rendering may absorb hidden result publications.
    # Keep W47's unconditional tags, and consume both tags before any guard can return.
    t=edit(t,'''    func consumeDailyAimUpdate() -> Bool {
        guard dailyAimUpdatePending else { return false }
        dailyAimUpdatePending = false''','''    // Extra result publications are local only while the direct viewport owns
    // this live drag. Native views and renderer fallback keep W47 forwarding.
    private var directResultPending = false

    func consumeDailyAimUpdate(coreTemplate: Bool = false) -> Bool {
        let ordinary = dailyAimUpdatePending
        let directResult = directResultPending
        dailyAimUpdatePending = false
        directResultPending = false
        guard ordinary || (directResult && coreTemplate && scene.closeupViewport?.activeDirectTable != nil) else {
            return false
        }''')
    # All paths preserve @Published, the start/end changes and the complete W47 guard.
    def mark(t,field,when,existing=False):
        decl=next(k for k in t.splitlines()if ('@Published private(set) var '+field) in k)
        a=decl
        if existing:
            a+='\n        willSet { dailyAimUpdatePending = '+field+' == newValue }\n        didSet { dailyAimUpdatePending = false }\n    }'
            decl=decl[:-2]
        if existing:
            hooks='''        willSet {
            dailyAimUpdatePending = FIELD == newValue
            directResultPending = isAimTableDragging && !dailyAimUpdatePending
        }
        didSet {
            dailyAimUpdatePending = false
            directResultPending = false
        }'''.replace('FIELD',field)
        else:
            hooks='        willSet { directResultPending = '+when+' }\n        didSet { directResultPending = false }'
        return edit(t,a,decl+' {\n'+hooks+'\n    }')
    for field in ('isComputing','isFeasible'):t=mark(t,field,'',True)
    for field in ('objectPocketed','cuePocketed','cutAngleDeg','statusText'):t=mark(t,field,'isAimTableDragging')
    t=mark(t,'bankAlternatives','isAimTableDragging && bankAlternatives.isEmpty && newValue.isEmpty')
    t=mark(t,'bankAlternativeIndex','isAimTableDragging && bankAlternativeIndex == newValue')
    t=edit(t,'    @Published private(set) var isComputing = false {','''    // During a table drag controls stay busy and computation status stays
    // hidden. The four result fields below only feed the legacy result view.
    @Published private(set) var isComputing = false {''')
    return t
with tempfile.TemporaryDirectory() as tmp:
    d=Path(tmp)
    clean=apply(d,g/'surface.patch')
    clean[vm]=vmData(clean[vm])
    clean[v]=edit(clean[v],'self.model.consumeDailyAimUpdate()','self.model.consumeDailyAimUpdate(coreTemplate: FreePlayView.coreTemplateEnabled)')
    clean[v]=edit(clean[v],'    private var usesCoreTemplate: Bool { true }','    fileprivate static var coreTemplateEnabled: Bool { true }\n    private var usesCoreTemplate: Bool { Self.coreTemplateEnabled }')
    assert all('Follow51' not in t and 'w55Fixed' not in t for t in clean.values())
    patch=h/'candidate.patch'
    patch.write_text(diff(clean))
    assert apply(d,patch)==clean
    subprocess.run(['xcrun','swiftc','-frontend','-parse',*[str(d/k) for k in paths]],check=True)
    tests=apply(d,old/'replay-on-w47.patch')
    assert all(sha(d/k)==prev['target'][k]for k in paths)
    m=clean[vm]
    m=edit(m,'        direct?.requestFirstAimFrame(scene)','        direct?.requestFirstAimFrame(scene)\n        Follow51.shared.accepted(self,delta:delta)')
    m=edit(m,'        if Self.requiresFullAimUpdates { return false }','''        if Self.requiresFullAimUpdates { return false }
        if directResult { Follow51.shared.filtered55.append(1) }''')
    # Test-only predecessor for each of the six cases, not a change to the nudge or solver algorithm.
    m=edit(m,'    func currentSnapshot() -> BoardSnapshot {','''    func seed61(_ bits: [UInt32]) {
        freeAimDir = SCNVector3(Float(bitPattern:bits[0]),Float(bitPattern:bits[1]),Float(bitPattern:bits[2]))
    }
    var board61: BoardSnapshot?
    var used61 = [[String]]()
    func currentSnapshot() -> BoardSnapshot {''')
    m=edit(m,'        let before = currentSnapshot()\n        let shot = intent','''        let live61 = currentSnapshot()
        let before = board61 ?? live61
        if board61 != nil {
            precondition(live61.onTable.mapValues { [$0.x.bitPattern,$0.y.bitPattern] } == before.onTable.mapValues { [$0.x.bitPattern,$0.y.bitPattern] })
            used61.append(before.onTable.keys.filter { $0 != PositionPlayBall.cueKey }.map { $0 })
        }
        let shot = intent''')
    tests[vm]=m
    tests[v]=edit(tests[v],'FreePlayView.coreTemplateEnabled && Follow51.routeD','FreePlayView.coreTemplateEnabled')
    tests[v]=edit(tests[v],'Follow51.shared.forwarded55.append(self.model.observedFlip55)','Follow51.shared.forwarded55.append(1)')
    assert 'directRenderingTrial' in tests[s]
    # Only the harness differs in the scene file, reuse the verified W55 taps and captures.
    a=tests[s]
    a=edit(a,'static let routeD = ProcessInfo.processInfo.arguments.contains("-w55UseD")','static let routeD = ProcessInfo.processInfo.arguments.contains("-daily.directRenderingTrial")')
    a=re.sub('private let fixed55: \\[UInt32\\] = .*','private let fixed55: [UInt32] = '+str(bits)+'\n    private let prior61: [[UInt32]] = '+str(preceding),a)
    assert 'private let prior61:'in a
    a=edit(a,'Self.routeD ? "D" : "W52C"','Self.routeD ? "linked" : "native"')
    a=edit(a,'guard model.scene.closeupViewport?.activeDirectTable != nil,','guard (model.scene.closeupViewport?.activeDirectTable != nil) == Self.routeD,')
    a=edit(a,'            shots["before"]=record55(model)','''            // Capture the first image too. A repeated static read never replaces it.
            shots["cold"]=record55(model)
            try capture55(model,"cold")
            await pause(260)
            shots["before"]=record55(model)''')
    a=edit(a,'            guard c.begin47() else','''            let order61 = ["_1","_8","_2","_9"]
            // Keep backing stores alive together as in the order control.
            let snapshots61 = (0..<512).map { _ in model.currentSnapshot() }
            meta["distinctOrders61"]=Set(snapshots61.map { snapshot in
                snapshot.onTable.keys.filter { $0 != PositionPlayBall.cueKey }.joined(separator:",")
            }).count
            for board in snapshots61 {
                if board.onTable.keys.filter({$0 != PositionPlayBall.cueKey}).map({$0}) == order61 {
                    model.board61=board
                    break
                }
            }
            guard let board=model.board61 else { finish55("missingOrder"); return }
            meta["positions61"]=board.onTable.mapValues { [$0.x.bitPattern,$0.y.bitPattern] }
            guard c.begin47() else''')
    a=edit(a,'                guard c.move47(Float(bitPattern:bits))','''                model.seed61(prior61[index])
                guard c.move47(Float(bitPattern:bits))''')
    a=edit(a,'            meta["steps"]=steps','            meta["steps"]=steps\n            meta["boards61"]=model.used61')
    left=a.index('        for n in 1...3 {',a.index('await replay55(model,c)'))
    right=a.index('    private weak var liveModel:',left)
    a=a[:left]+'        save("no fixture selected")\n    }\n'+a[right:]
    tests[s]=a
    fixture=h/'replay-on-w47.patch'
    fixture.write_text(diff(tests))
    assert apply(d,fixture)==tests
    subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',*[str(d/k) for k in paths]],check=True)
    meta=dict(patch=sha(fixture),clean=sha(patch),base=prev['base'],target={k:sha(d/k)for k in paths},w54=prev['w54'],bits=bits,ids=ids,prior=preceding,expected=expected)
    (h/'fixed.json').write_text(json.dumps(meta,indent=1)+'\n')
    print('Clean and instrumented patches parsed',ids)
