"""Prepare an isolated observation boundary for the daily table. No edits in CuePhys."""
def once(s,key,value,n=1):
    assert s.count(key)==n,(key,s.count(key),n)
    return s.replace(key,value)
owner='''@MainActor
private final class FreePlayPageUpdates: ObservableObject {
    let model: PositionPlayViewModel
    private var observation: AnyCancellable?

    init(_ model: PositionPlayViewModel, daily: Bool = false) {
        self.model = model
        observation = model.objectWillChange.sink { [weak self] _ in
            guard let self else { return }
            if daily && self.model.consumeDailyAimUpdate() { return }
            self.objectWillChange.send()
        }
    }
}

// Only the gain depends on the moving free aim. Preserve the wheel's identity and
// its own locked gain, gesture state, ruler and haptic feedback.
private struct LiveAimWheel<Content: View>: View {
    @ObservedObject var model: PositionPlayViewModel
    let content: (Float) -> Content

    var body: some View {
        let gain = model.breakRunner?.aimWheelDegreesPerPoint ?? model.aimWheelDegreesPerPoint
        content(gain)
    }
}

'''
route='''    // Tag just this synchronous @Published emission. A second, nested change
    // must still reach the page. All ordinary model subscriptions remain intact.
    private var dailyAimUpdatePending = false

    func consumeDailyAimUpdate() -> Bool {
        guard dailyAimUpdatePending else { return false }
        dailyAimUpdatePending = false
        guard isAimTableDragging, !isAimWheelDragging, !isPowerDragging,
              aimMode == .free, cameraMode == .perspective3D,
              !isPlaying, !isBreakMode, !isSequenceMode, !temporaryTopDownActive,
              !practiceUsesPlanningRoles, scene.tablePreferencePage == .dailyClearance,
              scene.tablePreferences?.enabled(.closeup) == false else { return false }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-dailyLayout.probe") || args.contains("-v63.cameraDiagnostics") { return false }
        #endif
        return true
    }

'''
fields={'freeAimDir':'SCNVector3?', 'freeAimContact':'AngleSceneCalculator.FreeAimContact?',
        'closeupSnapshot':'AimCloseupSnapshot?', 'isComputing':None,'isFeasible':None}
def candidate(q,v):
    v=once(v,'    // MARK: - Aim mode',route+'    // MARK: - Aim mode')
    for name,typ in fields.items():
        prop='    @Published private(set) var '+name+(': '+typ if typ else ' = false')
        test='true' if typ else name+' == newValue'
        v=once(v,prop+'\n',prop+' {\n        willSet { dailyAimUpdatePending = '+test+' }\n        didSet { dailyAimUpdatePending = false }\n    }\n')
    q=once(q,'import SwiftUI','import SwiftUI\nimport Combine')
    q=once(q,'enum FreePlayEntryMode {',owner+'enum FreePlayEntryMode {')
    q=once(q,'    @StateObject private var vm: PositionPlayViewModel','    @StateObject private var pageUpdates: FreePlayPageUpdates\n    private var vm: PositionPlayViewModel { pageUpdates.model }')
    create='PositionPlayViewModel(trajectoryWidths: .interactiveTable)'
    line='self._vm = StateObject(wrappedValue: '+create+')'
    assert q.count(line)==3
    q=q.replace(line,'self._pageUpdates = StateObject(wrappedValue: FreePlayPageUpdates('+create+', daily: entryMode == .dailyClearance))',1)
    q=once(q,line,'self._pageUpdates = StateObject(wrappedValue: FreePlayPageUpdates('+create+'))',2)
    q=once(q,'self._vm = StateObject(wrappedValue: editorModel)','self._pageUpdates = StateObject(wrappedValue: FreePlayPageUpdates(editorModel))')
    for name in ('spinX','spinY','velocity','cameraMode'):
        q=once(q,'$vm.'+name,'$pageUpdates[dynamicMember: \\.model.'+name+']')
    a=q.index('                    BTAimWheel(onNudge: { delta in')
    b=q.index('                        .frame(width: 44, height: rulerHeight)',a)
    block=q[a:b]
    expr='vm.breakRunner?.aimWheelDegreesPerPoint ?? vm.aimWheelDegreesPerPoint'
    block=once(block,expr,'gain')
    q=q[:a]+'                    LiveAimWheel(model: vm) { gain in\n'+''.join('    '+l for l in block.splitlines(True))+'                    }\n'+q[b:]
    return q,v
