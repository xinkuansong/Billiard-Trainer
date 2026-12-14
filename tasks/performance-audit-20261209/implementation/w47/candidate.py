"""Narrow W46 to a daily-only notification stream and a single live consumer."""
from pathlib import Path
import difflib, runpy
prev=runpy.run_path(str(Path(__file__).resolve().parents[1]/'w46/candidate.py'))
once=prev['once']
def candidate(page,vm):
    p,v=prev['candidate'](page,vm)
    p=once(p,'@MainActor\nprivate final class FreePlayPageUpdates','private final class FreePlayPageUpdates')
    p=once(p,'    init(_ model: PositionPlayViewModel, daily:','    @MainActor init(_ model: PositionPlayViewModel, daily:')
    p=once(p,'    private var observation: AnyCancellable?', '''    let objectWillChange: ObservableObjectPublisher
    private var observation: AnyCancellable?''')
    p=once(p,'        self.model = model','''        self.model = model
        // All other hosts keep observing the model's original publisher directly.
        guard daily else {
            objectWillChange = model.objectWillChange
            return
        }
        objectWillChange = ObservableObjectPublisher()''')
    p=once(p,'if daily && self.model.consumeDailyAimUpdate()', 'if self.model.consumeDailyAimUpdate()')
    v=once(v,'              !practiceUsesPlanningRoles, scene.tablePreferencePage == .dailyClearance,','''              !practiceUsesPlanningRoles, scene.tablePreferencePage == .dailyClearance,
              let rig = scene.cameraRig, rig.playerView == .firstPerson, rig.p01AnchoredTransitions,
              !rig.observesCloth, !rig.overviewControlSelected, rig.p01RollingShot == nil,''')
    v=once(v,'    // Tag just this synchronous', '    // MARK: - Daily table observation\n\n    // Tag just this synchronous')
    v=once(v,'        let args = ProcessInfo.processInfo.arguments\n        if args.contains("-dailyLayout.probe") || args.contains("-v63.cameraDiagnostics") { return false }','        if Self.requiresFullAimUpdates { return false }')
    v=once(v, '    // MARK: - Aim mode', '''    #if DEBUG
    private static let requiresFullAimUpdates: Bool = {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-dailyLayout.probe") || args.contains("-v63.cameraDiagnostics")
    }()
    #endif

    // MARK: - Aim mode''')
    a=p.index('                    LiveAimWheel(model: vm)')
    b=p.index('                        .frame(width: 44, height: rulerHeight)',a)
    orig=p[a:b]
    inner=orig.splitlines()[1:-1]
    wheel='\n'.join(line[16:] for line in inner)
    p=p[:a]+'''                    directionWheel
'''+p[b:]
    k='    var dailyRulerWidth: CGFloat { DailyLayoutMetrics.rulerWidth }'
    p=once(p,k,k+'''

    @ViewBuilder private var directionWheel: some View {
        if isDailyClearance {
            LiveAimWheel(model: vm, content: makeDirectionWheel)
        } else {
            makeDirectionWheel(vm.breakRunner?.aimWheelDegreesPerPoint ?? vm.aimWheelDegreesPerPoint)
        }
    }

    private func makeDirectionWheel(_ gain: Float) -> BTAimWheel {
'''+wheel+'''
    }''')
    return p,v
files=['CuePhys/Features/PositionPlay/Views/FreePlayView.swift','CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift']
def diff(src):
    original=[(src/f).read_text() for f in files]
    proposed=candidate(*original)
    return ''.join(''.join(difflib.unified_diff(a.splitlines(True),b.splitlines(True),'a/'+f,'b/'+f)) for f,a,b in zip(files,original,proposed))
if __name__=='__main__':print(diff(Path.cwd()),end='')
