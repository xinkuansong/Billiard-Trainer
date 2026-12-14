from patch import change,load,sub,diff
def burst(v,record=False):
    t=change(v,record)
    a=t.index('    func observe(_ nodes:',t.index('final class IdleSignal48:'))
    b=t.index('    // State is shared',a)
    t=t[:a]+t[b:]
    a=t.index('// Only the UI owner builds')
    b=t.index('class Host38:UIView',a)
    t=t[:a]+load('Burst')+'\n'+t[b:]
    a=t.index('    private var bindings49:')
    if record:
        a=t.index('    let legacy49=',t.index('class Host38:'))
    b=t.index('    override class var layerClass:',a)
    owner=load('First')
    retirement='        retireAfterFirstFrame49()'
    if record:
        measure=load('Measure')
        measure=measure[:measure.index('    private func bindIdle48() {')]
        measure=measure.replace('ProcessInfo.processInfo.arguments.contains("-w49Baseline")','false').replace('bindings49?.contains(node)','idleBatch49?.contains(node)').replace('legacy49 ? idleTokens48.count : (bindings49?.nodeCount ?? 0)*5','idleBatch49?.count ?? 0').replace('bindings49?.additions ?? 0','added49').replace('bindings49?.removals ?? 0','removed49')
        owner=measure+'''
    private var added49=0, removed49=0
    private(set) var releases49=[[Double]]()
    private func bindIdle48() {
        let start=CACurrentMediaTime()
        measuredBind49()
        let end=CACurrentMediaTime()
        transitions49.append([isPlaying ? 1 : 0,start,(end-start)*1000])
    }
'''+owner.replace('    private func bindIdle48() {','    private func measuredBind49() {').replace('        idleBatch49 = IdleObservation49','        removed49 += idleBatch49?.count ?? 0\n        idleBatch49 = IdleObservation49').replace('        signal.setActive(false)','        added49 += idleBatch49?.count ?? 0\n        signal.setActive(false)').replace('        guard isPlaying, sinceWake == 1 else { return }','''        guard isPlaying, sinceWake == 1 else { return }
        let start=CACurrentMediaTime()
        let count=idleBatch49?.count ?? 0
        removed49+=count
        defer { releases49.append([Double(serial),Double(count),(CACurrentMediaTime()-start)*1000]) }''')
        t=sub(t,'            results["timings"]=view.transitions49','            results["timings"]=view.transitions49\n            results["releases"]=view.releases49')
    t=t[:a]+owner+'\n'+t[b:] if not record else t[:t.index('    let legacy49=',t.index('class Host38:'))]+owner+'\n'+t[t.index('    override class var layerClass:',t.index('class Host38:')):]
    row=next(l for l in t.splitlines() if 'core.issue(metal,serial,' in l)
    return sub(t,row,row+'\n'+retirement)
